//go:build integration

package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"image"
	"image/color"
	"image/jpeg"
	"image/png"
	"io"
	"net/http"
	"os"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/trilineum/legaladvisory/backend/internal/auth"
	"github.com/trilineum/legaladvisory/backend/internal/users"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

// minioStorage returns the S3 adapter pointed at the docker compose MinIO,
// or skips the test when it is not configured.
func minioStorage(t *testing.T) *storage.S3 {
	t.Helper()
	endpoint := os.Getenv("TEST_S3_ENDPOINT")
	if endpoint == "" {
		t.Skip("TEST_S3_ENDPOINT not set (MinIO from docker compose)")
	}
	st, err := storage.NewS3(context.Background(), storage.S3Config{
		Bucket: os.Getenv("S3_BUCKET"), Region: "ap-south-1", Endpoint: endpoint, UsePathStyle: true,
		AccessKeyID: os.Getenv("S3_ACCESS_KEY_ID"), SecretAccessKey: os.Getenv("S3_SECRET_ACCESS_KEY"),
	})
	if err != nil {
		t.Fatal(err)
	}
	return st
}

func validProfile() map[string]any {
	return map[string]any{
		"full_name": "Asha Rao", "locale": "hi-IN", "timezone": "Asia/Kolkata",
		"profile": map[string]any{
			"address": map[string]any{
				"line1": "12 MG Road", "line2": "Flat 4B", "city": "Bengaluru", "state": "Karnataka",
				"postal_code": "560001", "country": "IN",
			},
			"preferred_languages": []string{"en", "kn", "hi"},
			"date_of_birth":       "1990-05-17",
			"gender":              "FEMALE",
		},
	}
}

func (e *authEnv) put(path, token string, body any, headers map[string]string) apiResponse {
	e.t.Helper()
	if len(headers) == 0 {
		return e.call(http.MethodPut, path, token, body)
	}
	// call() does not set extra headers; wrap the handler for this request.
	orig := e.handler
	e.handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		for k, v := range headers {
			r.Header.Set(k, v)
		}
		orig.ServeHTTP(w, r)
	})
	defer func() { e.handler = orig }()
	return e.call(http.MethodPut, path, token, body)
}

func jpegWithEXIF(t *testing.T, w, h int) []byte {
	t.Helper()
	img := image.NewRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			img.Set(x, y, color.RGBA{uint8(x), uint8(y), 90, 255})
		}
	}
	var b bytes.Buffer
	if err := jpeg.Encode(&b, img, nil); err != nil {
		t.Fatal(err)
	}
	raw := b.Bytes()
	payload := append([]byte("Exif\x00\x00"), []byte("GPS=12.97,77.59;HOME-ADDRESS")...)
	seg := []byte{0xFF, 0xE1, byte((len(payload) + 2) >> 8), byte(len(payload) + 2)}
	seg = append(seg, payload...)
	out := append([]byte{}, raw[:2]...)
	out = append(out, seg...)
	return append(out, raw[2:]...)
}

type avatarUpload struct {
	UploadID uuid.UUID `json:"upload_id"`
	Upload   struct {
		URL     string            `json:"url"`
		Method  string            `json:"method"`
		Headers map[string]string `json:"headers"`
	} `json:"upload"`
}

func (e *authEnv) startAvatar(token, contentType string, size int) avatarUpload {
	e.t.Helper()
	r := e.call(http.MethodPost, "/api/v1/me/avatar/upload-url", token, map[string]any{"content_type": contentType, "size_bytes": size})
	expectStatus(e.t, r, http.StatusCreated, "")
	var up avatarUpload
	r.decode(e.t, &up)
	return up
}

// uploadTo performs the client's direct upload to object storage.
func uploadTo(t *testing.T, up avatarUpload, body []byte) int {
	t.Helper()
	req, err := http.NewRequest(up.Upload.Method, up.Upload.URL, bytes.NewReader(body))
	if err != nil {
		t.Fatal(err)
	}
	for k, v := range up.Upload.Headers {
		req.Header.Set(k, v)
	}
	req.ContentLength = int64(len(body))
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	return resp.StatusCode
}

