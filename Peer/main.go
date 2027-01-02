// One selected stream, one private HTTP resource. Closing stdin ends the session.
package main

import (
	"bufio"
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"path"
	"regexp"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/anacrolix/missinggo/v2/filecache"
	"github.com/anacrolix/torrent"
	"github.com/anacrolix/torrent/iplist"
	"github.com/anacrolix/torrent/metainfo"
	"github.com/anacrolix/torrent/storage"
)

type request struct {
	URL      string
	Headers  map[string]string
	Service  string
	Token    string
	Hash     metainfo.Hash
	File     *int
	Trackers []string
	Include  []string
	Name     string
	Season   int
	Episode  int
}

// Block local peers, including those learned from trackers, DHT and PEX.
type blocked struct{}

func (blocked) NumRanges() int { return 1 }
func (blocked) Lookup(ip net.IP) (iplist.Range, bool) {
	v4 := ip.To4()
	deny := !ip.IsGlobalUnicast() || ip.IsPrivate() ||
		(v4 != nil && (v4[0] == 0 || v4[0] >= 240 || (v4[0] == 100 && v4[1]&192 == 64)))
	return iplist.Range{First: ip, Last: ip}, deny
}

func publicSocket(_, addr string, _ syscall.RawConn) error {
	host, _, err := net.SplitHostPort(addr)
	if _, deny := (blocked{}).Lookup(net.ParseIP(host)); err != nil || deny {
		return errors.New("non-public address")
	}
	return nil
}

func addTracker(ctx context.Context, t *torrent.Torrent, raw string) {
	u, err := url.Parse(strings.TrimPrefix(raw, "tracker:"))
	if err != nil || u.Hostname() == "" || u.User != nil || u.Fragment != "" {
		return
	}
	switch u.Scheme {
	case "udp":
		// UDP announces bypass TrackerDialContext. Pin a checked DNS answer.
		port, err := strconv.ParseUint(u.Port(), 10, 16)
		if err != nil || port == 0 {
			return
		}
		ips, _ := net.DefaultResolver.LookupIP(ctx, "ip", u.Hostname())
		for _, ip := range ips {
			if _, deny := (blocked{}).Lookup(ip); !deny && ctx.Err() == nil {
				u.Host = net.JoinHostPort(ip.String(), u.Port())
				t.AddTrackers([][]string{{u.String()}})
				return
			}
		}
	case "http", "https":
		t.AddTrackers([][]string{{u.String()}})
	}
}

const capacity = 1 << 30

func config(dir string) (*torrent.ClientConfig, error) {
	// Storage uses verified piece hashes, never torrent-supplied filenames.
	cache, err := filecache.NewCache(dir)
	if err != nil {
		return nil, err
	}
	cache.SetCapacity(capacity)
	limit := func() (int64, bool) { return capacity, true }
	c := torrent.NewDefaultClientConfig()
	c.DefaultStorage = storage.NewResourcePiecesOpts(cache.AsResourceProvider(), storage.ResourcePiecesOpts{Capacity: &limit})
	c.DataDir = dir
	c.ListenPort = 0
	c.NoDefaultPortForwarding = true
	c.AcceptPeerConnections = false
	c.NoUpload = true
	c.DisableWebtorrent = true
	c.DisableWebseeds = true
	c.IPBlocklist = blocked{}
	c.TrackerDialContext = (&net.Dialer{Control: publicSocket, Timeout: 8 * time.Second}).DialContext
	return c, nil
}

var video = regexp.MustCompile(`(?i)\.(mkv|m4v|mp4|mov|avi|webm|mpg|mpeg|ts|m2ts|wmv|flv|ogv|vob|3gp)$`)
var sample = regexp.MustCompile(`(?i)(^|[ ./_-])(sample|trailer|extras?)([ ./_-]|$)`)

func selectFile(files []*torrent.File, req request) *torrent.File {
	index := videoIndex(len(files), req, func(i int) (string, int64) {
		return files[i].DisplayPath(), files[i].Length()
	})
	if index < 0 {
		return nil
	}
	return files[index]
}

