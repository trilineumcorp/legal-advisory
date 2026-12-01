package antivirus

import (
	"bytes"
	"context"
	"encoding/binary"
	"io"
	"net"
	"strings"
	"sync"
	"testing"
)

// FakeClamd is a minimal clamd for tests: it speaks INSTREAM and reports
// the EICAR test string as "Eicar-Test-Signature". It never scans anything.
type FakeClamd struct {
	ln net.Listener

	mu       sync.Mutex
	received []byte
	scans    int

	// Reply, when set, is returned instead of the computed verdict.
	Reply string
	// Hang makes the daemon read the stream and never answer.
	Hang bool
}

// StartFakeClamd listens on a random local port until the test ends.
func StartFakeClamd(t testing.TB) *FakeClamd {
	t.Helper()
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	f := &FakeClamd{ln: ln}
	t.Cleanup(func() { _ = ln.Close() })
	go f.serve()
	return f
}

// Addr is the daemon's address.
func (f *FakeClamd) Addr() string { return f.ln.Addr().String() }

// Received returns the last stream scanned.
func (f *FakeClamd) Received() []byte {
	f.mu.Lock()
	defer f.mu.Unlock()
	return bytes.Clone(f.received)
}

// Scans counts completed scans.
func (f *FakeClamd) Scans() int {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.scans
}

func (f *FakeClamd) serve() {
	for {
		conn, err := f.ln.Accept()
		if err != nil {
			return
		}
		go f.handle(conn)
	}
}

func (f *FakeClamd) handle(conn net.Conn) {
	defer func() { _ = conn.Close() }()
	cmd := make([]byte, len("zINSTREAM\x00"))
	if _, err := io.ReadFull(conn, cmd); err != nil || string(cmd) != "zINSTREAM\x00" {
		return
	}
	var data []byte
	for {
		var size [4]byte
		if _, err := io.ReadFull(conn, size[:]); err != nil {
			return
		}
		n := binary.BigEndian.Uint32(size[:])
		if n == 0 {
			break
		}
		chunk := make([]byte, n)
		if _, err := io.ReadFull(conn, chunk); err != nil {
			return
		}
		data = append(data, chunk...)
	}
	f.mu.Lock()
	f.received = data
	f.scans++
	reply, hang := f.Reply, f.Hang
	f.mu.Unlock()
	if hang {
		_, _ = io.Copy(io.Discard, conn) // until the client gives up
		return
	}
	if reply == "" {
		reply = "stream: OK"
		if strings.Contains(string(data), "EICAR-STANDARD-ANTIVIRUS-TEST-FILE") {
			reply = "stream: Eicar-Test-Signature FOUND"
		}
	}
	_, _ = conn.Write([]byte(reply + "\x00"))
}