type meDoc struct {
	ID      uuid.UUID `json:"id"`
	Status  string    `json:"status"`
	Profile *struct {
		Address *struct {
			City       string  `json:"city"`
			PostalCode *string `json:"postal_code"`
		} `json:"address"`
		PreferredLanguages []string `json:"preferred_languages"`
		Completed          bool     `json:"completed"`
		Avatar             *struct {
			URL string `json:"url"`
		} `json:"avatar"`
	} `json:"profile"`
	Lawyer *struct {
		VerificationStatus string `json:"verification_status"`
	} `json:"lawyer"`
	NotificationPreferences struct {
		Marketing bool `json:"marketing"`
		SMS       bool `json:"sms"`
	} `json:"notification_preferences"`
	Deletion *struct {
		ScheduledFor time.Time `json:"scheduled_for"`
	} `json:"deletion"`
}

func (e *authEnv) me(token string) (meDoc, apiResponse) {
	e.t.Helper()
	r := e.call(http.MethodGet, "/api/v1/me", token, nil)
	expectStatus(e.t, r, http.StatusOK, "")
	var d meDoc
	r.decode(e.t, &d)
	return d, r
}

// ---------------------------------------------------------------------------
// GET /me
// ---------------------------------------------------------------------------

func TestMeExposesOnlyPublicFields(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), newEmail())
	e.put("/api/v1/me", tk.AccessToken, validProfile(), nil)
	_, r := e.me(tk.AccessToken)

	var top map[string]json.RawMessage
	if err := json.Unmarshal(r.Data, &top); err != nil {
		t.Fatal(err)
	}
	keys := make([]string, 0, len(top))
	for k := range top {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	want := []string{"account_type", "created_at", "deletion", "email", "email_verified", "full_name", "id", "lawyer",
		"locale", "notification_preferences", "phone", "phone_verified", "profile", "roles", "status", "timezone"}
	if strings.Join(keys, ",") != strings.Join(want, ",") {
		t.Fatalf("unexpected top-level fields:\n got  %v\n want %v", keys, want)
	}
	lower := strings.ToLower(r.Raw)
	for _, private := range []string{"password", "hash", "failed_login", "locked_until", "version", "object_key",
		"terms", "deleted_at", "avatar-uploads", "marketing_opt_in_at", "last_login"} {
		if strings.Contains(lower, private) {
			t.Errorf("private field %q leaked: %s", private, r.Raw)
		}
	}
	if r.Header.Get("ETag") == "" {
		t.Fatal("GET /me must return an ETag")
	}
}

// ---------------------------------------------------------------------------
// PUT /me
// ---------------------------------------------------------------------------

func TestUpdateClientProfile(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), "")
	before, r0 := e.me(tk.AccessToken)
	if before.Profile == nil || before.Profile.Completed {
		t.Fatalf("new client profile should exist and be incomplete: %s", r0.Raw)
	}

	r := e.put("/api/v1/me", tk.AccessToken, validProfile(), nil)
	expectStatus(t, r, http.StatusOK, "")
	after, r1 := e.me(tk.AccessToken)
	if after.Profile.Address == nil || after.Profile.Address.City != "Bengaluru" || *after.Profile.Address.PostalCode != "560001" {
		t.Fatalf("address not saved: %s", r1.Raw)
	}
	if strings.Join(after.Profile.PreferredLanguages, ",") != "en,kn,hi" || !after.Profile.Completed {
		t.Fatalf("languages/completion wrong: %s", r1.Raw)
	}
	if !strings.Contains(r1.Raw, `"locale":"hi-IN"`) || !strings.Contains(r1.Raw, `"full_name":"Asha Rao"`) {
		t.Fatalf("account fields not saved: %s", r1.Raw)
	}
	if r0.Header.Get("ETag") == r1.Header.Get("ETag") {
		t.Fatal("ETag must change after an update")
	}
	if auditCount(t, "user.profile.updated", tk.User.ID) != 1 {
		t.Fatal("profile update not audited")
	}

	// PUT is a full replacement: clearing the address clears it.
	body := validProfile()
	body["profile"].(map[string]any)["address"] = nil
	expectStatus(t, e.put("/api/v1/me", tk.AccessToken, body, nil), http.StatusOK, "")
	cleared, _ := e.me(tk.AccessToken)
	if cleared.Profile.Address != nil || cleared.Profile.Completed {
		t.Fatal("address should be cleared and profile incomplete")
	}
}

