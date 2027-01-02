package main

import (
	"bufio"
	"bytes"
	"context"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/anacrolix/torrent"
	"github.com/anacrolix/torrent/bencode"
	"github.com/anacrolix/torrent/metainfo"
)

func TestAddresses(t *testing.T) {
	for _, host := range []string{"127.0.0.1", "192.168.3.4", "10.0.0.1", "100.64.0.1", "169.254.169.254", "::1", "fd00::1", "::ffff:127.0.0.1", "localhost"} {
		if publicSocket("tcp", net.JoinHostPort(host, "8080"), nil) == nil {
			t.Fatal("accepted a non-public address")
		}
	}
	if publicSocket("tcp", "1.1.1.1:443", nil) != nil {
		t.Fatal("rejected a public IP")
	}
}

func check(t *testing.T, err error) {
	t.Helper()
	if err != nil {
		t.Fatal(err)
	}
}

// Exchange both metadata and pieces over real BitTorrent sockets, entirely on loopback.
func localTorrent(t *testing.T, clip []byte) *torrent.Torrent {
	dir := t.TempDir()
	pack := filepath.Join(dir, "pack")
	check(t, os.Mkdir(pack, 0700))
	check(t, os.WriteFile(filepath.Join(pack, "0.txt"), []byte("not video"), 0600))
	check(t, os.WriteFile(filepath.Join(pack, "1.S01E02.mkv"), clip, 0600))
	check(t, os.WriteFile(filepath.Join(pack, "2.S01E03.mp4"), make([]byte, len(clip)+17), 0600))
	check(t, os.WriteFile(filepath.Join(pack, "3.sample.mkv"), make([]byte, len(clip)+80), 0600))
	info := metainfo.Info{PieceLength: 64 << 10}
	check(t, info.BuildFromFilePath(pack))
	raw, err := bencode.Marshal(info)
	check(t, err)
	cfg := torrent.NewDefaultClientConfig()
	cfg.DataDir, cfg.Seed = dir, true
	open := func(c *torrent.ClientConfig) *torrent.Client {
		c.SetListenAddr("127.0.0.1:0")
		c.NoDHT, c.DisableTrackers, c.NoDefaultPortForwarding = true, true, true
		c.DisableIPv6, c.DisableUTP, c.IPBlocklist = true, true, nil
		cl, err := torrent.NewClient(c)
		check(t, err)
		t.Cleanup(func() { cl.Close() })
		return cl
	}
	seed := open(cfg)
	source, err := seed.AddTorrent(&metainfo.MetaInfo{InfoBytes: raw})
	check(t, err)
	select {
	case <-source.Complete().On():
	case <-time.After(5 * time.Second):
		t.Fatal("could not seed test clip")
	}
	peer, err := config(t.TempDir())
	check(t, err)
	down, _ := open(peer).AddTorrentInfoHash(source.InfoHash())
	if down.AddClientPeer(seed) == 0 {
		t.Fatal("no local seed")
	}
	return down
}

func TestPlayback(t *testing.T) {
	data := make([]byte, 2<<20)
	rand.Read(data)
	down := localTorrent(t, data)
	ctx, cancel := context.WithTimeout(t.Context(), 15*time.Second)
	defer cancel()
	r, w := io.Pipe()
	defer r.Close()
	done := make(chan string, 1)
	go func() {
		done <- serve(ctx, down, request{Season: 1, Episode: 2}, w)
		w.Close()
	}()
	s := bufio.NewScanner(r)
	for s.Scan() && strings.HasPrefix(s.Text(), "peers ") {
	}
	var port int
	var key string
	if _, err := fmt.Sscanf(s.Text(), "ready %d %s", &port, &key); err != nil || len(key) < 20 {
		t.Fatal("torrent did not start")
	}
	if !s.Scan() || !strings.HasPrefix(s.Text(), "stats ") {
		t.Fatal("missing initial statistics")
	}
	files := down.Files()
	zero := 0
	if selectFile(files, request{File: &zero}) != nil || selectFile(files, request{Season: 2, Episode: 1}) != nil ||
		selectFile(files, request{Include: []string{"absent"}}) != nil || selectFile(files, request{}) != files[2] ||
		selectFile(files, request{Include: []string{"s01", "e02"}}) != files[1] ||
		selectFile(files, request{Name: "1.s01e02.mkv"}) != files[1] {
		t.Fatal("incorrect file selection")
	}
	client := &http.Client{Timeout: 4 * time.Second}
	defer client.CloseIdleConnections()
	for _, test := range []struct {
		method, suffix, host, span string
		status                     int
		want                       []byte
	}{
		{"HEAD", "", "", "", 200, nil},
		{"GET", "", "", "bytes=0-65535", 206, data[:65536]},
		{"GET", "", "", "bytes=-500", 206, data[len(data)-500:]},
		{"GET", "", "", "bytes=55000-90000", 206, data[55000:90001]},
		{"GET", "", "", "bytes=99999999-", 416, nil},
		{"GET", "/other", "", "", 404, nil},
		{"GET", "", "unexpected.test", "", 404, nil},
		{"GET", "", "", "", 200, data},
	} {
		req, err := http.NewRequestWithContext(ctx, test.method, fmt.Sprintf("http://127.0.0.1:%d/%s%s", port, key, test.suffix), nil)
		check(t, err)
		if test.host != "" {
			req.Host = test.host
		}
		if test.span != "" {
			req.Header.Set("Range", test.span)
		}
		resp, err := client.Do(req)
		if err != nil {
			t.Fatal("loopback request failed")
		}
		got, err := io.ReadAll(resp.Body)
		resp.Body.Close()
		check(t, err)
		if resp.StatusCode != test.status || (test.status < 300 && !bytes.Equal(got, test.want)) {
			t.Fatalf("unexpected HTTP response: %d, %d bytes", resp.StatusCode, len(got))
		}
	}
	var peers, downRate, upRate, completed, size int64
	if !s.Scan() {
		t.Fatal("session ended without a playback update")
	}
	_, err := fmt.Sscanf(s.Text(), "stats %d %d %d %d %d", &peers, &downRate, &upRate, &completed, &size)
	check(t, err)
	if completed != int64(len(data)) || size != completed || min(peers, downRate, upRate) < 0 {
		t.Fatal("incorrect selected file statistics")
	}
	cancel()
	go io.Copy(io.Discard, r)
	if code := <-done; code != "" {
		t.Fatal(code)
	}
}

