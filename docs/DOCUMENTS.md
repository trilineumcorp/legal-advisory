# Booking documents

Status: **Implemented in Phase 18.** Code: `backend/internal/documents` (upload, checks, scanning, access log), `backend/pkg/antivirus` (scanner integration), `backend/pkg/storage` (presigned URLs); app: `frontend/lib/features/documents`. Database: the `documents` and `document_access_logs` tables from migration `000009` (no new migration). API: the Documents tag in `backend/api/openapi.yaml`.

Documents can hold privileged legal information. Every design choice below follows from that.

## 1. Flow

```
App ── POST /documents/upload-url {booking_id, content_type, size_bytes, filename} ──► API
API:  caller is a party of the booking? sharing open? type, size, name, per-booking limit
      → INSERT documents (PENDING_UPLOAD) → document_access_logs UPLOAD_URL_ISSUED
      ◄── {document_id, upload: presigned PUT (15 min, exact Content-Type and length)}
App ── PUT bytes ──► S3 (private bucket; no API token, no API in the path)
App ── POST /documents/{id}/complete ──► API
API:  owner? object exists, size, magic bytes of the declared type → SHA-256
      → antivirus scan → AVAILABLE | QUARANTINED (object deleted) | SCANNING (scanner down; retried)
App ── GET /documents/{id}/download-url ──► API: party? AVAILABLE? → presigned GET (5 min) + access log
App ── DELETE /documents/{id} ──► API: owner only → object deleted, row DELETED, access log + audit
```

Booking files and chat attachments (CHAT.md §4) share this module, its checks and its scanner. They differ only in context (`BOOKING` or `MESSAGE`), and each is reachable only through its own API.

## 2. Access control

| Who | List | Upload | Download | Delete |
|---|---|---|---|---|
| The booking's client or lawyer | ✓ | while sharing is open | ✓ (available files) | own files only (403 otherwise) |
| Another client or lawyer | 404 | 404 | 404 | 404 |
| Staff | 403 | 403 | 403 | 403 |

- **Checked on every request.** The caller must be the booking's client (`client_id`) or the user who owns its lawyer profile. Party status comes from the server-side session and the booking, never from the request. Unknown, malformed and other people's IDs all return 404, so IDs cannot be probed.
- **When sharing is open:** the same rules as chat (`bookings.SharingFor`).
  - Never paid: `409 DOCUMENTS_NOT_AVAILABLE`.
  - Paid and upcoming or under way: open.
  - Completed: open for 7 days (`CHAT_WINDOW`).
  - Cancelled, rejected, refunded or no-show: read-only (`409 DOCUMENTS_READ_ONLY` for uploads). Files already shared stay downloadable, and their owners can still delete them.
- **Visibility:** both parties see AVAILABLE files. Uploads in progress, files waiting for a scan and quarantined files are visible to their uploader only.
- **Ownership:** only the uploader can complete an upload, and only for the booking and context it was started for.
- **Context isolation:** a chat attachment is not reachable through `/documents/*`, and a booking document cannot be sent in chat.
- **Staff:** reason-gated staff access (`document.read_private`, ADMIN_VIEW log rows) is not implemented yet (§8).

## 3. Validation

- **Types:** PDF, JPEG or PNG only, checked twice.
  - **Declared:** the presigned PUT is signed for that exact `Content-Type`, so storage rejects any other.
  - **Actual:** on completion the first bytes must match the type (`%PDF-`, `FF D8 FF`, `89 PNG…`). A mismatch deletes the file (`422 INVALID_DOCUMENT`).
- **Size:** 1 byte to 10 MB. The presigned PUT is signed for the exact declared length, so storage refuses a larger body. The server re-checks the stored size.
- **Per booking:** at most 50 documents (pending, scanning and available), counted under a per-booking lock (`409 DOCUMENT_LIMIT_REACHED`).
- **Rate:** 30 upload URLs per user per hour.
- **SHA-256** of every accepted file is recorded.

## 4. Secure file names and keys

- **Object keys never contain user input:** `bookings/<booking id>/booking/<document id>`, all UUIDs. Keys are checked against a strict pattern (`storage.ValidateKey`), so path traversal into or out of a prefix is impossible.
- **The file name is display metadata only** (`documents.SafeFilename`):
  - only the base name is kept: `../../etc/passwd` → `passwd`, and backslashes count as separators;
  - control, format and bidirectional-override characters are removed (U+202E cannot make `…exe` look like `…pdf`), as are quotes;
  - line breaks become spaces; leading dots are removed (no hidden names);
  - the extension must match the verified type, otherwise it is replaced (`contract.exe` as a PDF becomes `contract.pdf`);
  - at most 255 bytes, cut on a character boundary.
- **Downloads** carry the name in `Content-Disposition` (RFC 2231-encoded when not ASCII). They are always served with the verified `Content-Type`, not whatever the object claims, so a browser cannot sniff a different type. Images are served inline, PDFs as attachments.

## 5. Antivirus scanning

The integration point is `antivirus.Scanner` (`Scan(ctx, bytes) → Verdict{Clean, Signature} | error`), set as `module.Deps.Scanner`.

