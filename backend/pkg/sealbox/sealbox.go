// Package sealbox encrypts small application fields (chat messages, notes)
// with AES-256-GCM before they are stored (docs/SECURITY.md §7).
//
// Ciphertexts carry the ID of the key that sealed them, so keys can be
// rotated: new data is sealed with the active key and older keys stay
// available for opening until the data is re-encrypted. Each ciphertext is
// bound to its row through additional data (for example the message and
// conversation IDs), so a ciphertext copied to another row does not open.
//
// Format: version (1 byte, 0x01) | key ID length (1 byte) | key ID |
// nonce (12 bytes) | ciphertext and tag.
//
// Keys come from configuration. In production they are expected to be
// data keys issued and wrapped by KMS (envelope encryption); unwrapping
// happens before the key reaches this package.
package sealbox

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"errors"
	"fmt"
)

const (
	version  = 0x01
	keySize  = 32
	maxKeyID = 32
)

// ErrOpen is returned for ciphertexts that cannot be opened: unknown key,
// tampered data or the wrong additional data. Callers must not reveal why.
var ErrOpen = errors.New("sealbox: cannot open")

// Key is one AES-256 key and its stable ID.
type Key struct {
	ID     string
	Secret []byte
}

// Box seals with the active key and opens with any known key.
type Box struct {
	active string
	aeads  map[string]cipher.AEAD
}

// New builds a Box. active is used for sealing; every key (including the
// active one) can open.
func New(active Key, previous ...Key) (*Box, error) {
	b := &Box{active: active.ID, aeads: map[string]cipher.AEAD{}}
	for _, k := range append([]Key{active}, previous...) {
		if k.ID == "" || len(k.ID) > maxKeyID {
			return nil, fmt.Errorf("sealbox: key ID must be 1-%d bytes", maxKeyID)
		}
		if len(k.Secret) != keySize {
			return nil, fmt.Errorf("sealbox: key %q must be %d bytes", k.ID, keySize)
		}
		if _, dup := b.aeads[k.ID]; dup {
			return nil, fmt.Errorf("sealbox: duplicate key ID %q", k.ID)
		}
		block, err := aes.NewCipher(k.Secret)
		if err != nil {
			return nil, err
		}
		aead, err := cipher.NewGCM(block)
		if err != nil {
			return nil, err
		}
		b.aeads[k.ID] = aead
	}
	return b, nil
}

// Seal encrypts plaintext bound to ad.
func (b *Box) Seal(plaintext, ad []byte) ([]byte, error) {
	aead := b.aeads[b.active]
	nonce := make([]byte, aead.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return nil, err
	}
	out := make([]byte, 0, 2+len(b.active)+len(nonce)+len(plaintext)+aead.Overhead())
	out = append(out, version, byte(len(b.active))) //nolint:gosec // key IDs are 1-32 bytes (checked in New)
	out = append(out, b.active...)
	out = append(out, nonce...)
	return aead.Seal(out, nonce, plaintext, ad), nil
}

// Open decrypts a ciphertext produced by Seal with the same ad.
func (b *Box) Open(sealed, ad []byte) ([]byte, error) {
	if len(sealed) < 2 || sealed[0] != version {
		return nil, ErrOpen
	}
	idLen := int(sealed[1])
	if len(sealed) < 2+idLen {
		return nil, ErrOpen
	}
	aead, ok := b.aeads[string(sealed[2:2+idLen])]
	if !ok {
		return nil, ErrOpen
	}
	rest := sealed[2+idLen:]
	if len(rest) < aead.NonceSize()+aead.Overhead() {
		return nil, ErrOpen
	}
	plain, err := aead.Open(nil, rest[:aead.NonceSize()], rest[aead.NonceSize():], ad)
	if err != nil {
		return nil, ErrOpen
	}
	return plain, nil
}

// KeyID returns the ID of the key that sealed a ciphertext ("" if malformed).
func KeyID(sealed []byte) string {
	if len(sealed) < 2 || sealed[0] != version || len(sealed) < 2+int(sealed[1]) {
		return ""
	}
	return string(sealed[2 : 2+int(sealed[1])])
}
