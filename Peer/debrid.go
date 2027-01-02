package main

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"mime/multipart"
	"net/http"
	"net/url"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	realDebrid = "https://api.real-debrid.com/rest/1.0/"
	torBox     = "https://api.torbox.app/v1/api/torrents/"
	premiumize = "https://www.premiumize.me/api/"
)

var keyPattern = regexp.MustCompile(`^[A-Za-z0-9._-]+$`)
var torrentID = regexp.MustCompile(`^[A-Za-z0-9_-]{1,128}$`)

type cloudFile struct {
	ID       *int
	Name     string
	Path     string
	Short    string `json:"short_name"`
	Absolute string `json:"absolute_path"`
	Size     int64
	Bytes    int64
	Link     string
	Selected int
}

func cloudIndex(files []cloudFile, req request) int {
	return videoIndex(len(files), req, func(i int) (string, int64) {
		f := files[i]
		for _, name := range []string{f.Path, f.Name, f.Short, f.Absolute} {
			if video.MatchString(name) {
				return name, max(f.Size, f.Bytes)
			}
		}
		return "", -1
	})
}

// Account calls never follow redirects. No authorization header reaches a media CDN.
func resolveDebrid(parent context.Context, client *http.Client, req request) (string, string) {
	if len(req.Token) < 8 || len(req.Token) > 1024 || !keyPattern.MatchString(req.Token) || req.Hash.IsZero() {
		return "", "failed_access"
	}
	ctx, cancel := context.WithTimeout(parent, 45*time.Second)
	defer cancel()
	call := func(endpoint string, fields url.Values, result any) string {
		method, contentType := "GET", ""
		var body io.Reader
		if fields != nil {
			method = "POST"
			if endpoint == torBox+"createtorrent" {
				var buf bytes.Buffer
				w := multipart.NewWriter(&buf)
				for k := range fields {
					if w.WriteField(k, fields.Get(k)) != nil {
						return "provider"
					}
				}
				if w.Close() != nil {
					return "provider"
				}
				contentType, body = w.FormDataContentType(), &buf
			} else {
				contentType, body = "application/x-www-form-urlencoded", strings.NewReader(fields.Encode())
			}
		}
		r, err := http.NewRequestWithContext(ctx, method, endpoint, body)
		if err != nil {
			return "invalid"
		}
		r.Header.Set("Authorization", "Bearer "+req.Token)
		if contentType != "" {
			r.Header.Set("Content-Type", contentType)
		}
		resp, err := client.Do(r)
		if err != nil {
			return "provider"
		}
		defer resp.Body.Close()
		if resp.StatusCode < 200 || resp.StatusCode >= 300 {
			return statusCode(resp.StatusCode)
		}
		if result == nil {
			return ""
		}
		data, err := io.ReadAll(io.LimitReader(resp.Body, (2<<20)+1))
		if err != nil || len(data) > 2<<20 || json.Unmarshal(data, result) != nil {
			return "provider"
		}
		return ""
	}
	hash := req.Hash.HexString()
	magnet := "magnet:?xt=urn:btih:" + hash
	switch req.Service {
	case "premiumize":
		var data struct {
			Status  string
			Content []cloudFile
		}
		if code := call(premiumize+"transfer/directdl", url.Values{"src": {magnet}}, &data); code != "" {
			return "", code
		}
		if data.Status != "success" {
			return "", "failed_unavailable"
		}
		index := cloudIndex(data.Content, req)
		if index < 0 || data.Content[index].Link == "" {
			return "", "selection"
		}
		return data.Content[index].Link, ""
	case "torbox":
		var created struct {
			Success bool
			Data    struct {
				TorrentID int `json:"torrent_id"`
				ID        int
			}
		}
		form := url.Values{"magnet": {magnet}, "add_only_if_cached": {"true"}, "allow_zip": {"false"}}
		if code := call(torBox+"createtorrent", form, &created); code != "" {
			return "", code
		}
		id := created.Data.TorrentID
		if id == 0 {
			id = created.Data.ID
		}
		if !created.Success || id <= 0 {
			return "", "failed_unavailable"
		}
		var list struct {
			Success bool
			Data    struct {
				Hash  string
				Files []cloudFile
			}
		}
		if code := call(torBox+"mylist?id="+strconv.Itoa(id)+"&bypass_cache=true", nil, &list); code != "" {
			return "", code
		}
		if !list.Success || !strings.EqualFold(list.Data.Hash, hash) {
			return "", "failed_unavailable"
		}
		index := cloudIndex(list.Data.Files, req)
		if index < 0 || list.Data.Files[index].ID == nil {
			return "", "selection"
		}
		query := url.Values{"token": {req.Token}, "torrent_id": {strconv.Itoa(id)},
			"file_id": {strconv.Itoa(*list.Data.Files[index].ID)}, "zip_link": {"false"}, "redirect": {"false"}}
		var link struct {
			Success bool
			Data    string
		}
		if code := call(torBox+"requestdl?"+query.Encode(), nil, &link); code != "" {
			return "", code
		}
		if !link.Success || link.Data == "" {
			return "", "failed_unavailable"
		}
		return link.Data, ""
	case "realdebrid":
		var added struct{ ID string }
		if code := call(realDebrid+"torrents/addMagnet", url.Values{"magnet": {magnet}}, &added); code != "" {
			return "", code
		}
		if !torrentID.MatchString(added.ID) {
			return "", "failed_unavailable"
		}
		type info struct {
			Hash   string
			Files  []cloudFile
			Links  []string
			Status string
		}
		endpoint := realDebrid + "torrents/info/" + added.ID
		var before info
		if code := call(endpoint, nil, &before); code != "" {
			return "", code
		}
		if !strings.EqualFold(before.Hash, hash) || len(before.Files) == 0 {
			return "", "failed_unavailable"
		}
		index := cloudIndex(before.Files, req)
		if index < 0 || before.Files[index].ID == nil {
			return "", "selection"
		}
		file := *before.Files[index].ID
		after := before
		if before.Status == "waiting_files_selection" {
			if code := call(realDebrid+"torrents/selectFiles/"+added.ID, url.Values{"files": {strconv.Itoa(file)}}, nil); code != "" {
				return "", code
			}
			after = info{}
			if code := call(endpoint, nil, &after); code != "" {
				return "", code
			}
		}
		if !strings.EqualFold(after.Hash, hash) || after.Status != "downloaded" {
			return "", "downloading"
		}
		selected := 0
		for _, f := range after.Files {
			if f.Selected != 1 {
				continue
			}
			if f.ID != nil && *f.ID == file && selected < len(after.Links) {
				var data struct{ Download string }
				if code := call(realDebrid+"unrestrict/link", url.Values{"link": {after.Links[selected]}}, &data); code != "" {
					return "", code
				}
				return data.Download, ""
			}
			selected++
		}
		return "", "selection"
	default:
		return "", "invalid"
	}
}
