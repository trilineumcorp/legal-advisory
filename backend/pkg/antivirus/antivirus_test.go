package antivirus

import (
	"bytes"
	"context"
	"errors"
	"testing"
	"time"
)

// EICAR is the standard antivirus test string (harmless by design).
const eicar = `X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*`

func TestClamAVVerdicts(t *testing.T) {
	srv := StartFakeClamd(t)
	c := NewClamAV(srv.Addr(), 5*time.Second)
	c.chunk = 7 // several chunks, to exercise the framing

	v, err := c.Scan(context.Background(), []byte("%PDF-1.7 an ordinary document"))
	if err != nil || !v.Clean {
		t.Fatalf("clean file: %+v %v", v, err)
	}
	v, err = c.Scan(context.Background(), []byte("%PDF-1.7 "+eicar))
	if err != nil || v.Clean || v.Signature != "Eicar-Test-Signature" {
		t.Fatalf("infected file: %+v %v", v, err)
	}
	if got := srv.Received(); !bytes.Contains(got, []byte(eicar)) {
		t.Fatal("the stream was not reassembled from its chunks")
	}
	if c.Name() != "clamav" {
		t.Fatal(c.Name())
	}
}

func TestClamAVFailures(t *testing.T) {
	// Nothing listening.
	c := NewClamAV("127.0.0.1:1", time.Second)
	if _, err := c.Scan(context.Background(), []byte("x")); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("no daemon: %v", err)
	}
	// The daemon refuses the file.
	srv := StartFakeClamd(t)
	srv.Reply = "stream: INSTREAM size limit exceeded. ERROR"
	if _, err := NewClamAV(srv.Addr(), time.Second).Scan(context.Background(), []byte("x")); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("error reply: %v", err)
	}
	// The daemon hangs.
	srv.Reply = ""
	srv.Hang = true
	start := time.Now()
	if _, err := NewClamAV(srv.Addr(), 300*time.Millisecond).Scan(context.Background(), []byte("x")); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("hanging daemon: %v", err)
	}
	if time.Since(start) > 3*time.Second {
		t.Fatal("the timeout was not applied")
	}
}

func TestParseReply(t *testing.T) {
	cases := map[string]Verdict{
		"stream: OK\x00":                         {Clean: true},
		"stream: Win.Test.EICAR_HDB-1 FOUND\x00": {Signature: "Win.Test.EICAR_HDB-1"},
		"stream: Evil\x1b[31m FOUND":             {Signature: "Evil[31m"},
	}
	for in, want := range cases {
		got, err := parseReply(in)
		if err != nil || got != want {
			t.Errorf("parseReply(%q) = %+v %v", in, got, err)
		}
	}
	if _, err := parseReply("garbage"); !errors.Is(err, ErrUnavailable) {
		t.Error("an unknown reply was accepted")
	}
}
