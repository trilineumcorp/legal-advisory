# Infrastructure

Production runs on **Railway**, with files in **Cloudflare R2**. **AWS is not used**: no ECS, RDS, ElastiCache, S3, CloudFront or Terraform.

- Architecture: [docs/RAILWAY_ARCHITECTURE.md](../docs/RAILWAY_ARCHITECTURE.md)
- Dashboard setup, step by step: [docs/RAILWAY_SETUP.md](../docs/RAILWAY_SETUP.md)
- Every variable per service: [docs/ENVIRONMENT_VARIABLES.md](../docs/ENVIRONMENT_VARIABLES.md)

What lives where in the repository:

| Path | Purpose |
|---|---|
| `backend/Dockerfile` | `legaladvisory-backend` service (Railway root directory `/backend`) |
| `admin/Dockerfile` | `legaladvisory-admin` service (Railway root directory `/admin`) |
| `.railway/railway.ts` | *Not yet created.* After the project exists, `railway config pull` captures it as Railway Infrastructure as Code (RAILWAY_SETUP §13). Railway's `railway.toml`/`railway.json` are deprecated and unavailable to new services, so none is kept |
| `deploy/` | The self-hosted Docker Compose stack: an alternative for one server, not the production target |

Rules:

- No credentials in git. Railway secrets are sealed variables; R2 keys exist only in the backend service's variables.
- Services and settings are changed in Railway (and, once captured, through `railway config plan` and `railway config apply`), never by hand-editing a running container.

## Private documents bucket

Legal documents, chat attachments and verification documents share one private **Cloudflare R2** bucket. These settings are the contract (DOCUMENTS.md §6; RAILWAY_SETUP §5):

- **No public access:**
  - the `r2.dev` development URL stays disabled;
  - no custom domain is attached;
  - nothing is served from the bucket except through presigned URLs that the backend issues after checking access (at most 15 minutes, uploads bound to content type and size, every grant logged).
- **Credentials:**
  - one R2 API token with **Object Read & Write** on this bucket only;
  - its access key ID and secret are sealed variables of `legaladvisory-backend`;
  - they are never given to the Flutter app or the admin console;
  - rotate by creating a new token, redeploying, then revoking the old one.
- **Encryption and transport:** R2 encrypts objects at rest and is reached only over HTTPS. The backend signs requests with SigV4, region `auto`.
- **Lifecycle:** abort incomplete multipart uploads after 1 day.
- **Location:** Asia-Pacific location hint, or a jurisdiction-restricted bucket if data-residency review requires it (README D-17).
- **CORS:** none. The mobile app is not a browser. Add `GET` from the admin console's origin only if it ever fetches files from the browser.
- **Public assets**, if ever needed, go in a **separate** public bucket (`R2_PUBLIC_BASE_URL`), never in this one.

`s3/documents-bucket-policy.json` is the earlier AWS S3 bucket policy. It is **obsolete**, because R2 has no bucket policies (access is through the scoped API token), and is kept only for reference.