func TestUpdateMeValidation(t *testing.T) {
	e := newAuthEnv(t, nil)
	client := e.register("client", newPhone(), "")
	lawyer := e.register("lawyer", newPhone(), newEmail())

	mutate := func(f func(m map[string]any)) map[string]any {
		b := validProfile()
		f(b)
		return b
	}
	prof := func(m map[string]any) map[string]any { return m["profile"].(map[string]any) }
	addr := func(m map[string]any) map[string]any { return prof(m)["address"].(map[string]any) }

	cases := map[string]map[string]any{
		"bad timezone":        mutate(func(m map[string]any) { m["timezone"] = "Mars/Olympus" }),
		"bad locale":          mutate(func(m map[string]any) { m["locale"] = "xx-XX" }),
		"missing profile":     mutate(func(m map[string]any) { delete(m, "profile") }),
		"bad PIN":             mutate(func(m map[string]any) { addr(m)["postal_code"] = "012345" }),
		"future DOB":          mutate(func(m map[string]any) { prof(m)["date_of_birth"] = "2999-01-01" }),
		"line2 without line1": mutate(func(m map[string]any) { delete(addr(m), "line1") }),
		"duplicate languages": mutate(func(m map[string]any) { prof(m)["preferred_languages"] = []string{"en", "en"} }),
		"bad language":        mutate(func(m map[string]any) { prof(m)["preferred_languages"] = []string{"EN"} }),
		"bad gender":          mutate(func(m map[string]any) { prof(m)["gender"] = "OTHER" }),
	}
	for name, body := range cases {
		t.Run(name, func(t *testing.T) {
			expectStatus(t, e.put("/api/v1/me", client.AccessToken, body, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
		})
	}

	// Fields that are not editable here are rejected outright.
	for _, field := range []string{"id", "user_id", "email", "phone", "role", "roles", "status", "account_type"} {
		body := validProfile()
		body[field] = "x"
		expectStatus(t, e.put("/api/v1/me", client.AccessToken, body, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}

	// Lawyers have no client profile.
	expectStatus(t, e.put("/api/v1/me", lawyer.AccessToken, validProfile(), nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	r := e.put("/api/v1/me", lawyer.AccessToken, map[string]any{"full_name": "Adv. Rao", "locale": "en-IN", "timezone": "Asia/Kolkata"}, nil)
	expectStatus(t, r, http.StatusOK, "")
	ld, _ := e.me(lawyer.AccessToken)
	if ld.Profile != nil || ld.Lawyer == nil || ld.Lawyer.VerificationStatus != "DRAFT" {
		t.Fatalf("lawyer view wrong: %s", r.Raw)
	}
}

func TestUpdateMeOptimisticConcurrency(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), "")
	_, r := e.me(tk.AccessToken)
	etag := r.Header.Get("ETag")

	// Another device updates first.
	expectStatus(t, e.put("/api/v1/me", tk.AccessToken, validProfile(), nil), http.StatusOK, "")
	// The stale ETag is refused.
	expectStatus(t, e.put("/api/v1/me", tk.AccessToken, validProfile(), map[string]string{"If-Match": etag}),
		http.StatusPreconditionFailed, users.CodePreconditionFailed)
	// The current one works.
	_, r = e.me(tk.AccessToken)
	expectStatus(t, e.put("/api/v1/me", tk.AccessToken, validProfile(), map[string]string{"If-Match": r.Header.Get("ETag")}),
		http.StatusOK, "")
}

// ---------------------------------------------------------------------------
// Notification preferences
// ---------------------------------------------------------------------------

func TestNotificationPreferences(t *testing.T) {
	e := newAuthEnv(t, nil)
	tk := e.register("client", newPhone(), "")
	d, _ := e.me(tk.AccessToken)
	if d.NotificationPreferences.Marketing || !d.NotificationPreferences.SMS {
		t.Fatal("defaults: marketing off, transactional channels on")
	}

	r := e.put("/api/v1/me/notification-preferences", tk.AccessToken, map[string]bool{"push": true, "email": false, "sms": false, "marketing": true}, nil)
	expectStatus(t, r, http.StatusOK, "")
	d, _ = e.me(tk.AccessToken)
	if !d.NotificationPreferences.Marketing || d.NotificationPreferences.SMS {
		t.Fatal("preferences not saved")
	}
	var optedAt *time.Time
	_ = requireDB(t).QueryRow(context.Background(), `SELECT marketing_opt_in_at FROM user_settings WHERE user_id = $1`, tk.User.ID).Scan(&optedAt)
	if optedAt == nil {
		t.Fatal("marketing consent time must be recorded")
	}
	expectStatus(t, e.put("/api/v1/me/notification-preferences", tk.AccessToken,
		map[string]bool{"push": true, "email": true, "sms": true, "marketing": false}, nil), http.StatusOK, "")
	_ = requireDB(t).QueryRow(context.Background(), `SELECT marketing_opt_in_at FROM user_settings WHERE user_id = $1`, tk.User.ID).Scan(&optedAt)
	if optedAt != nil {
		t.Fatal("withdrawing consent must clear the consent time")
	}

	// All four flags are required.
	expectStatus(t, e.put("/api/v1/me/notification-preferences", tk.AccessToken, map[string]bool{"push": true}, nil),
		http.StatusUnprocessableEntity, "VALIDATION_FAILED")
}

// ---------------------------------------------------------------------------
// IDOR
// ---------------------------------------------------------------------------

func TestManipulatedIDsCannotReachAnotherUser(t *testing.T) {
	e := newAuthEnv(t, nil)
	alice := e.register("client", newPhone(), "")
	bob := e.register("client", newPhone(), newEmail())
	expectStatus(t, e.put("/api/v1/me", bob.AccessToken, validProfile(), nil), http.StatusOK, "")
	_, bobBefore := e.me(bob.AccessToken)

	// No route addresses users by ID.
	for _, path := range []string{"/api/v1/users/" + bob.User.ID.String(), "/api/v1/me/" + bob.User.ID.String(),
		"/api/v1/profiles/" + bob.User.ID.String()} {
		expectStatus(t, e.call(http.MethodGet, path, alice.AccessToken, nil), http.StatusNotFound, "NOT_FOUND")
	}

	// Query parameters are ignored: /me is always the caller.
	d, r := e.me(alice.AccessToken)
	r2 := e.call(http.MethodGet, "/api/v1/me?user_id="+bob.User.ID.String()+"&id="+bob.User.ID.String(), alice.AccessToken, nil)
	if d.ID != alice.User.ID || !strings.Contains(r2.Raw, alice.User.ID.String()) || strings.Contains(r2.Raw, bob.User.ID.String()) {
		t.Fatalf("GET /me must only ever return the caller: %s", r.Raw)
	}

	// IDs in the body are rejected, and Bob's profile is untouched.
	body := validProfile()
	body["id"] = bob.User.ID.String()
	body["full_name"] = "Hijacked"
	expectStatus(t, e.put("/api/v1/me", alice.AccessToken, body, nil), http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	_, bobAfter := e.me(bob.AccessToken)
	if bobBefore.Raw != bobAfter.Raw {
		t.Fatal("Bob's profile changed")
	}
}

// ---------------------------------------------------------------------------
// Profile photo
// ---------------------------------------------------------------------------

func TestAvatarUploadFlow(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	alice := e.register("client", newPhone(), "")
	bob := e.register("client", newPhone(), "")
	ctx := context.Background()

	img := jpegWithEXIF(t, 1200, 800)
	up := e.startAvatar(alice.AccessToken, "image/jpeg", len(img))
	if !strings.Contains(up.Upload.URL, alice.User.ID.String()) {
		t.Fatal("upload key must be scoped to the caller")
	}
	if code := uploadTo(t, up, img); code != http.StatusOK {
		t.Fatalf("upload to storage failed: %d", code)
	}

	// Bob cannot complete Alice's upload.
	r := e.call(http.MethodPost, "/api/v1/me/avatar/complete", bob.AccessToken, map[string]string{"upload_id": up.UploadID.String()})
	expectStatus(t, r, http.StatusNotFound, "NOT_FOUND")

	r = e.call(http.MethodPost, "/api/v1/me/avatar/complete", alice.AccessToken, map[string]string{"upload_id": up.UploadID.String()})
	expectStatus(t, r, http.StatusOK, "")

	// The upload ID is single-use.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/complete", alice.AccessToken,
		map[string]string{"upload_id": up.UploadID.String()}), http.StatusNotFound, "NOT_FOUND")

	// The served image is a re-encoded JPEG without metadata, at most 512 px.
	d, raw := e.me(alice.AccessToken)
	if d.Profile.Avatar == nil {
		t.Fatalf("avatar missing: %s", raw.Raw)
	}
	resp, err := http.Get(d.Profile.Avatar.URL)
	if err != nil {
		t.Fatal(err)
	}
	served, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("avatar URL not readable: %d", resp.StatusCode)
	}
	if bytes.Contains(served, []byte("Exif")) || bytes.Contains(served, []byte("HOME-ADDRESS")) {
		t.Fatal("EXIF metadata must be stripped")
	}
	cfg, format, err := image.DecodeConfig(bytes.NewReader(served))
	if err != nil || format != "jpeg" || cfg.Width != 512 {
		t.Fatalf("expected a 512px-wide jpeg, got %s %dx%d %v", format, cfg.Width, cfg.Height, err)
	}

	// The private bucket is not readable without a signature.
	unsigned := strings.SplitN(d.Profile.Avatar.URL, "?", 2)[0]
	if resp, err := http.Get(unsigned); err == nil {
		_ = resp.Body.Close()
		if resp.StatusCode == http.StatusOK {
			t.Fatal("objects must not be publicly readable")
		}
	}

	// Pending upload objects are cleaned up.
	if _, err := st.Head(ctx, "avatar-uploads/"+alice.User.ID.String()+"/"+up.UploadID.String()); !errors.Is(err, storage.ErrNotFound) {
		t.Fatalf("pending upload should be deleted, got %v", err)
	}

	// Replacing the photo deletes the previous object.
	var firstKey string
	_ = requireDB(t).QueryRow(ctx, `SELECT avatar_object_key FROM client_profiles WHERE user_id = $1`, alice.User.ID).Scan(&firstKey)
	var pngBuf bytes.Buffer
	_ = png.Encode(&pngBuf, image.NewRGBA(image.Rect(0, 0, 100, 100)))
	up2 := e.startAvatar(alice.AccessToken, "image/png", pngBuf.Len())
	if code := uploadTo(t, up2, pngBuf.Bytes()); code != http.StatusOK {
		t.Fatalf("second upload failed: %d", code)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/complete", alice.AccessToken, map[string]string{"upload_id": up2.UploadID.String()}), http.StatusOK, "")
	if _, err := st.Head(ctx, firstKey); !errors.Is(err, storage.ErrNotFound) {
		t.Fatalf("old avatar should be deleted, got %v", err)
	}

	// Delete.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/avatar", alice.AccessToken, nil), http.StatusOK, "")
	d, _ = e.me(alice.AccessToken)
	if d.Profile.Avatar != nil {
		t.Fatal("avatar should be removed")
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/avatar", alice.AccessToken, nil), http.StatusNotFound, "NOT_FOUND")
	if auditCount(t, "user.avatar.updated", alice.User.ID) != 2 || auditCount(t, "user.avatar.removed", alice.User.ID) != 1 {
		t.Fatal("avatar changes must be audited")
	}
}

func TestAvatarUploadRejections(t *testing.T) {
	st := minioStorage(t)
	e := buildEnv(t, nil, st)
	client := e.register("client", newPhone(), "")
	lawyer := e.register("lawyer", newPhone(), newEmail())

	// Lawyers manage photos in their professional profile.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/upload-url", lawyer.AccessToken,
		map[string]any{"content_type": "image/jpeg", "size_bytes": 1000}), http.StatusForbidden, "FORBIDDEN")

	// Type and size limits.
	for _, body := range []map[string]any{
		{"content_type": "image/gif", "size_bytes": 1000},
		{"content_type": "application/pdf", "size_bytes": 1000},
		{"content_type": "image/jpeg", "size_bytes": 6 << 20},
		{"content_type": "image/jpeg", "size_bytes": 0},
	} {
		expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/upload-url", client.AccessToken, body),
			http.StatusUnprocessableEntity, "VALIDATION_FAILED")
	}

	// The signature pins the size: a larger body is refused by storage.
	img := jpegWithEXIF(t, 200, 200)
	up := e.startAvatar(client.AccessToken, "image/jpeg", len(img))
	if code := uploadTo(t, up, append(img, make([]byte, 1024)...)); code == http.StatusOK {
		t.Fatal("storage must reject a body that does not match the signed length")
	}
	// ...and completing without an uploaded object fails cleanly.
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/complete", client.AccessToken,
		map[string]string{"upload_id": up.UploadID.String()}), http.StatusUnprocessableEntity, users.CodeUploadNotFound)

	// Content that is not the declared image type is refused.
	fake := []byte("<html><script>alert(document.cookie)</script></html>")
	up = e.startAvatar(client.AccessToken, "image/jpeg", len(fake))
	if code := uploadTo(t, up, fake); code != http.StatusOK {
		t.Fatalf("upload failed: %d", code)
	}
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/complete", client.AccessToken,
		map[string]string{"upload_id": up.UploadID.String()}), http.StatusUnprocessableEntity, users.CodeInvalidImage)
}

