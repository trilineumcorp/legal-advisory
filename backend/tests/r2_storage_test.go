//go:build integration

package tests

import (
	"bytes"
	"context"
	"io"
	"net/http"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/trilineum/legaladvisory/backend/internal/config"
	"github.com/trilineum/legaladvisory/backend/pkg/storage"
)

// The R2 driver (Region "auto", path-style addressing, checksums only when
// required) exercised end to end against the local S3-compatible server:
// configuration → presigned upload as the app makes it → server-side read →
// short-lived presigned download.
func TestR2DriverPresignedUploadAndDownload(t *testing.T) {
	endpoint := os.Getenv("TEST_S3_ENDPOINT")
	if endpoint == "" {
		t.Skip("TEST_S3_ENDPOINT not set (MinIO from docker compose)")
	}
	vars := map[string]string{
		"APP_ENV": config.EnvTest, "DATABASE_URL": "postgres://unused", "REDIS_URL": "redis://unused",
		"STORAGE_DRIVER": "r2", "R2_ENDPOINT": endpoint, "R2_BUCKET_NAME": os.Getenv("S3_BUCKET"),
		"R2_ACCESS_KEY_ID": os.Getenv("S3_ACCESS_KEY_ID"), "R2_SECRET_ACCESS_KEY": os.Getenv("S3_SECRET_ACCESS_KEY"),
	}
	cfg, err := config.LoadFrom(func(k string) string { return vars[k] })
	if err != nil {
		t.Fatal(err)
	}
	sc := cfg.Storage
	if sc.Region != "auto" || !sc.UsePathStyle {
		t.Fatalf("R2 settings: %+v", sc)
	}
	ctx := context.Background()
	st, err := storage.NewS3(ctx, storage.S3Config{Bucket: sc.Bucket, Region: sc.Region, Endpoint: sc.Endpoint,
		UsePathStyle: sc.UsePathStyle, AccessKeyID: sc.AccessKeyID, SecretAccessKey: sc.SecretAccessKey})
	if err != nil {
		t.Fatal(err)
	}

	body := []byte("%PDF-1.4 r2 driver test " + time.Now().String())
	key, err := storage.NewObjectKey("test-r2", time.Now())
	if err != nil {
		t.Fatal(err)
	}
	up, err := st.PresignUpload(ctx, storage.UploadInput{Key: key, ContentType: "application/pdf", SizeBytes: int64(len(body)),
		TTL: 5 * time.Minute})
	if err != nil {
		t.Fatal(err)
	}
	// The URL must not demand checksum headers the app cannot know to send.
	if q := strings.ToLower(up.URL); strings.Contains(q, "x-amz-checksum") || strings.Contains(q, "x-amz-sdk-checksum") {
		t.Fatalf("presigned upload requires checksums: %s", up.URL)
	}
	if time.Until(up.ExpiresAt) > 5*time.Minute+time.Second {
		t.Fatalf("upload URL lives too long: %v", up.ExpiresAt)
	}
	req, _ := http.NewRequestWithContext(ctx, up.Method, up.URL, bytes.NewReader(body))
	for k, v := range up.Headers {
		req.Header.Set(k, v)
	}
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	if res.StatusCode != http.StatusOK {
		t.Fatalf("upload: %d", res.StatusCode)
	}
	t.Cleanup(func() { _ = st.Delete(context.Background(), key) })

	info, err := st.Head(ctx, key)
	if err != nil || info.SizeBytes != int64(len(body)) {
		t.Fatalf("head: %+v %v", info, err)
	}
	down, err := st.PresignDownload(ctx, storage.DownloadInput{Key: key, Filename: "affidavit.pdf", TTL: time.Minute})
	if err != nil {
		t.Fatal(err)
	}
	res, err = http.Get(down.URL) //nolint:noctx // test
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(res.Body)
	_ = res.Body.Close()
	if res.StatusCode != http.StatusOK || !bytes.Equal(got, body) ||
		!strings.Contains(res.Header.Get("Content-Disposition"), "attachment") {
		t.Fatalf("download: %d %q", res.StatusCode, res.Header.Get("Content-Disposition"))
	}
	// Without a signature the private object is not readable.
	res, err = http.Get(strings.TrimRight(endpoint, "/") + "/" + sc.Bucket + "/" + key) //nolint:noctx // test
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	if res.StatusCode == http.StatusOK {
		t.Fatal("the private object was readable without a presigned URL")
	}
}
