package documents

import (
	"path"
	"strings"
	"unicode"
	"unicode/utf8"
)

// Extensions accepted for each type; the first is used when a name has none
// of them.
var extensions = map[string][]string{
	"application/pdf": {".pdf"},
	"image/jpeg":      {".jpg", ".jpeg"},
	"image/png":       {".png"},
}

const maxFilenameBytes = 255

// SafeFilename turns a user-supplied file name into one that is safe to
// store, show and put in a Content-Disposition header. File names are
// display metadata only: object keys never contain them.
//
//   - only the base name is kept ("../../etc/passwd" → "passwd"), with
//     backslashes treated as separators;
//   - control, format and bidirectional-override characters are removed
//     (so "invoice" + U+202E + "fdp.exe", which displays as
//     "invoiceexe.pdf", cannot pose as a PDF), as are quotes;
//   - leading dots and spaces are removed (no hidden or relative names);
//   - the extension must match the verified content type; otherwise the
//     right one replaces it ("contract.exe" as a PDF → "contract.pdf");
//   - at most 255 bytes, cut on a character boundary, keeping the extension.
//
// It returns false when nothing usable is left.
func SafeFilename(name, contentType string) (string, bool) {
	name = strings.ReplaceAll(name, "\\", "/")
	name = path.Base(strings.TrimSpace(name))
	name = strings.Map(func(r rune) rune {
		switch {
		case r == '"' || r == '/' || r == utf8.RuneError:
			return -1
		case unicode.IsSpace(r): // line breaks and tabs become spaces
			return ' '
		case unicode.IsControl(r), unicode.Is(unicode.Cf, r), unicode.Is(unicode.Bidi_Control, r):
			return -1
		}
		return r
	}, name)
	name = strings.TrimLeft(strings.TrimSpace(name), ". ")
	name = strings.Join(strings.Fields(name), " ")
	if name == "" || name == "." || name == ".." {
		return "", false
	}
	allowed := extensions[contentType]
	if len(allowed) == 0 {
		return "", false
	}
	ext := strings.ToLower(path.Ext(name))
	stem := strings.TrimSuffix(name, path.Ext(name))
	match := ""
	for _, a := range allowed {
		if ext == a {
			match = path.Ext(name) // keep the user's case
		}
	}
	if match == "" {
		match = allowed[0]
	}
	stem = strings.TrimRight(stem, ". ")
	if stem == "" {
		stem = "document"
	}
	if room := maxFilenameBytes - len(match); len(stem) > room {
		cut := room
		for cut > 0 && !utf8.RuneStart(stem[cut]) {
			cut--
		}
		stem = strings.TrimRight(stem[:cut], ". ")
	}
	return stem + match, true
}
