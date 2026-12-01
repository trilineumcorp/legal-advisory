package documents

import (
	"strings"
	"testing"
	"unicode/utf8"
)

func TestSafeFilename(t *testing.T) {
	cases := []struct {
		in, contentType, want string
	}{
		{"Lease agreement.pdf", "application/pdf", "Lease agreement.pdf"},
		{"../../etc/passwd", "application/pdf", "passwd.pdf"},
		{`..\..\windows\system32\evil.pdf`, "application/pdf", "evil.pdf"},
		{"/absolute/path/scan.PDF", "application/pdf", "scan.PDF"},
		{"invoice\u202Efdp.exe", "application/pdf", "invoicefdp.pdf"}, // right-to-left override removed
		{"zero\u200Bwidth.png", "image/png", "zerowidth.png"},
		{"contract.exe", "application/pdf", "contract.pdf"},
		{"photo.jpeg", "image/jpeg", "photo.jpeg"},
		{"photo.png", "image/jpeg", "photo.jpg"},
		{"noextension", "image/png", "noextension.png"},
		{".htaccess", "application/pdf", "htaccess.pdf"},
		{"...hidden.pdf", "application/pdf", "hidden.pdf"},
		{"say \"hello\".pdf", "application/pdf", "say hello.pdf"},
		{"line\nbreak\ttab.pdf", "application/pdf", "line break tab.pdf"},
		{"  spaced   out  .pdf ", "application/pdf", "spaced out.pdf"},
		{"करार.pdf", "application/pdf", "करार.pdf"},
		{".pdf", "application/pdf", "pdf.pdf"},
		{"trailing dots....pdf", "application/pdf", "trailing dots.pdf"},
	}
	for _, c := range cases {
		got, ok := SafeFilename(c.in, c.contentType)
		if !ok || got != c.want {
			t.Errorf("SafeFilename(%q, %s) = %q, %v; want %q", c.in, c.contentType, got, ok, c.want)
		}
	}
	for _, bad := range []string{"", "   ", "..", "/", "\u202E", "\x00\x01"} {
		if got, ok := SafeFilename(bad, "application/pdf"); ok {
			t.Errorf("SafeFilename(%q) = %q, want rejected", bad, got)
		}
	}
	if _, ok := SafeFilename("x.docx", "application/msword"); ok {
		t.Error("an unsupported type was accepted")
	}
}

func TestSafeFilenameLength(t *testing.T) {
	long := strings.Repeat("अ", 200) + ".pdf" // 3 bytes per character
	got, ok := SafeFilename(long, "application/pdf")
	if !ok || len(got) > maxFilenameBytes || !strings.HasSuffix(got, ".pdf") || !utf8.ValidString(got) {
		t.Fatalf("long name: %d bytes, valid=%v, %q…", len(got), utf8.ValidString(got), got[:12])
	}
}
