# Architecture

Bloodio uses a native Blood library loaded by a macOS application. The two
targets share a source tree. See [ADR 001](docs/adr/001-blood.md) for the
compiler and [ADR 002](docs/adr/002-addons.md) for the protocol boundary.

## Request path

1. The native client validates a manifest URL and fetches at most 512 KiB.
2. `Core/manifest.blood` validates the manifest and derives the catalog
   menu, filters, search and pagination capabilities. `Core/addons.blood`
   uses the same rules for required and supported extras. It checks types,
   resource descriptors and ID prefixes and emits a relative path.
   Unsupported combinations produce no request.
3. `Sources/Engine.swift` owns the input and result buffers across the C
   ABI. The generated header and dynamic library come from the same build.
   The caller checks the thread-local trap code before using a result.
4. `Sources/Addon.swift` preserves the configured prefix and query string.
   `Sources/Client.swift` uses a cookie-free, ephemeral URLSession with
   system TLS. Responses are bounded while downloading. Redirects normally
   stay on the original HTTPS host and port. `Core/redirects.blood` matches
   the complete source and destination for two public HTTPS exceptions:
   Cinemeta's catalog server and MetaHub's small poster server. Neither
   exception permits a configured prefix, search text, query or fragment.
5. `Core/catalogs.blood` reads `metas` or `metasDetailed`, filters incomplete
   cards and honors `hasMore`. The next `skip` counts all provider rows,
   including duplicates and rejected entries. An empty array ends paging;
   a missing array or entirely invalid page reports a provider error.
   The interface merges cards by type and ID, keeping provider order.
6. Blood retains inline video lists as JSON strings in preview cards.
   Opening a title requests its full metadata and checks the returned ID
   and type. `Core/videos.blood` expands only the selected title's list,
   deduplicates IDs and sorts seasons and episodes. The preview remains
   available if metadata fails. `Core/playback.blood` normalizes provider
   and inline streams, strips proxy-only addresses and recognizes external
   video IDs. macOS validates the final URL.
7. `Core/subtitles.blood` filters individual descriptors and preserves row
   indices. `Core/captions.blood` parses bounded UTF-8 WebVTT, SubRip and
   standard ASS/SSA dialogue into timed plain text.

No addon code executes in the app. Each provider sees the queries and IDs
sent to it. Manifest matching prevents a non-search catalog from receiving
search text. Network peers are still a trust decision for the user.

## Native interface and playback

`Sources/App/main.swift` starts AppKit. `Core/design.blood` builds native
BloodHeroUI declarations against the pinned `hero`, `hero.core`, `hero.theme`
and `ui` packages in `Core/package.lock`. `Hero` resolves one set of paints
per appearance and caches native images for requested Lucide icons.
AppKit owns window layout, controls, focus, accessibility and AVKit.

`Browser` owns navigation and cancels pending operations on page changes.
The collection view inserts new cards on pagination and keeps its scroll
position except when re-sorting the full list by date. Reusable items fetch
thumbnails as they become visible. ImageIO decodes thumbnails up to 480
pixels, with a 24 MiB cache cost limit. Poster input is capped at 5 MiB and
36 megapixels. Custom installation links go in Keychain.

`Profiles` persists one versioned local store. A failed decode leaves the
original data intact. `Core/library.blood` uses a BloodHeroUI collection to
search and sort by original row identity, compute recommendations and
recognize completed plays. Library records omit provider artwork and
stream addresses. Restoring a known MetaHub poster requires Cinemeta to
be installed. Trakt device authorization and watchlist import are optional.
All authorization requests use fixed HTTPS destinations without redirects.
Each profile's tokens live in Keychain.

`PlayerWindow` owns one `AVPlayer` and `AVPlayerView`. AVFoundation chooses
the decoder, uses VideoToolbox where available and handles media networking.
Bloodio requests six seconds of forward buffering for network media by default.
AVFoundation can adjust this hint. The host supplies the current seekable
range to Blood and applies its clamped target. Audio and embedded subtitle
menus follow AVFoundation's media selection groups. Cross-references between local
and remote media are blocked. The URLSession redirect policy above applies
to addon requests, posters and sidecars; AVFoundation handles its own media
redirects and HLS segments. Host syntax validation cannot prevent a domain
from resolving to a private address. Install trusted providers only.

mpv is opt-in. The native host checks Launch Services and known installation
paths on demand. Blood writes a single validated file or HTTPS address into
a bounded M3U playlist. A `Process` reads it through stdin, with fixed
arguments, TLS verification enabled, and user scripts, configuration,
automatic file discovery and resume disabled. No shell is involved. mpv
handles all subsequent media requests independently.

### Subtitle discovery and playback

The behavioral reference is [Nuvio Desktop, Dev at `1dc9690`](https://github.com/NuvioMedia/NuvioDesktop/tree/1dc9690ced55cad4b093d3ab43d0b8b2d62c50e8)
(GPLv3). Bloodio implements the behavior independently in Blood and Swift
using ISO language codes and native AVFoundation media selection. No
Nuvio source or binary is included.

- Blood matches subtitle resources, type and ID prefixes before any
  optional media probe. Without a supplied hash, an HTTPS HEAD and two
  bounded 206 responses allow the Blood core to compute OpenSubtitles
  MovieHash. Failed probes retain the original hints. Public HTTPS and
  redirect rules apply to every request.
- `Library` fetches providers concurrently with a ten-second limit per
  provider. Results arrive progressively in installation order. Remote
  stream sidecars precede provider results. Only the local file picker
  can open a local subtitle file.
- `SubtitlePlan` uses the selected audio, primary and secondary targets,
  regional tags and forced flags. The player waits for AVFoundation's
  initial track scan. Manual choices and restored tracks take precedence
  over asynchronous results. Failed automatic downloads can fall back to
  other matches. The menu groups tracks by language and retains the
  current selection when filtered.
- `TrackMemory` keys selections by profile and parent title. Provider URLs
  are stored in Keychain only after manual selection. Reusing an address
  requires the same video, season, episode and active provider. Hashes of
  URLs and provider IDs allow matching without saving them in preferences.
- Native boundary callbacks and time-jump notifications update captions.
  A separate 15-second player observer saves catalog progress where enabled.
  Closing the window cancels tasks, removes observers and detaches the player.