- **ClamAV:** `antivirus.ClamAV` talks to clamd over TCP with `INSTREAM`, in 64 KiB chunks with a timeout. Another engine, such as a cloud scanning API, only needs to implement `Scanner`.
- **Configuration:** `ANTIVIRUS_PROVIDER=clamav`, `CLAMAV_ADDRESS`, `ANTIVIRUS_TIMEOUT` (default 30 s). Scanning is **required outside development**; startup fails without it. Locally: `docker compose --profile antivirus up -d`. With `none`, which is development only, files are made available with `scan_result = NOT_SCANNED`.
- **Outcomes, recorded in `documents.scan_result`:**
  - `CLEAN:<engine>`: the file becomes AVAILABLE.
  - `INFECTED:<engine>:<signature>`: the file becomes QUARANTINED. The object is deleted at once, a `QUARANTINED` row is written to the access log (actor SYSTEM), `document.quarantined` is audited, and the upload returns `422 DOCUMENT_BLOCKED`. The uploader sees the file as blocked; the other party never sees it.
  - **Scanner unreachable or erroring:** the file stays in SCANNING and is **never treated as clean**. Downloads return `409 DOCUMENT_SCANNING`, and chat refuses to send it. The background job (`ScanPending`, every minute, `SKIP LOCKED`, so it is safe on several instances) scans it once the scanner is back.
- **Verification documents:** lawyers' verification documents are scanned too. That flow has no pending state, so it fails closed (`503`, try again) when the scanner is down. Infected files are refused with `422 DOCUMENT_BLOCKED`.
- **Signatures** are reduced to printable ASCII (200 characters at most) before they are stored or logged.

## 6. Storage

- **Private bucket:** in production, the documents bucket is a Cloudflare R2 bucket with no public access (no `r2.dev` URL, no custom domain). Only the backend holds its API token (Object Read & Write, this bucket only), and every app access goes through a presigned URL ([infrastructure/README.md](../infrastructure/README.md#private-documents-bucket), [RAILWAY_ARCHITECTURE.md](RAILWAY_ARCHITECTURE.md#5-storage-cloudflare-r2)). Locally, MinIO's bucket is private. The integration test checks that an unsigned URL is refused.
- **No public URLs:** the API never returns object URLs, only presigned ones.
  - Uploads: 15 minutes, signed for the exact content type and length.
  - Downloads: 5 minutes, `private, max-age=300`.
  - The app requests a new link every time a file is opened.
- **Clean-up:** uploads never completed are deleted after a day by the background job. Deleted and quarantined files have their objects removed; their rows are kept as the record of what happened.

## 7. Audit and logging

- **`document_access_logs`** is append-only (enforced by a trigger). Its actions are `UPLOAD_URL_ISSUED`, `DOWNLOAD_URL_ISSUED`, `DELETED` and `QUARANTINED`. Each row records the actor and role, the client IP and the user agent.
- **`audit_logs`** records `document.uploaded` (type, size, status), `document.deleted` and `document.quarantined` (scan result), and `lawyer.document.blocked`.
- **Logs** never contain file names, file content, presigned URLs or tokens. Failures are logged with document IDs and the cause.

## 8. Not yet implemented

- **Staff access:** reason-gated access for disputes, with `ADMIN_VIEW` log rows and `document.read_private`.
- **Showing the access history** to the document's owner.
- **Retention:** `retention_until`, with deletion after the retention period (decision D-12).
- **More types:** Word documents and other formats. Only PDF, JPEG and PNG are accepted.
- **Push notifications** when the other party shares a file.
- **Provisioning** of the production bucket and ClamAV: manual, following RAILWAY_SETUP.md §4–§5.

## 9. Tests

- **Backend unit:**
  - `pkg/antivirus`: INSTREAM framing, the EICAR verdict, error replies, an unreachable daemon, timeouts.
  - `internal/documents`: file names (traversal, bidirectional-override spoofing, extensions, length).
  - `internal/config`: scanning required outside development.
- **Backend integration (`tests/documents_test.go`, MinIO and a fake clamd):**
  - the full lifecycle; hostile file names; opaque keys; the recorded SHA-256;
  - download content type and disposition; an unsigned URL refused;
  - strangers, staff and anonymous users refused; delete by owner only; context isolation; the access log and audit;
  - type, size and name validation; content mismatches; completing before uploading; the presigned length enforced by storage; the per-booking limit;
  - quarantine; scanner downtime and the background rescan; chat attachments scanned; verification documents scanned (fail closed);
  - read-only after cancellation; abandoned uploads cleaned up.
- **Mutation checks:** letting the other party delete, treating a scanner error as clean, or dropping the party check each fails a test.
- **Flutter (`test/features/documents`):**
  - the list with uploaders and statuses; the upload flow (no API token on the storage PUT);
  - scanning and blocked results; the size limit; delete with confirmation; opening through a fresh link;
  - read-only and unpaid states.
  - Mutation checks: offering delete on others' files, or uploading with the API client, fails a test.
