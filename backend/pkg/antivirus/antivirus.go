// Package antivirus is the malware-scanning integration point for uploaded
// files (docs/DOCUMENTS.md §5).
//
// [Scanner] is the contract the rest of the backend uses. [ClamAV] talks to
// a clamd daemon over TCP with the INSTREAM command; another engine (a cloud
// scanning API, a sidecar) only needs to implement Scanner. A nil Scanner
// means scanning is disabled, which configuration allows in development only.
package antivirus

import (
	"bufio"
	"context"
	"encoding/binary"
	"errors"
	"fmt"
	"net"
	"strings"
	"time"
)

// Verdict is the outcome of a scan.
type Verdict struct {
	// Clean is true when no threat was found.
	Clean bool
	// Signature names the threat when Clean is false.
	Signature string
}

// Scanner checks file content for malware.
type Scanner interface {
	// Scan returns a verdict, or an error when the file could not be
	// scanned (the scanner is down, timed out or refused the file). An error
	// is never a verdict: callers must not treat the file as clean.
	Scan(ctx context.Context, data []byte) (Verdict, error)
	// Name identifies the engine in stored scan results and logs.
	Name() string
}

// ErrUnavailable wraps failures to reach or use the scanner.
var ErrUnavailable = errors.New("antivirus: scanner unavailable")

// ClamAV scans with a clamd daemon (INSTREAM over TCP).
type ClamAV struct {
	addr    string
	timeout time.Duration
	// chunk is the INSTREAM chunk size; it must stay below clamd's
	// StreamMaxLength.
	chunk int
}

// NewClamAV returns a client for clamd at addr ("host:port").
func NewClamAV(addr string, timeout time.Duration) *ClamAV {
	if timeout <= 0 {
		timeout = 30 * time.Second
	}
	return &ClamAV{addr: addr, timeout: timeout, chunk: 64 << 10}
}

// Name implements Scanner.
func (c *ClamAV) Name() string { return "clamav" }

// Scan implements Scanner.
func (c *ClamAV) Scan(ctx context.Context, data []byte) (Verdict, error) {
	ctx, cancel := context.WithTimeout(ctx, c.timeout)
	defer cancel()
	var d net.Dialer
	conn, err := d.DialContext(ctx, "tcp", c.addr)
	if err != nil {
		return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
	}
	defer func() { _ = conn.Close() }()
	if deadline, ok := ctx.Deadline(); ok {
		_ = conn.SetDeadline(deadline)
	}

	w := bufio.NewWriter(conn)
	if _, err := w.WriteString("zINSTREAM\x00"); err != nil {
		return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
	}
	var size [4]byte
	for off := 0; off < len(data); off += c.chunk {
		end := min(off+c.chunk, len(data))
		binary.BigEndian.PutUint32(size[:], uint32(end-off)) //nolint:gosec // chunk is at most 64 KiB
		if _, err := w.Write(size[:]); err != nil {
			return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
		}
		if _, err := w.Write(data[off:end]); err != nil {
			return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
		}
	}
	binary.BigEndian.PutUint32(size[:], 0) // end of stream
	if _, err := w.Write(size[:]); err != nil {
		return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
	}
	if err := w.Flush(); err != nil {
		return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
	}
	reply, err := bufio.NewReader(conn).ReadString(0)
	if err != nil && reply == "" {
		return Verdict{}, fmt.Errorf("%w: %w", ErrUnavailable, err)
	}
	return parseReply(reply)
}

// parseReply reads "stream: OK", "stream: <name> FOUND" or "... ERROR".
func parseReply(reply string) (Verdict, error) {
	reply = strings.TrimSpace(strings.TrimRight(reply, "\x00"))
	body := strings.TrimSpace(strings.TrimPrefix(reply, "stream:"))
	switch {
	case body == "OK":
		return Verdict{Clean: true}, nil
	case strings.HasSuffix(body, " FOUND"):
		return Verdict{Signature: CleanSignature(strings.TrimSuffix(body, " FOUND"))}, nil
	default:
		// "INSTREAM size limit exceeded. ERROR" and the like.
		return Verdict{}, fmt.Errorf("%w: unexpected reply %q", ErrUnavailable, CleanSignature(body))
	}
}

// CleanSignature keeps a threat name safe to store and log: printable ASCII
// only, at most 200 characters.
func CleanSignature(s string) string {
	s = strings.Map(func(r rune) rune {
		if r < 0x20 || r > 0x7e {
			return -1
		}
		return r
	}, strings.TrimSpace(s))
	if len(s) > 200 {
		s = s[:200]
	}
	if s == "" {
		return "unknown"
	}
	return s
}
