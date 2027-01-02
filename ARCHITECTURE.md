# Architecture

`Core/` builds one Blood desktop executable. The same application state,
views, player and network code run on all five targets. [ADR 001](docs/adr/001-blood.md)
records the toolchain and [ADR 002](docs/adr/002-addons.md) describes the
addon protocol.

## Desktop

`desktop.blood` owns the native `ui.app.Runner`, windows, timers and
message handling. Blood's UI package uses Metal on macOS, Direct3D 12
on Windows and wgpu-native with Vulkan on Linux. The main window uses the
native unified toolbar with a responsive sidebar and an in-app drag strip;
macOS moves the window through the host panel origin, Windows uses the
host-drawn caption buttons and `HTCAPTION`. Linux keeps native window
decorations. `platform.blood` detects native minimization on macOS and
Windows and supplies file/browser helpers. The app tracks the compact
window on every platform.

BloodHeroUI supplies the theme, buttons, sliders, switches and progress
indicators. `design.blood` maps application text to JetBrains Sans
Regular/Medium/SemiBold/Bold when those faces are bundled, with the installed
family as a fallback. Artwork stays within the content viewport.
A 12-point frost strip and a gradient blend artwork into the navigation
rail and search bar. Padded shelves only need a gradient while scrolling.
The board keeps poster controls for visible shelves, one neighboring row
on each side and any active drag. Spacers preserve distant strip heights.
Subtitle styling keeps its separate font choices.
`Artwork/` uses BloodUI to rasterize the cherry and Lucide glyphs. It
packs those pixels and the twelve avatars into `bloodio.rgba`. The desktop
checks the exact size before uploading textures. Build tools stay out of the app.

`jobs.blood` runs six workers. Each receives owned requests and returns
typed results. Artwork can occupy up to four workers. Generations
prevent stale responses from changing the current title, episode, subtitle
choice, server or Trakt authorization. Image decoding limits input geometry,
then resizes before upload. `artwork.blood` evicts unused GPU textures
and limits cached remote image data to 32 MiB. Visible artwork precedes
nearby posters. Failed links are skipped for 90 seconds, with up to 64
failures in memory. `cinemeta.blood` limits persistent caching to fixed
public manifest, first-page and artwork slots.

## Network and media

1. `network.blood` accepts HTTPS manifest links and translates `stremio://`
   to HTTPS. It sends a curl configuration on stdin. The app bounds time
   and bytes, keeps TLS verification on, and validates each redirect before
   another request. `redirects.blood` defines the public catalog and poster
   exceptions. Loopback HTTP is limited to streaming server settings.
2. `manifest.blood` and `addons.blood` validate a manifest of up to 512 KiB,
   check types, resources, ID prefixes and required extras, and derive
   relative resource paths. `catalogs.blood` counts rejected and duplicate
   rows in `skip` so pagination stays aligned with the provider.
3. `browse.blood` merges results and checks metadata against the requested
   type and ID. Identical pending catalog or title requests share a ticket.
   The in-memory metadata cache holds up to 96 entries and 16 MiB of
   response data. Up to 12 small first catalog pages can be reused for ten
   minutes. Search results are excluded. `videos.blood` expands a title's video list when opened.
   `providers.blood` manages optional services. `enrichment.blood` schedules
   requests by title and uses provider-specific IDs from Cinemeta, AniZip
   or the enabled lookup services. `provider_data.blood` parses bounded
   responses on workers. A separate 128-entry memory cache holds selected
   fields for six hours and failures for one minute. Playback IDs and
   episodes stay with the original addon. RPDB uses opaque texture keys.
   `playback.blood` separates direct media from external destinations.
   The latter require confirmation. Addon code never executes.
4. `mpv.blood` links libmpv directly and drives the libmpv client API
   through Blood FFI. It configures the player with a fixed option set,
   receives asynchronous events and properties and renders RGB0 frames
   through the `libmpv` software render API into reused aligned storage.
   A SIMD pass sets opaque alpha before upload.
   `desktop.blood` uses BloodUI's ring of GPU-idle Metal textures on macOS.
   Other hosts use external textures when available and image replacement
   otherwise. Minimized windows acknowledge frames without converting or
   uploading them. The next visible frame refreshes even when paused.
   libmpv schedules nonblocking renders with zero timing offset. Frames are
   capped at 1920 × 1080 and upscaled by the GPU. The macOS package links a
   pinned LGPL libmpv 0.42.0 build without Swift; Windows bundles the
   upstream LGPL DLL; Linux uses the system libmpv2.
5. `player.blood` and `cinema.blood` own the player state, timeline
   scrubbing, controls, track/subtitle drawer, progress saves every 15
   seconds and at stop, completion counting and temporary file cleanup.
   `sources.blood`, `episodes.blood` and `playback.blood` parse and filter
   stream rows, preload and advance episodes, skip recognized chapters and
   perform bounded recovery. Peer rows require explicit consent to use the
   local helper, a configured server or the selected profile's debrid account.
6. `peer.blood` starts `Peer/` for one stream. This Go helper reads a
   bounded request from stdin and serves a random path on loopback.
   Provider media and debrid requests bypass torrent initialization.
   Provider-only instructions cannot switch to a peer source. Closing the
   pipe stops the helper and releases its temporary cache.

## Subtitle policy

The behavioral reference is [Nuvio Desktop at `1dc9690`](https://github.com/NuvioMedia/NuvioDesktop/tree/1dc9690ced55cad4b093d3ab43d0b8b2d62c50e8)
(GPLv3). Bloodio implements the behavior independently in Blood. No Nuvio
code or binary is included.

- Stream-provided tracks precede addon results. If discovery is enabled
  and a compatible addon needs a missing hash, a HEAD request and two
  verified 64 KiB ranges supply OpenSubtitles MovieHash. Failed probes
  preserve available hints. Provider requests run concurrently.
- The list retains provider order and original row indices even when
  results arrive out of order. `languages.blood` and `tracks.blood`
  resolve device and original languages, regional variants, forced tracks
  and fallback choices. A manual selection takes precedence. Automatic
  downloads stop after three failures.
- `captions.blood` converts timed SubRip, WebVTT and standard ASS/SSA
  dialogue to plain SRT before libmpv receives a temporary file. The app
  remembers a manual remote choice once libmpv acknowledges it. Stored
  fingerprints match the video and current provider results without
  retaining a playable address. Local paths are transient.
- `caption_style.blood` supplies one preview and editor to Settings and the
  player drawer. Startup options and live changes use the same libmpv
  properties. Legacy `sub-pos` values migrate into the saved style.

## Storage and integrations

`preferences.blood` validates the versioned profile store, reads at most
16 MiB and uses atomic replacement. An unreadable current file activates
read-only mode. On macOS, `platform.blood` can import compatible
`profiles.v1` data if the new file is absent. `vault.blood` stores
custom manifests, debrid keys and Trakt sessions behind random identifiers in Keychain,
Credential Manager or Secret Service.

`trakt.blood` handles device authorization, refresh and opt-in watchlist
imports. `streaming.blood` validates server options before posting changes.
`updates.blood` checks stable release metadata on request. Only the exact
platform asset with matching size and SHA-256 can be staged in `Updates`.
Installation remains an explicit user action.
