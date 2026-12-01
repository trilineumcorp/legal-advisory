package sealbox

import (
	"bytes"
	"crypto/rand"
	"errors"
	"testing"
)

func key(t *testing.T, id string) Key {
	t.Helper()
	k := Key{ID: id, Secret: make([]byte, 32)}
	if _, err := rand.Read(k.Secret); err != nil {
		t.Fatal(err)
	}
	return k
}

func TestSealOpen(t *testing.T) {
	b, err := New(key(t, "k1"))
	if err != nil {
		t.Fatal(err)
	}
	ad := []byte("conversation|message")
	sealed, err := b.Seal([]byte("privileged advice"), ad)
	if err != nil {
		t.Fatal(err)
	}
	if bytes.Contains(sealed, []byte("privileged")) {
		t.Fatal("plaintext visible in ciphertext")
	}
	if KeyID(sealed) != "k1" {
		t.Fatalf("key id %q", KeyID(sealed))
	}
	got, err := b.Open(sealed, ad)
	if err != nil || string(got) != "privileged advice" {
		t.Fatalf("open = %q, %v", got, err)
	}
	again, _ := b.Seal([]byte("privileged advice"), ad)
	if bytes.Equal(again, sealed) {
		t.Fatal("nonce reused")
	}
}

func TestOpenRejects(t *testing.T) {
	b, _ := New(key(t, "k1"))
	other, _ := New(key(t, "k1"))
	sealed, _ := b.Seal([]byte("hello"), []byte("row-1"))

	cases := map[string]func() ([]byte, error){
		"wrong additional data":  func() ([]byte, error) { return b.Open(sealed, []byte("row-2")) },
		"different key, same id": func() ([]byte, error) { return other.Open(sealed, []byte("row-1")) },
		"tampered": func() ([]byte, error) {
			c := bytes.Clone(sealed)
			c[len(c)-1] ^= 1
			return b.Open(c, []byte("row-1"))
		},
		"truncated":     func() ([]byte, error) { return b.Open(sealed[:10], []byte("row-1")) },
		"empty":         func() ([]byte, error) { return b.Open(nil, nil) },
		"wrong version": func() ([]byte, error) { c := bytes.Clone(sealed); c[0] = 9; return b.Open(c, []byte("row-1")) },
	}
	for name, open := range cases {
		if _, err := open(); !errors.Is(err, ErrOpen) {
			t.Errorf("%s: err = %v, want ErrOpen", name, err)
		}
	}
}

func TestRotation(t *testing.T) {
	old := key(t, "k1")
	before, _ := New(old)
	sealed, _ := before.Seal([]byte("from last year"), nil)

	rotated, err := New(key(t, "k2"), old)
	if err != nil {
		t.Fatal(err)
	}
	if got, err := rotated.Open(sealed, nil); err != nil || string(got) != "from last year" {
		t.Fatalf("old data after rotation: %q, %v", got, err)
	}
	fresh, _ := rotated.Seal([]byte("new"), nil)
	if KeyID(fresh) != "k2" {
		t.Fatalf("sealed with %q, want the active key", KeyID(fresh))
	}
	if _, err := before.Open(fresh, nil); !errors.Is(err, ErrOpen) {
		t.Fatal("a box without the new key opened new data")
	}
}

func TestNewValidates(t *testing.T) {
	if _, err := New(Key{ID: "k1", Secret: make([]byte, 16)}); err == nil {
		t.Error("short key accepted")
	}
	if _, err := New(Key{Secret: make([]byte, 32)}); err == nil {
		t.Error("empty key id accepted")
	}
	k := key(t, "k1")
	if _, err := New(k, k); err == nil {
		t.Error("duplicate key id accepted")
	}
}
