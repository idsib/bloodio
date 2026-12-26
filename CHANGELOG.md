# Changelog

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
