package storage

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	awsconfig "github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"
	"github.com/aws/smithy-go"
)

// S3Config configures the S3 adapter.
type S3Config struct {
	Bucket string
	Region string
	// Endpoint is the S3-compatible API endpoint: Cloudflare R2
	// (https://<account>.r2.cloudflarestorage.com) or MinIO locally.
	Endpoint string
	// PublicEndpoint is the host used in presigned URLs when clients reach
	// storage through a different address than the API (e.g. an emulator).
	PublicEndpoint string
	// UsePathStyle is required by MinIO.
	UsePathStyle bool
	// AccessKeyID/SecretAccessKey: the R2 API token's keys (server-side only;
	// apps get presigned URLs, never keys), or MinIO's in development. Empty:
	// the SDK's default credential chain.
	AccessKeyID     string
	SecretAccessKey string
}

// S3 implements ObjectStorage on AWS S3 (or any S3-compatible service).
// The bucket is private: every read and write goes through this server or a
// short-lived presigned URL it issued.
type S3 struct {
	client    *s3.Client
	presigner *s3.PresignClient
	bucket    string
	now       func() time.Time
}

// NewS3 builds the adapter.
func NewS3(ctx context.Context, cfg S3Config) (*S3, error) {
	if cfg.Bucket == "" || cfg.Region == "" {
		return nil, errors.New("storage: S3 bucket and region are required")
	}
	opts := []func(*awsconfig.LoadOptions) error{awsconfig.WithRegion(cfg.Region)}
	if cfg.AccessKeyID != "" {
		opts = append(opts, awsconfig.WithCredentialsProvider(
			credentials.NewStaticCredentialsProvider(cfg.AccessKeyID, cfg.SecretAccessKey, "")))
	}
	awsCfg, err := awsconfig.LoadDefaultConfig(ctx, opts...)
	if err != nil {
		return nil, fmt.Errorf("storage: aws config: %w", err)
	}
	newClient := func(endpoint string) *s3.Client {
		return s3.NewFromConfig(awsCfg, func(o *s3.Options) {
			o.UsePathStyle = cfg.UsePathStyle
			// The SDK otherwise prints an unstructured line to stderr for every
			// GET whose response carries no checksum (MinIO, ranged reads).
			o.DisableLogOutputChecksumValidationSkipped = true
			if endpoint != "" {
				o.BaseEndpoint = aws.String(endpoint)
				// S3-compatible services (Cloudflare R2, MinIO): send and check
				// checksums only where the API requires them. The SDK's default
				// adds CRC headers that would also have to be signed into the
				// presigned upload URLs the apps use.
				o.RequestChecksumCalculation = aws.RequestChecksumCalculationWhenRequired
				o.ResponseChecksumValidation = aws.ResponseChecksumValidationWhenRequired
			}
		})
	}
	presignEndpoint := cfg.PublicEndpoint
	if presignEndpoint == "" {
		presignEndpoint = cfg.Endpoint
	}
	return &S3{
		client:    newClient(cfg.Endpoint),
		presigner: s3.NewPresignClient(newClient(presignEndpoint)),
		bucket:    cfg.Bucket,
		now:       time.Now,
	}, nil
}

var _ ObjectStorage = (*S3)(nil)

// Available implements ObjectStorage.
func (s *S3) Available() bool { return true }

func ttlOrDefault(ttl time.Duration) time.Duration {
	if ttl <= 0 {
		return DefaultPresignTTL
	}
	return ttl
}

// PresignUpload implements ObjectStorage. The signature covers the content
// type and exact length, so the client cannot upload a different file type
// or a larger body than was approved.
func (s *S3) PresignUpload(ctx context.Context, in UploadInput) (PresignedRequest, error) {
	if err := in.Validate(); err != nil {
		return PresignedRequest{}, err
	}
	ttl := ttlOrDefault(in.TTL)
	req, err := s.presigner.PresignPutObject(ctx, &s3.PutObjectInput{
		Bucket:        aws.String(s.bucket),
		Key:           aws.String(in.Key),
		ContentType:   aws.String(in.ContentType),
		ContentLength: aws.Int64(in.SizeBytes),
	}, s3.WithPresignExpires(ttl))
	if err != nil {
		return PresignedRequest{}, fmt.Errorf("storage: presign put: %w", err)
	}
	return PresignedRequest{
		URL: req.URL, Method: http.MethodPut, ExpiresAt: s.now().Add(ttl).UTC(),
		Headers: map[string]string{"Content-Type": in.ContentType},
	}, nil
}

