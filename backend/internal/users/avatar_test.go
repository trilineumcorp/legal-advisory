package users

import (
	"bytes"
	"encoding/binary"
	"errors"
	"hash/crc32"
	"image"
	"image/color"
	"image/jpeg"
	"image/png"
	"testing"
)

func testImage(w, h int) image.Image {
	img := image.NewRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			img.Set(x, y, color.RGBA{uint8(x), uint8(y), 120, 255})
		}
	}
	return img
}

func encodeJPEG(t *testing.T, img image.Image) []byte {
	t.Helper()
	var b bytes.Buffer
	if err := jpeg.Encode(&b, img, nil); err != nil {
		t.Fatal(err)
	}
	return b.Bytes()
}

func encodePNG(t *testing.T, img image.Image) []byte {
	t.Helper()
	var b bytes.Buffer
	if err := png.Encode(&b, img); err != nil {
		t.Fatal(err)
	}
	return b.Bytes()
}

// withEXIF inserts an APP1 EXIF segment carrying a fake GPS marker right
// after the JPEG SOI marker.
func withEXIF(jpg []byte) []byte {
	payload := append([]byte("Exif\x00\x00"), []byte("GPSLatitude=12.9716;SECRET-LOCATION")...)
	seg := []byte{0xFF, 0xE1, byte((len(payload) + 2) >> 8), byte(len(payload) + 2)}
	seg = append(seg, payload...)
	out := append([]byte{}, jpg[:2]...)
	out = append(out, seg...)
	return append(out, jpg[2:]...)
}

func TestSanitizeStripsMetadataAndResizes(t *testing.T) {
	src := withEXIF(encodeJPEG(t, testImage(1600, 900)))
	if !bytes.Contains(src, []byte("SECRET-LOCATION")) {
		t.Fatal("test fixture should contain EXIF")
	}
	out, err := sanitizeAvatar(src, "image/jpeg")
	if err != nil {
		t.Fatal(err)
	}
	if bytes.Contains(out, []byte("Exif")) || bytes.Contains(out, []byte("SECRET-LOCATION")) {
		t.Fatal("metadata must be removed")
	}
	cfg, format, err := image.DecodeConfig(bytes.NewReader(out))
	if err != nil || format != "jpeg" || cfg.Width != 512 || cfg.Height != 288 {
		t.Fatalf("expected 512x288 jpeg, got %s %dx%d %v", format, cfg.Width, cfg.Height, err)
	}
}

func TestSanitizeConvertsPNGToJPEG(t *testing.T) {
	out, err := sanitizeAvatar(encodePNG(t, testImage(300, 400)), "image/png")
	if err != nil {
		t.Fatal(err)
	}
	cfg, format, _ := image.DecodeConfig(bytes.NewReader(out))
	if format != "jpeg" || cfg.Width != 300 || cfg.Height != 400 {
		t.Fatalf("small images keep their size: %s %dx%d", format, cfg.Width, cfg.Height)
	}
}

func TestSanitizeRejects(t *testing.T) {
	jpg := encodeJPEG(t, testImage(200, 200))
	cases := map[string]struct {
		data     []byte
		declared string
		want     error
	}{
		"not an image":       {[]byte("<?php system($_GET['c']); ?>"), "image/jpeg", errNotAnImage},
		"declared png":       {jpg, "image/png", errTypeMismatch},
		"unsupported type":   {jpg, "image/gif", errNotAnImage},
		"too small":          {encodeJPEG(t, testImage(20, 20)), "image/jpeg", errImageTooSmall},
		"truncated":          {jpg[:len(jpg)/3], "image/jpeg", errNotAnImage},
		"html polyglot text": {[]byte("<html><script>alert(1)</script></html>"), "image/png", errNotAnImage},
	}
	for name, tc := range cases {
		if _, err := sanitizeAvatar(tc.data, tc.declared); !errors.Is(err, tc.want) {
			t.Errorf("%s: got %v want %v", name, err, tc.want)
		}
	}
}

func TestSanitizeRejectsDecompressionBomb(t *testing.T) {
	// A PNG header claiming 50000x50000 pixels: rejected from the header alone.
	var b bytes.Buffer
	_ = png.Encode(&b, image.NewGray(image.Rect(0, 0, 1, 1)))
	data := b.Bytes()
	// IHDR width/height live at bytes 16..23.
	bomb := append([]byte{}, data...)
	for i, v := range []byte{0x00, 0x00, 0xC3, 0x50, 0x00, 0x00, 0xC3, 0x50} {
		bomb[16+i] = v
	}
	// Keep the IHDR chunk valid: its CRC covers the type and data (bytes 12..28).
	binary.BigEndian.PutUint32(bomb[29:33], crc32.ChecksumIEEE(bomb[12:29]))
	if _, err := sanitizeAvatar(bomb, "image/png"); !errors.Is(err, errImageTooLarge) {
		t.Fatalf("expected errImageTooLarge, got %v", err)
	}
}

func TestScaledSize(t *testing.T) {
	cases := [][4]int{{1024, 512, 512, 256}, {512, 1024, 256, 512}, {100, 80, 100, 80}, {5000, 1, 512, 1}}
	for _, c := range cases {
		if w, h := scaledSize(c[0], c[1], 512); w != c[2] || h != c[3] {
			t.Errorf("%dx%d -> %dx%d, want %dx%d", c[0], c[1], w, h, c[2], c[3])
		}
	}
}
