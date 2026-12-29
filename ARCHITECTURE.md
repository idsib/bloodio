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
indicators. `design.blood` uses SF Pro through CoreText on macOS and bundled
Inter 4.1 Regular/Medium/SemiBold/Bold on Windows and Linux. `Artwork/`
uses BloodUI to rasterize the cherry and navigation glyphs. It packs those
pixels and the twelve avatars into `bloodio.rgba`. The desktop checks
the exact size before uploading textures. Build tools stay out of the app.

`jobs.blood` runs four workers. Each receives owned requests and returns
typed results. Interactive requests take priority over artwork. Generations
prevent stale responses from changing the current title, episode, subtitle
choice, server or Trakt authorization. Image decoding limits input geometry,
then resizes before upload. `artwork.blood` evicts unused GPU textures
and limits cached remote image data to 32 MiB.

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
   type and ID. `videos.blood` expands a title's video list when opened.
   `playback.blood` separates direct media from external destinations.
   The latter require confirmation. Addon code never executes.
4. `mpv.blood` links libmpv directly and drives the libmpv client API
   through Blood FFI. It configures the player with a fixed option set,
   receives asynchronous events and properties and renders software RGBA
   frames through the `libmpv` render API into reused aligned storage.
   `desktop.blood` uploads the frame as an external GPU texture where
   supported and uses image replacement on Linux. Source-sized frames are
   capped at 1920 × 1080 and upscaled by the GPU. The macOS package links a
   pinned LGPL libmpv 0.42.0 build without Swift; Windows bundles the
   upstream LGPL DLL; Linux uses the system libmpv2.
5. `player.blood` and `cinema.blood` own the player state, timeline
   scrubbing, controls, track/subtitle drawer, progress saves every 15
   seconds and at stop, completion counting and temporary file cleanup.
   `sources.blood`, `episodes.blood` and `playback.blood` parse and filter
   stream rows, preload and advance episodes, skip recognized chapters and
   perform bounded recovery. Peer rows require explicit consent and a
   configured streaming server. Only direct HTTPS media, verified server
   paths and local files reach libmpv; libmpv handles TLS, redirects and
   subsequent media requests for the chosen source.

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

## Storage and integrations

`preferences.blood` validates the versioned profile store, reads at most
16 MiB and uses atomic replacement. An unreadable current file activates
read-only mode. On macOS, `platform.blood` can import compatible
`profiles.v1` data if the new file is absent. `vault.blood` stores
custom manifests and Trakt sessions behind random identifiers in Keychain,
Credential Manager or Secret Service.

`trakt.blood` handles device authorization, refresh and opt-in watchlist
imports. `streaming.blood` validates server options before posting changes.
`updates.blood` checks stable release metadata on request. Only the exact
platform asset with matching size and SHA-256 can be staged in `Updates`.
Installation remains an explicit user action.
