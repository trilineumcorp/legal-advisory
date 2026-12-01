package users

import (
	"bytes"
	"errors"
	"image"
	"image/color"
	"image/jpeg"
	_ "image/png" // registers the PNG decoder

	"golang.org/x/image/draw"
	_ "golang.org/x/image/webp" // registers the WebP decoder
)

// Avatar limits.
const (
	avatarMaxUploadBytes = 5 << 20 // 5 MiB
	avatarMinSide        = 64
	avatarMaxSourceSide  = 8000
	avatarMaxPixels      = 40_000_000 // guards against decompression bombs
	avatarOutputSide     = 512
	avatarJPEGQuality    = 85
)

// avatarTypes maps accepted upload content types to image.Decode format names.
var avatarTypes = map[string]string{
	"image/jpeg": "jpeg",
	"image/png":  "png",
	"image/webp": "webp",
}

func avatarTypeSet() map[string]struct{} {
	out := make(map[string]struct{}, len(avatarTypes))
	for t := range avatarTypes {
		out[t] = struct{}{}
	}
	return out
}

var (
	errNotAnImage    = errors.New("avatar: not a supported image")
	errTypeMismatch  = errors.New("avatar: content does not match the declared type")
	errImageTooSmall = errors.New("avatar: image too small")
	errImageTooLarge = errors.New("avatar: image dimensions too large")
)

// sanitizeAvatar decodes an uploaded image and re-encodes it as a fresh
// JPEG of at most avatarOutputSide pixels. Re-encoding drops all metadata
// (EXIF, GPS location, comments) and any payload hidden in the original
// file, so the stored object is always a plain image the server produced.
func sanitizeAvatar(data []byte, declaredType string) ([]byte, error) {
	want, ok := avatarTypes[declaredType]
	if !ok {
		return nil, errNotAnImage
	}
	// Read dimensions before decoding pixels, so huge images are refused cheaply.
	cfg, format, err := image.DecodeConfig(bytes.NewReader(data))
	if err != nil {
		return nil, errNotAnImage
	}
	if format != want {
		return nil, errTypeMismatch
	}
	if cfg.Width < avatarMinSide || cfg.Height < avatarMinSide {
		return nil, errImageTooSmall
	}
	if cfg.Width > avatarMaxSourceSide || cfg.Height > avatarMaxSourceSide || cfg.Width*cfg.Height > avatarMaxPixels {
		return nil, errImageTooLarge
	}
	src, _, err := image.Decode(bytes.NewReader(data))
	if err != nil {
		return nil, errNotAnImage
	}

	w, h := scaledSize(cfg.Width, cfg.Height, avatarOutputSide)
	dst := image.NewRGBA(image.Rect(0, 0, w, h))
	// JPEG has no transparency: composite onto white.
	draw.Draw(dst, dst.Bounds(), image.NewUniform(color.White), image.Point{}, draw.Src)
	draw.CatmullRom.Scale(dst, dst.Bounds(), src, src.Bounds(), draw.Over, nil)

	var out bytes.Buffer
	if err := jpeg.Encode(&out, dst, &jpeg.Options{Quality: avatarJPEGQuality}); err != nil {
		return nil, err
	}
	return out.Bytes(), nil
}

// scaledSize fits w×h inside limit×limit, preserving the aspect ratio and never
// enlarging.
func scaledSize(w, h, limit int) (int, int) {
	if w <= limit && h <= limit {
		return w, h
	}
	if w >= h {
		return limit, maxInt(1, h*limit/w)
	}
	return maxInt(1, w*limit/h), limit
}

func maxInt(a, b int) int {
	if a > b {
		return a
	}
	return b
}