func TestAvatarWithoutStorage(t *testing.T) {
	e := buildEnv(t, nil, storage.Unconfigured{})
	tk := e.register("client", newPhone(), "")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/avatar/upload-url", tk.AccessToken,
		map[string]any{"content_type": "image/jpeg", "size_bytes": 1000}), http.StatusServiceUnavailable, "SERVICE_UNAVAILABLE")
}

// ---------------------------------------------------------------------------
// Account deletion
// ---------------------------------------------------------------------------

func TestAccountDeletionRequest(t *testing.T) {
	e := newAuthEnv(t, nil)
	phone := newPhone()
	client := e.register("client", phone, "")
	db := requireDB(t)

	// Wrong password.
	r := e.call(http.MethodPost, "/api/v1/me/deletion-request", client.AccessToken, map[string]string{"current_password": "not-my-password-1"})
	expectStatus(t, r, http.StatusForbidden, auth.CodeIncorrectPassword)

	// Blocked while a booking is open.
	l := newLawyer(t, db)
	bookingID := newBooking(t, db, bookingInput{clientID: client.User.ID, lawyerID: l.lawyerID, serviceID: l.serviceID, start: slot(t)})
	confirmBooking(t, db, bookingID)
	r = e.call(http.MethodPost, "/api/v1/me/deletion-request", client.AccessToken, map[string]string{"current_password": testPassword})
	expectStatus(t, r, http.StatusConflict, users.CodeOpenBookings)
	mustExec(t, db, `UPDATE bookings SET status = 'CANCELLED', cancelled_at = now(), cancelled_by_role = 'CLIENT' WHERE id = $1`, bookingID)

	// Accepted: grace period and sign-out everywhere.
	r = e.call(http.MethodPost, "/api/v1/me/deletion-request", client.AccessToken,
		map[string]string{"current_password": testPassword, "reason": "moving abroad"})
	expectStatus(t, r, http.StatusAccepted, "")
	var del struct {
		RequestedAt  time.Time `json:"requested_at"`
		ScheduledFor time.Time `json:"scheduled_for"`
	}
	r.decode(t, &del)
	if d := del.ScheduledFor.Sub(del.RequestedAt); d != users.DeletionGracePeriod {
		t.Fatalf("grace period = %v", d)
	}
	expectStatus(t, e.call(http.MethodGet, "/api/v1/me", client.AccessToken, nil), http.StatusUnauthorized, auth.CodeSessionRevoked)

	// Signing in again during the grace period works and shows the pending deletion.
	lr := e.login(phone, testPassword)
	expectStatus(t, lr, http.StatusOK, "")
	var again tokens
	lr.decode(t, &again)
	d, _ := e.me(again.AccessToken)
	if d.Status != "PENDING_DELETION" || d.Deletion == nil {
		t.Fatalf("deletion should be pending: %+v", d)
	}
	r = e.call(http.MethodPost, "/api/v1/me/deletion-request", again.AccessToken, map[string]string{"current_password": testPassword})
	expectStatus(t, r, http.StatusConflict, users.CodeDeletionAlreadyRequested)

	// Cancel.
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/deletion-request", again.AccessToken, nil), http.StatusOK, "")
	d, _ = e.me(again.AccessToken)
	if d.Status != "ACTIVE" || d.Deletion != nil {
		t.Fatal("deletion should be cancelled")
	}
	expectStatus(t, e.call(http.MethodDelete, "/api/v1/me/deletion-request", again.AccessToken, nil), http.StatusConflict, users.CodeNoDeletionRequest)

	if auditCount(t, "user.deletion.requested", client.User.ID) != 1 || auditCount(t, "user.deletion.cancelled", client.User.ID) != 1 {
		t.Fatal("deletion lifecycle must be audited")
	}
	// The free-text reason is not stored in the audit log.
	var reasons int
	_ = db.QueryRow(context.Background(), `SELECT count(*) FROM audit_logs WHERE changes::text LIKE '%moving abroad%'`).Scan(&reasons)
	if reasons != 0 {
		t.Fatal("deletion reason must not be written to the audit log")
	}
}

