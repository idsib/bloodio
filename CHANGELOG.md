# Changelog

## 0.1.0 — 2026-12-27

### Added

- Season and episode menus, release dates, overviews, ratings, credits,
  trailer links, inline streams and per-episode source selection.
- Alternate audio and embedded caption menus, keyboard pause and seek,
  full screen and sidecar synchronization across HLS seeks.
- Optional mpv detection and a saved default player for files and direct
  streams. A single-entry playlist goes through stdin.
- Tests with generated HLS fragments and two silent AAC tracks, plus a
  [browsing and playback benchmark](Benchmarks/README.md).

### Fixed

- Restored Cinemeta movie and series catalogs and redirected posters
  ([#13](https://github.com/idsib/bloodio/issues/13)). Only matching public
  catalog and poster requests can cross to the verified HTTPS hosts.
- Kept the scroll position and loaded titles when requesting another page.
  Pagination counts provider rows, respects the final page and allows a
  failed request to be retried at the same offset.
- Kept searches separate from unsubmitted edits and distinguished provider
  failures from genuinely empty results.

### Changed

- Moved manifest validation, catalog capabilities, page decoding and
  redirect rules into the Blood core, alongside metadata, stream and
  episode handling. AppKit inserts new cards in place.
- Updated the cherry, wordmark, icons, app controls and DMG artwork to
  `#DC1F3A`. Preserved the geometry and transparent README logo.
- Added live Cinemeta browsing, filters, search, metadata, poster rendering
  and recovery tests to both native installer jobs.
- Updated the app to build 2. Apps and libraries are ad-hoc signed. The DMGs
  are unsigned and have no Apple notarization.

## 0.1.0-alpha.1 — 2026-12-26

### Added

- Established the independent macOS project, upstream attribution, security
  reporting policy and branch conventions.
- Added a checksum-pinned Blood compiler bootstrap and native compiler
  checks for both Mac architectures. Each CPU seals its own standard library.
- Implemented manifest-based addon routing and SRT/WebVTT parsing in Blood.
  Added native resource loading, validation and protocol fixtures.
- Drew a solid cherry with a curved stem, a softly pointed base and one
  drop in the bite. Set the wordmark in Anton. Added transparent README artwork,
  SVG, PNG, ICNS and installer assets with export and verification scripts.
- Added AppKit catalog browsing, search, genre filters, episode and source
  selection, opt-in providers, and Keychain storage for custom manifest links.
- Added AVKit playback for local files and direct HTTPS media, system
  controls, subtitle discovery and timed SubRip and WebVTT tracks.
- Added per-CPU disk images with a Finder layout, read-only mount tests,
  checksums and optional Developer ID signing and notarization. Each CPU
  runs the compiler, application and installer checks on a single runner.
- Recorded paired Intel launches against Stremio, including raw samples,
  machine details and [measurement limits](Benchmarks/README.md).

### Distribution

- The apps and embedded libraries are ad-hoc signed. The DMGs are unsigned.
  This alpha has no Developer ID signature or Apple notarization.