// The separate Blood integration test supplies a generated MKV in a private working directory.
func TestEmbedded(t *testing.T) {
	clip, err := os.ReadFile("fixture.mkv")
	if os.IsNotExist(err) {
		t.Skip("run from scripts/core.sh test")
	}
	check(t, err)
	down := localTorrent(t, clip)
	fmt.Println(down.InfoHash().HexString())
	in := bufio.NewReader(os.Stdin)
	line, err := in.ReadBytes('\n')
	check(t, err)
	var req request
	check(t, json.Unmarshal(line, &req))
	if req.Hash != down.InfoHash() || req.File == nil || *req.File != 1 {
		t.Fatal("wrong torrent request")
	}
	ctx, cancel := context.WithCancel(t.Context())
	defer cancel()
	go func() {
		in.ReadByte()
		cancel()
	}()
	if code := serve(ctx, down, req, os.Stdout); code != "" {
		t.Fatal(code)
	}
}

// Seek far apart before the previous read window fills. Only verified bytes count.
func TestSeekRanges(t *testing.T) {
	data := make([]byte, 24<<20)
	rand.Read(data)
	down := localTorrent(t, data)
	ctx, cancel := context.WithTimeout(t.Context(), 12*time.Second)
	defer cancel()
	select {
	case <-down.GotInfo():
	case <-ctx.Done():
		t.Fatal("metadata timeout")
	}
	stream := torrentStream(down.Files()[1])
	var elapsed []int64
	for _, mib := range []int{0, 20, 6, 16, 2, 23, 0} {
		offset := mib << 20
		end := offset + 64*1024
		req := httptest.NewRequestWithContext(ctx, "GET", "/", nil)
		req.Header.Set("Range", fmt.Sprintf("bytes=%d-%d", offset, end-1))
		res := httptest.NewRecorder()
		start := time.Now()
		stream(res, req)
		elapsed = append(elapsed, time.Since(start).Microseconds())
		if res.Code != 206 || !bytes.Equal(res.Body.Bytes(), data[offset:end]) {
			t.Fatal("bad seek range", mib)
		}
	}
	stats := down.Stats()
	t.Logf("seek_us=%v payload_bytes=%d", elapsed, stats.BytesReadData.Int64())
}

func TestPlaybackWindowResetsOnSeek(t *testing.T) {
	for _, test := range []struct{ read, want int64 }{{0, 256 << 10}, {128 << 10, 4 << 20}, {1 << 20, 16 << 20}, {8 << 20, 48 << 20}} {
		r := torrent.ReadaheadContext{ContiguousReadStartPos: 2 << 30, CurrentPos: 2<<30 + test.read}
		if playbackWindow(r) != test.want {
			t.Fatal("wrong read window", test.read)
		}
	}
}

func TestProbeDoesNotPrefetchPastEnd(t *testing.T) {
	r := torrent.ReadaheadContext{ContiguousReadStartPos: 65536, CurrentPos: 65536}
	probe := rangeWindow("bytes=65536-131071")
	if probe(r) != 65536 {
		t.Fatal("range pulled unrelated pieces")
	}
	r.CurrentPos += 32768
	if probe(r) != 32768 {
		t.Fatal("window moved past probe")
	}
	for _, span := range []string{"", "bytes=65536-", "bytes=-500", "bytes=0-9223372036854775807", "bytes=invalid"} {
		if rangeWindow(span)(r) != playbackWindow(r) {
			t.Fatal("unexpected playback limit")
		}
	}
}
