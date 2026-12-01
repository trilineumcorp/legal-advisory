package password

import (
	"errors"
	"runtime"
	"strings"
	"sync"
	"testing"
)

// fast keeps tests quick; production uses DefaultParams.
var fast = Params{Memory: 1024, Iterations: 1, Parallelism: 1, SaltLength: 16, KeyLength: 32}

func TestHashAndVerify(t *testing.T) {
	h := NewHasher(fast)
	enc, err := h.Hash("correct horse battery")
	if err != nil {
		t.Fatal(err)
	}
	if !strings.HasPrefix(enc, "$argon2id$v=19$m=1024,t=1,p=1$") {
		t.Fatalf("unexpected encoding %q", enc)
	}
	if _, err := h.Verify("correct horse battery", enc); err != nil {
		t.Fatalf("verify: %v", err)
	}
	if _, err := h.Verify("wrong horse battery", enc); !errors.Is(err, ErrMismatch) {
		t.Fatalf("expected mismatch, got %v", err)
	}
	other, _ := h.Hash("correct horse battery")
	if other == enc {
		t.Fatal("hashes must be salted")
	}
}

func TestNeedsRehashWhenParamsIncrease(t *testing.T) {
	old := NewHasher(fast)
	enc, _ := old.Hash("correct horse battery")
	stronger := NewHasher(Params{Memory: 2048, Iterations: 2, Parallelism: 1, SaltLength: 16, KeyLength: 32})
	rehash, err := stronger.Verify("correct horse battery", enc)
	if err != nil || !rehash {
		t.Fatalf("expected rehash=true, got %v %v", rehash, err)
	}
	if rehash, _ := old.Verify("correct horse battery", enc); rehash {
		t.Fatal("same params must not need rehash")
	}
}

func TestRejectsMalformedHashes(t *testing.T) {
	h := NewHasher(fast)
	for _, bad := range []string{"", "plaintext", "$2a$10$bcrypt", "$argon2id$v=19$m=1024,t=1,p=1$!!$!!",
		"$argon2i$v=19$m=1024,t=1,p=1$c2FsdHNhbHQ$aGFzaGhhc2hoYXNoaGFzaA", "$argon2id$v=19$m=99999999,t=1,p=1$c2FsdHNhbHQ$aGFzaGhhc2hoYXNoaGFzaA"} {
		if _, err := h.Verify("x", bad); !errors.Is(err, ErrInvalidHash) {
			t.Errorf("%q: expected ErrInvalidHash, got %v", bad, err)
		}
	}
}

func TestPolicy(t *testing.T) {
	cases := map[string]string{
		"short":                    "too_short",
		strings.Repeat("a", 129):   "too_long",
		"aaaaaaaaaaaa":             "too_weak",
		"Password123":              "too_common",
		"my+919876543210pass":      "contains_personal_info",
		"asha.rao-secure-phrase-9": "contains_personal_info",
	}
	for pw, code := range cases {
		err := Validate(pw, "+919876543210", "asha.rao", "Asha Rao")
		var pe *PolicyError
		if !errors.As(err, &pe) || pe.Code != code {
			t.Errorf("%q: expected %s, got %v", pw, code, err)
		}
		if pe != nil && strings.Contains(pe.Message, pw) {
			t.Errorf("message must not echo the password")
		}
	}
	if err := Validate("plum-orbit-candle-42", "+919876543210", "asha.rao"); err != nil {
		t.Fatalf("good password rejected: %v", err)
	}
}

// Many sign-ins at once never run more than MaxConcurrent derivations, so
// memory stays at MaxConcurrent × Params.Memory however many arrive.
func TestConcurrentDerivationsAreBounded(t *testing.T) {
	h := NewHasher(Params{Memory: 8 * 1024, Iterations: 1, Parallelism: 1, SaltLength: 16, KeyLength: 32})
	encoded, err := h.Hash("correct horse battery")
	if err != nil {
		t.Fatal(err)
	}
	peak.Store(0)
	var wg sync.WaitGroup
	for range 64 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if _, err := h.Verify("correct horse battery", encoded); err != nil {
				t.Error(err)
			}
		}()
	}
	wg.Wait()
	if p := int(peak.Load()); p > MaxConcurrent || p < 1 {
		t.Fatalf("peak concurrent derivations %d, limit %d", p, MaxConcurrent)
	}
}

// BenchmarkVerifyConcurrent measures sign-ins arriving together with the
// production parameters, with the concurrency limit and (for comparison)
// without it. "MB-heap-sys" is the memory the Go heap took from the OS.
func BenchmarkVerifyConcurrent(b *testing.B) {
	for _, limit := range []int{MaxConcurrent, 256} {
		b.Run(map[bool]string{true: "limited", false: "unlimited"}[limit == MaxConcurrent], func(b *testing.B) {
			saved := slots
			slots = make(chan struct{}, limit)
			defer func() { slots = saved }()
			h := NewHasher(DefaultParams)
			encoded, _ := h.Hash("correct horse battery")
			runtime.GC()
			b.ResetTimer()
			b.SetParallelism(2) // 2 × GOMAXPROCS sign-ins at once
			b.RunParallel(func(pb *testing.PB) {
				for pb.Next() {
					_, _ = h.Verify("correct horse battery", encoded)
				}
			})
			b.StopTimer()
			var after runtime.MemStats
			runtime.ReadMemStats(&after)
			b.ReportMetric(float64(after.HeapSys)/(1<<20), "MB-heap-sys")
		})
	}
}
