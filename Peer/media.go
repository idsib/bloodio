package main

import (
	"context"
	"io"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"sync/atomic"
	"time"
)

func mediaClient() *http.Client {
	return &http.Client{
		Transport: &http.Transport{
			DialContext:            (&net.Dialer{Control: publicSocket, Timeout: 8 * time.Second}).DialContext,
			TLSHandshakeTimeout:    8 * time.Second,
			ResponseHeaderTimeout:  25 * time.Second,
			IdleConnTimeout:        30 * time.Second,
			MaxResponseHeaderBytes: 64 << 10,
			DisableCompression:     true,
		},
		// Check every destination before making the request. Never synthesize a Referer.
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
	}
}

var publicName = regexp.MustCompile(`(?i)^[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z][a-z0-9-]*$`)
var byteRange = regexp.MustCompile(`^bytes=(?:[0-9]+-[0-9]*|-[0-9]+)$`)
var statusVideo = regexp.MustCompile(`(?i)/videos/(downloading|download_failed|failed_(?:access|rar|too_big|opening|unexpected|infringement|unavailable)|limits_exceeded|blocked_access)(?:_v[0-9]+)?\.mp4$`)

func validMediaURL(u *url.URL) bool {
	if u == nil || u.Scheme != "https" || u.User != nil || u.Fragment != "" || u.Opaque != "" ||
		len(u.String()) > 16384 || strings.ContainsAny(u.String(), "\\\"") || u.Port() == "0" {
		return false
	}
	h := strings.ToLower(u.Hostname())
	return publicName.MatchString(h) && !strings.HasSuffix(h, ".local") &&
		!strings.HasSuffix(h, ".internal") && !strings.HasSuffix(h, ".localhost")
}

func mediaHeaders(values map[string]string) (http.Header, bool) {
	h := http.Header{"Accept-Encoding": {"identity"}}
	for k, v := range values {
		if v == "" {
			continue
		}
		if len(v) > 1024 || strings.ContainsAny(v, "\r\n\x00") {
			return nil, false
		}
		switch k {
		case "User-Agent":
		case "Referer", "Origin":
			u, err := url.Parse(v)
			if err != nil || !validMediaURL(u) || u.RawQuery != "" ||
				(k == "Origin" && u.Path != "" && u.Path != "/") {
				return nil, false
			}
		default:
			return nil, false
		}
		h.Set(k, v)
	}
	return h, true
}

func statusCode(status int) string {
	switch status {
	case 401, 403:
		return "failed_access"
	case 404, 410:
		return "failed_unavailable"
	case 429:
		return "limits_exceeded"
	case 451:
		return "blocked_access"
	default:
		return "provider"
	}
}

// Use the actual GET for resolution: providers may reject HEAD or issue a one-use link.
func openMedia(ctx context.Context, client *http.Client, u *url.URL, headers http.Header, method, span string) (*http.Response, string) {
	if span != "" && (len(span) > 64 || !byteRange.MatchString(span)) {
		return nil, "range"
	}
	for hop := 0; hop < 6; hop++ {
		if !validMediaURL(u) {
			return nil, "unsafe"
		}
		if m := statusVideo.FindStringSubmatch(u.Path); m != nil {
			return nil, strings.ToLower(m[1])
		}
		r, err := http.NewRequestWithContext(ctx, method, u.String(), nil)
		if err != nil {
			return nil, "unsafe"
		}
		r.Header = headers.Clone()
		if span != "" {
			r.Header.Set("Range", span)
		}
		resp, err := client.Do(r)
		if err != nil {
			return nil, "provider"
		}
		switch resp.StatusCode {
		case 301, 302, 303, 307, 308:
			resp.Body.Close()
			next, err := resp.Location()
			if err != nil || next.String() == u.String() {
				return nil, "unsafe"
			}
			if !strings.EqualFold(next.Host, u.Host) {
				headers = http.Header{"Accept-Encoding": {"identity"}}
			}
			u = next
		case 200, 206:
			kind := strings.ToLower(resp.Header.Get("Content-Type"))
			if strings.HasPrefix(kind, "text/html") || strings.Contains(kind, "json") || resp.ContentLength == 0 {
				resp.Body.Close()
				return nil, "failed_opening"
			}
			return resp, ""
		default:
			resp.Body.Close()
			return nil, statusCode(resp.StatusCode)
		}
	}
	return nil, "unsafe"
}

func providerStream(ctx context.Context, req request, out io.Writer, client *http.Client) string {
	defer client.CloseIdleConnections()
	if req.Service != "" {
		if req.URL != "" || req.Hash.IsZero() || len(req.Headers) != 0 {
			return "invalid"
		}
		link, code := resolveDebrid(ctx, client, req)
		if code != "" {
			return code
		}
		req.URL = link
	} else if !req.Hash.IsZero() || req.Token != "" {
		return "invalid"
	}
	u, err := url.Parse(req.URL)
	headers, ok := mediaHeaders(req.Headers)
	if err != nil || !ok {
		return "unsafe"
	}
	first, code := openMedia(ctx, client, u, headers, "GET", "bytes=0-")
	if code != "" {
		return code
	}
	defer first.Body.Close()
	// All later seeks use the resolved CDN resource; never repeat an account operation.
	final := first.Request.URL
	headers = first.Request.Header.Clone()
	headers.Del("Range")
	var available atomic.Bool
	available.Store(true)
	return localStream(ctx, out, func(w http.ResponseWriter, r *http.Request) {
		span := r.Header.Get("Range")
		resp := first
		if r.Method != "GET" || (span != "" && span != "bytes=0-") || !available.Swap(false) {
			var failure string
			resp, failure = openMedia(r.Context(), client, final, headers, r.Method, span)
			if failure != "" {
				w.WriteHeader(http.StatusBadGateway)
				return
			}
		}
		defer resp.Body.Close()
		for _, k := range []string{"Content-Type", "Content-Length", "Content-Range", "Accept-Ranges"} {
			if v := resp.Header.Get(k); v != "" {
				w.Header().Set(k, v)
			}
		}
		w.WriteHeader(resp.StatusCode)
		if r.Method == "GET" {
			_, _ = io.Copy(w, resp.Body)
		}
	}, nil, nil)
}