// PresignDownload implements ObjectStorage.
func (s *S3) PresignDownload(ctx context.Context, in DownloadInput) (PresignedRequest, error) {
	if err := in.Validate(); err != nil {
		return PresignedRequest{}, err
	}
	ttl := ttlOrDefault(in.TTL)
	disposition := "attachment"
	if in.Inline {
		disposition = "inline"
	}
	if in.Filename != "" {
		// FormatMediaType encodes non-ASCII names (RFC 2231) and returns ""
		// for names it cannot encode; the download then has no name.
		if d := mime.FormatMediaType(disposition, map[string]string{"filename": in.Filename}); d != "" {
			disposition = d
		}
	}
	get := &s3.GetObjectInput{
		Bucket:                     aws.String(s.bucket),
		Key:                        aws.String(in.Key),
		ResponseContentDisposition: aws.String(disposition),
		ResponseCacheControl:       aws.String("private, max-age=300"),
	}
	if in.ContentType != "" {
		get.ResponseContentType = aws.String(in.ContentType)
	}
	req, err := s.presigner.PresignGetObject(ctx, get, s3.WithPresignExpires(ttl))
	if err != nil {
		return PresignedRequest{}, fmt.Errorf("storage: presign get: %w", err)
	}
	return PresignedRequest{URL: req.URL, Method: http.MethodGet, ExpiresAt: s.now().Add(ttl).UTC()}, nil
}

// Head implements ObjectStorage.
func (s *S3) Head(ctx context.Context, key string) (ObjectInfo, error) {
	if err := ValidateKey(key); err != nil {
		return ObjectInfo{}, err
	}
	out, err := s.client.HeadObject(ctx, &s3.HeadObjectInput{Bucket: aws.String(s.bucket), Key: aws.String(key)})
	if err != nil {
		return ObjectInfo{}, mapNotFound(err)
	}
	return ObjectInfo{Key: key, SizeBytes: aws.ToInt64(out.ContentLength), ContentType: aws.ToString(out.ContentType)}, nil
}

// Get implements ObjectStorage.
func (s *S3) Get(ctx context.Context, key string, maxBytes int64) ([]byte, ObjectInfo, error) {
	if err := ValidateKey(key); err != nil {
		return nil, ObjectInfo{}, err
	}
	out, err := s.client.GetObject(ctx, &s3.GetObjectInput{Bucket: aws.String(s.bucket), Key: aws.String(key)})
	if err != nil {
		return nil, ObjectInfo{}, mapNotFound(err)
	}
	defer func() { _ = out.Body.Close() }()
	info := ObjectInfo{Key: key, SizeBytes: aws.ToInt64(out.ContentLength), ContentType: aws.ToString(out.ContentType)}
	if maxBytes > 0 && info.SizeBytes > maxBytes {
		return nil, info, ErrTooLarge
	}
	data, err := io.ReadAll(io.LimitReader(out.Body, maxBytes+1))
	if err != nil {
		return nil, info, fmt.Errorf("storage: read: %w", err)
	}
	if maxBytes > 0 && int64(len(data)) > maxBytes {
		return nil, info, ErrTooLarge
	}
	return data, info, nil
}

// Put implements ObjectStorage.
func (s *S3) Put(ctx context.Context, key, contentType string, data []byte) error {
	if err := ValidateKey(key); err != nil {
		return err
	}
	_, err := s.client.PutObject(ctx, &s3.PutObjectInput{
		Bucket: aws.String(s.bucket), Key: aws.String(key), Body: bytes.NewReader(data),
		ContentType: aws.String(contentType), ContentLength: aws.Int64(int64(len(data))),
	})
	if err != nil {
		return fmt.Errorf("storage: put: %w", err)
	}
	return nil
}

// Delete implements ObjectStorage. Deleting a missing object is not an error.
func (s *S3) Delete(ctx context.Context, key string) error {
	if err := ValidateKey(key); err != nil {
		return err
	}
	_, err := s.client.DeleteObject(ctx, &s3.DeleteObjectInput{Bucket: aws.String(s.bucket), Key: aws.String(key)})
	if err != nil && !errors.Is(mapNotFound(err), ErrNotFound) {
		return fmt.Errorf("storage: delete: %w", err)
	}
	return nil
}

func mapNotFound(err error) error {
	var apiErr smithy.APIError
	if errors.As(err, &apiErr) {
		code := apiErr.ErrorCode()
		if code == "NotFound" || code == "NoSuchKey" || strings.Contains(code, "404") {
			return ErrNotFound
		}
	}
	return fmt.Errorf("storage: %w", err)
}
