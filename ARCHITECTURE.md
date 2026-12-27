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
7. `Core/captions.blood` parses bounded UTF-8 WebVTT and SubRip files into
   timed plain text. The application owns the resulting cue list.

No addon code executes in the app. Each provider sees the queries and IDs
sent to it. Manifest matching prevents a non-search catalog from receiving
search text. Network peers are still a trust decision for the user.

## Native interface and playback

`Sources/App/main.swift` starts AppKit. `Browser` owns the current request
and cancels it when navigation changes. The collection view inserts new
cards on pagination and keeps its scroll position. Reusable items fetch
thumbnails as they become visible. ImageIO decodes thumbnails up to 480
pixels, with a 24 MiB cache cost limit. Poster input is capped at 5 MiB and
36 megapixels. Custom installation links go in Keychain.

`PlayerWindow` owns one `AVPlayer` and `AVPlayerView`. AVFoundation chooses
the decoder, uses VideoToolbox where available and handles media networking.
Bloodio requests six seconds of forward buffering for network media.
AVFoundation can adjust this hint. The host supplies the current seekable
range to Blood and applies its clamped target. Audio and embedded subtitle
menus follow AVFoundation's media selection groups. Cross-references between local
and remote media are blocked. The URLSession redirect policy above applies
to addon requests, posters and sidecars; AVFoundation handles its own media
redirects and HLS segments. Host syntax validation cannot prevent a domain
from resolving to a private address. Install trusted providers only.

Blood parses sidecars. Native boundary callbacks and time-jump notifications
update the caption overlay without a periodic polling timer. Closing the
window cancels subtitle tasks, removes observers and detaches the player.

mpv is opt-in. The native host checks Launch Services and known installation
paths on demand. Blood writes a single validated file or HTTPS address into
a bounded M3U playlist. A `Process` reads it through stdin, with fixed
arguments, TLS verification enabled, and user scripts, configuration,
automatic file discovery and resume disabled. No shell is involved. mpv
handles all subsequent media requests independently.