func TestLawyerDeletionBlockedByUnsettledEarnings(t *testing.T) {
	e := newAuthEnv(t, nil)
	lawyer := e.register("lawyer", newPhone(), newEmail())
	db := requireDB(t)
	var profileID uuid.UUID
	_ = db.QueryRow(context.Background(), `SELECT id FROM lawyer_profiles WHERE user_id = $1`, lawyer.User.ID).Scan(&profileID)

	journal, key := uuid.New(), uuid.NewString()
	mustExec(t, db, `INSERT INTO ledger_entries (journal_id, account, lawyer_id, direction, amount, event_type, idempotency_key)
		VALUES ($1, 'PLATFORM_CASH', NULL, 'DEBIT', 85000, 'PAYMENT_CAPTURED', $2),
		       ($1, 'LAWYER_PENDING', $3, 'CREDIT', 85000, 'PAYMENT_CAPTURED', $2)`, journal, key, profileID)

	r := e.call(http.MethodPost, "/api/v1/me/deletion-request", lawyer.AccessToken, map[string]string{"current_password": testPassword})
	expectStatus(t, r, http.StatusConflict, users.CodeUnsettledBalance)
}

func TestStaffCannotSelfDelete(t *testing.T) {
	e := newAuthEnv(t, nil)
	tok, _ := e.staffToken("ADMIN")
	expectStatus(t, e.call(http.MethodPost, "/api/v1/me/deletion-request", tok, map[string]string{"current_password": "whatever-123"}),
		http.StatusForbidden, "FORBIDDEN")
}
