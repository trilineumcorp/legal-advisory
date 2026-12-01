//go:build perf

package perf

import (
	"fmt"
	"os"
	"runtime"
	"slices"
	"strconv"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// TestConcurrentLoad sends a mix of the common requests from many workers at
// once (production pool: 20 connections) and reports throughput, latency,
// connection-pool waits, heap growth, and whether every goroutine the
// requests started has finished afterwards.
func TestConcurrentLoad(t *testing.T) {
	e := setup(t)
	workers, _ := strconv.Atoi(os.Getenv("PERF_WORKERS"))
	if workers <= 0 {
		workers = 64
	}
	duration := 10 * time.Second
	mix := []endpoint{}
	for _, ep := range endpoints() {
		switch ep.name {
		case "lawyers: default", "lawyers: city + rating", "lawyer profile", "lawyer services", "lawyer availability (7 days)",
			"client: me", "client: bookings", "client: booking", "client: notifications", "client: unread count",
			"lawyer: bookings", "lawyer: earnings", "admin: bookings", "admin: dashboard":
			mix = append(mix, ep)
		}
	}
	runtime.GC()
	var before runtime.MemStats
	runtime.ReadMemStats(&before)
	goroutines := runtime.NumGoroutine()
	poolBefore := e.pool.Stat()

	var (
		mu    sync.Mutex
		times []time.Duration
		fails atomic.Int64
		total atomic.Int64
		stop  = make(chan struct{})
		wg    sync.WaitGroup
	)
	for w := range workers {
		wg.Add(1)
		go func() {
			defer wg.Done()
			local := make([]time.Duration, 0, 1024)
			for i := w; ; i++ {
				select {
				case <-stop:
					mu.Lock()
					times = append(times, local...)
					mu.Unlock()
					return
				default:
				}
				ep := mix[i%len(mix)]
				path, tok := ep.path(e.sample, i)
				r := e.get(path, tok)
				total.Add(1)
				if r.status != 200 {
					fails.Add(1)
				}
				local = append(local, r.elapsed)
			}
		}()
	}
	time.Sleep(duration)
	close(stop)
	wg.Wait()

	slices.Sort(times)
	n := len(times)
	pool := e.pool.Stat()
	var after runtime.MemStats
	runtime.GC()
	runtime.ReadMemStats(&after)
	t.Logf("\nworkers %d, %v: %d requests, %.0f req/s, %d failed\nlatency p50 %s, p95 %s, p99 %s, max %s\n"+
		"pool: max %d conns, %d acquires waited (%.1f ms total wait), %d new connections\n"+
		"heap in use %.1f MB -> %.1f MB",
		workers, duration, n, float64(n)/duration.Seconds(), fails.Load(),
		fmtDur(times[n/2]), fmtDur(times[n*95/100]), fmtDur(times[n*99/100]), fmtDur(times[n-1]),
		pool.MaxConns(), pool.EmptyAcquireCount()-poolBefore.EmptyAcquireCount(),
		float64((pool.AcquireDuration()-poolBefore.AcquireDuration()).Microseconds())/1000,
		pool.NewConnsCount()-poolBefore.NewConnsCount(),
		float64(before.HeapInuse)/(1<<20), float64(after.HeapInuse)/(1<<20))
	if fails.Load() > 0 {
		t.Errorf("%d requests failed", fails.Load())
	}

	// Goroutine leaks: once the requests are done, nothing they started may
	// still be running (timers, background sends, pool goroutines excepted
	// within a small margin).
	deadline := time.Now().Add(5 * time.Second)
	for runtime.NumGoroutine() > goroutines+5 && time.Now().Before(deadline) {
		time.Sleep(100 * time.Millisecond)
	}
	if g := runtime.NumGoroutine(); g > goroutines+5 {
		buf := make([]byte, 1<<20)
		t.Errorf("goroutines: %d before the load, %d after\n%s", goroutines, g, buf[:runtime.Stack(buf, true)])
	} else {
		t.Logf("goroutines: %d before, %d after", goroutines, g)
	}
	if growth := float64(after.HeapInuse) - float64(before.HeapInuse); growth > 64<<20 {
		t.Errorf("heap grew by %s during the load", fmt.Sprintf("%.0f MB", growth/(1<<20)))
	}
}