func videoIndex(n int, req request, file func(int) (string, int64)) int {
	var episode *regexp.Regexp
	if req.Season > 0 && req.Episode > 0 {
		episode = regexp.MustCompile(fmt.Sprintf(`(?i)(?:^|[^a-z0-9])(?:s0*%d[ ._-]*e|0*%dx)0*%d(?:[^0-9]|$)`, req.Season, req.Season, req.Episode))
	}
	best, named, matched, count := -1, -1, -1, 0
	var largest int64
	for i := range n {
		name, size := file(i)
		name = strings.ReplaceAll(name, `\`, "/")
		if size < 0 || !video.MatchString(name) {
			continue
		}
		ok := true
		for _, part := range req.Include {
			if !strings.Contains(strings.ToLower(name), strings.ToLower(part)) {
				ok = false
				break
			}
		}
		if !ok {
			continue
		}
		// Native torrent indexes are authoritative; providers can reorder or omit files.
		if req.File != nil && (req.Service == "" || (req.Name == "" && episode == nil)) {
			if *req.File == i {
				return i
			}
			continue
		}
		if strings.EqualFold(path.Base(name), path.Base(strings.ReplaceAll(req.Name, `\`, "/"))) {
			if named == -1 {
				named = i
			} else {
				named = -2
			}
		}
		if sample.MatchString(name) {
			continue
		}
		count++
		if episode != nil && episode.MatchString(path.Base(name)) {
			if matched == -1 {
				matched = i
			} else {
				matched = -2
			}
		}
		if best < 0 || size > largest {
			best, largest = i, size
		}
	}
	if named != -1 {
		return named
	}
	if episode != nil && (count > 1 || req.Service != "") {
		return matched
	}
	if req.Name != "" && req.Service != "" {
		return -1
	}
	return best
}

func localStream(ctx context.Context, out io.Writer, media http.HandlerFunc, failed <-chan struct{}, report func()) string {
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return "listen"
	}
	key := rand.Text()
	host := ln.Addr().String()
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if (r.Method != "GET" && r.Method != "HEAD") || r.Host != host || r.RequestURI != "/"+key ||
			r.Header.Get("Origin") != "" || len(r.Header.Values("Range")) > 1 || strings.Contains(r.Header.Get("Range"), ",") {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("Content-Type", "application/octet-stream")
		media(w, r)
	})
	srv := http.Server{Handler: handler, ReadHeaderTimeout: 5 * time.Second,
		IdleTimeout: 30 * time.Second, MaxHeaderBytes: 8192, ErrorLog: log.New(io.Discard, "", 0)}
	defer srv.Close()
	done := make(chan error, 1)
	go func() { done <- srv.Serve(ln) }()
	fmt.Fprintln(out, "ready", ln.Addr().(*net.TCPAddr).Port, key)
	var ticks <-chan time.Time
	if report != nil {
		ticker := time.NewTicker(time.Second)
		defer ticker.Stop()
		ticks = ticker.C
		report()
	}
	for {
		select {
		case <-ctx.Done():
			return ""
		case <-failed:
			return "storage"
		case <-done:
			return "listen"
		case <-ticks:
			report()
		}
	}
}

// A probe or new seek needs the current verified piece first. Grow only
// with contiguous reads, so cancelled ranges don't compete with playback.
func playbackWindow(r torrent.ReadaheadContext) int64 {
	read := r.CurrentPos - r.ContiguousReadStartPos
	switch {
	case read < 128<<10:
		return 256 << 10
	case read < 1<<20:
		return 4 << 20
	case read < 8<<20:
		return 16 << 20
	default:
		return 48 << 20
	}
}

// End bounded probes at the requested byte. ServeContent remains responsible
// for parsing, validating and returning the range, including suffix requests.
func rangeWindow(span string) torrent.ReadaheadFunc {
	bounds, ok := strings.CutPrefix(span, "bytes=")
	if !ok {
		return playbackWindow
	}
	start, last, ok := strings.Cut(bounds, "-")
	if !ok || start == "" || last == "" {
		return playbackWindow
	}
	end, err := strconv.ParseUint(last, 10, 62)
	if err != nil {
		return playbackWindow
	}
	return func(r torrent.ReadaheadContext) int64 {
		return min(playbackWindow(r), max(1, int64(end)+1-r.CurrentPos))
	}
}

func torrentStream(f *torrent.File) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		rd := f.NewReader()
		defer rd.Close()
		rd.SetContext(r.Context())
		rd.SetReadaheadFunc(rangeWindow(r.Header.Get("Range")))
		http.ServeContent(w, r, "", time.Time{}, rd)
	}
}

// Use payload counters and the selected file, not unrelated episodes in a pack.
func progressReporter(t *torrent.Torrent, file *torrent.File, out io.Writer) func() {
	last := time.Now()
	s := t.Stats()
	down, up := s.BytesReadData.Int64(), s.BytesWrittenData.Int64()
	return func() {
		now, stats := time.Now(), t.Stats()
		read, written := stats.BytesReadData.Int64(), stats.BytesWrittenData.Int64()
		seconds := max(now.Sub(last).Seconds(), 0.001)
		rate := func(delta int64) int64 { return int64(float64(max(0, delta)) / seconds) }
		fmt.Fprintln(out, "stats", stats.ActivePeers, rate(read-down), rate(written-up),
			file.BytesCompleted(), file.Length())
		last, down, up = now, read, written
	}
}

func serve(ctx context.Context, t *torrent.Torrent, req request, out io.Writer) string {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	failed := make(chan struct{}, 1)
	t.SetOnWriteChunkError(func(error) {
		select {
		case failed <- struct{}{}:
		default:
		}
	})
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	deadline := time.NewTimer(45 * time.Second)
	defer deadline.Stop()
	info := t.GotInfo()
	var file *torrent.File
	ready := make(chan error, 1)
	for {
		select {
		case <-ctx.Done():
			return ""
		case <-failed:
			return "storage"
		case <-deadline.C:
			if file == nil {
				return "metadata"
			}
			return "stalled"
		case <-tick.C:
			fmt.Fprintln(out, "peers", t.Stats().ActivePeers)
		case <-info:
			info = nil
			file = selectFile(t.Files(), req)
			if file == nil {
				return "selection"
			}
			deadline.Reset(45 * time.Second)
			go func() {
				rd := file.NewReader()
				defer rd.Close()
				rd.SetContext(ctx)
				rd.SetReadahead(1 << 20)
				_, err := io.CopyN(io.Discard, rd, min(file.Length(), 1))
				ready <- err
			}()
		case err := <-ready:
			if err != nil {
				return "stalled"
			}
			return localStream(ctx, out, torrentStream(file), failed, progressReporter(t, file, out))
		}
	}
}

func run() string {
	in := bufio.NewReaderSize(os.Stdin, 32768)
	line, err := in.ReadSlice('\n')
	var req request
	if err != nil || json.Unmarshal(line, &req) != nil ||
		len(req.Trackers) > 32 || len(req.Include) > 16 {
		return "invalid"
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go func() {
		in.ReadByte()
		cancel()
	}()
	if req.URL != "" || req.Service != "" || req.Token != "" || len(req.Headers) != 0 {
		return providerStream(ctx, req, os.Stdout, mediaClient())
	}
	if req.Hash.IsZero() {
		return "invalid"
	}
	dir, err := os.MkdirTemp("", "bloodio-pieces-")
	if err != nil {
		return "storage"
	}
	defer os.RemoveAll(dir)
	cfg, err := config(dir)
	if err != nil {
		return "storage"
	}
	client, err := torrent.NewClient(cfg)
	if err != nil {
		return "listen"
	}
	defer client.Close()
	t, _ := client.AddTorrentInfoHash(req.Hash)
	for _, tr := range req.Trackers {
		go addTracker(ctx, t, tr)
	}
	return serve(ctx, t, req, os.Stdout)
}

func main() {
	if code := run(); code != "" {
		fmt.Println("error", code)
		os.Exit(1)
	}
}
