# Roadmap

## 0.1.0-alpha.1 · First native build

- [x] Independent public repository, MIT license and contribution policy.
- [x] Blood core and native macOS interface.
- [x] Original identity, app icon and installer artwork.
- [x] Separate Apple Silicon and Intel builds, tests and packaging.
- [x] Reproducible measurements, checksums and a validated prerelease.

## 0.1.0 · Catalogs and native playback

[Milestone 2](https://github.com/idsib/bloodio/milestone/2) tracks
[the Cinemeta regression](https://github.com/idsib/bloodio/issues/13) and
[player work](https://github.com/idsib/bloodio/issues/15).

- [x] Use Blood for manifest validation, catalog filters, page decoding and next offsets.
- [x] Follow verified public catalog and poster redirects while protecting configured links.
- [x] Test live movies, series, search, scrolling, retry and empty results in AppKit.
- [x] Require live provider checks before packaging both native installers.
- [x] Show credits, ratings, seasons, episodes, trailers and compatible sources.
- [x] Verify HLS playback, seek, full screen, audio tracks and external and embedded subtitles.
- [x] Detect optional mpv installations and remember the default player.
- [x] Export the app, README and Finder artwork in `#DC1F3A`.
- [x] Record live catalog and generated 1080p playback samples during installer builds.

## 0.2.0 · Library and automatic subtitles

- [x] Use BloodHeroUI for the native interface, including light and dark appearances.
- [x] Add Home, Discover, Library, Addons, Settings and keyboard navigation.
- [x] Remember progress, watch counts, selected episodes and local profiles.
- [x] Add optional Trakt watchlist import and on-demand update checks.
- [x] Discover compatible subtitle providers, match languages and forced tracks,
      remember manual choices and keep subtitle loading separate from playback.
- [x] Build standalone application archives alongside the installers.

## 0.3.0 · Blood desktop

- [x] Move the application and interface to Blood, using BloodHeroUI and BloodUI.
- [x] Package both Mac architectures, Linux x86_64 and arm64, and Windows x64.
- [x] Control mpv over native IPC and preserve progress and manual track choices.
- [x] Add six fox avatars, Spanish settings, streaming server controls and verified downloads.

## 0.4.0 · Embedded playback

- [x] Embed libmpv 0.42.0 in Blood without Swift, an external player window or mpv IPC.
- [x] Add custom playback controls, scrubbing, fullscreen, track and subtitle drawers.
- [x] Add source filters, source switching, next-episode preloading/autoplay, chapter skips and recovery.
- [x] Support compatible Stremio addons, including authorized Torrentio rows via a configured streaming server.
- [x] Add a responsive native title bar, platform window controls and Inter/SF Pro typography.
- [x] Add native per-target playback benchmarks and update docs, screenshots and licenses.

## Streaming and reliability

- [x] Addon installation and removal, catalogs, search, metadata and episodes.
- [x] Stream selection, native playback, subtitles and error recovery.
- [x] Compare [Intel launches](Benchmarks/README.md) with Stremio and report WebKit helpers separately.
- [x] Measure embedded playback on Intel, Apple Silicon, Windows and Linux runners.
- [x] Expand compatibility using tested addons; track unsupported sources explicitly.

## Handoff

- Base short-lived work on `main` and tag validated releases there.
  [Milestone 1](https://github.com/idsib/bloodio/milestone/1) covers the first prerelease.
- Compiler bootstrap, artwork, addon engine and native app landed through
  PRs #6–#10. The Intel compiler needs its own sealed `std-store`; see the
  [compiler guide](docs/adr/001-blood.md) before rebuilding.
- `Benchmarks/` preserves older Mac measurements, raw JSON, limitations
  and links to the original harnesses. Measure the new desktop and mpv
  together before making performance claims.
- Mac apps are ad-hoc signed. Disk images and Windows builds are unsigned.
  See [the release guide](docs/releasing.md) for signing requirements.
