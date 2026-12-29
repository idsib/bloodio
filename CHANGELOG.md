# Changelog

## 0.4.0 — 2026-12-29

### Added

- Embedded native playback in Blood using libmpv with a black
  cinematic interface and cherry-red `#DC1F3A` controls. No external mpv
  installation or separate video window is used. macOS and Windows include
  libmpv 0.42.0; Linux packages use the system `libmpv2`.
- Custom player controls: play/pause, seek, draggable timeline with preview,
  volume, mute, fullscreen, keyboard shortcuts and native title bar
  integration with platform window controls and responsive sidebar.
- Source switching drawer with Quality, HDR, Codec, Language and Provider
  filters, playable-source deduplication and progress preservation.
- Next-episode autoplay fetches sources with 90 seconds left, respects
  filters and `bingeGroup`, and shows a cancellable 15-second countdown.
  You can skip recognized intro and credits chapters.
- Bounded recovery that retries a failed network stream once and then tries
  one compatible alternative from the same provider, keeping the saved
  position and refusing automatic peer sources.
- Audio and subtitle drawer with inline and provider tracks, paging up to
  500 results, subtitle sync and size controls, and manual track overrides.
- Stremio and Torrentio compatibility for common stream rows, including
  optional configured streaming-server playback after explicit consent for
  peer sources.
- Pinned benchmark harness measuring automatic hardware decoding and
  software decoding on a fixed 1080p H.264 workload, plus Apple SF Pro and
  cross-platform Inter 4.1 typography.

### Changed

- Replaced external mpv IPC with direct libmpv bindings and GPU texture
  uploads on macOS, Windows and Linux. macOS links a pinned LGPL libmpv
  build without Swift; Windows bundles the upstream LGPL libmpv archive.
- Updated the minimum seek, buffer, bitrate, hardware decoding, surround,
  autoplay and minimize-pause settings for embedded playback.
- Help → Shortcuts lists playback keys for volume, mute, tracks, next
  episode and skipping.

### Fixed

- Restored HTTPS segment loading for direct `.m3u8` playlists while
  keeping local file references and unencrypted HTTP segments blocked.
- Restored Stremio addon resource paths and stream parsing for compatible
  Torrentio-shaped responses.
- Kept loading and error states isolated by generation so stale subtitle,
  episode, artwork or authorization results cannot affect playback.
- Fixed Windows test startup with the bundled libmpv DLL and restored
  benchmark uploads for all five build targets.
- Kept macOS title-bar dragging aligned with the pointer across successive
  moves. Windowed video now fits below the title bar on macOS and Windows
  so tall frames keep their top and bottom edges.
- Playback benchmarks now check the uploaded frame size even on smaller
  displays.

## 0.3.0 — 2026-12-28

### Added

- Native Windows x86_64 and Linux x86_64/arm64 builds alongside both Mac
  architectures. Windows offers Setup and ZIP; Linux offers DEB and tar.gz.
- Six new 3D red foxes with cherries, sunglasses, headphones and other
  accessories alongside six red squirrels in **Manage Profiles**.
- English and Spanish settings, a profile shortcut, server status and
  configuration, and verified update downloads for each platform.

### Changed

- Rebuilt the desktop application in Blood with BloodHeroUI components and
  BloodUI-rendered artwork. Removed the Swift application, generated header
  and separate core library. The logo, navigation and installer use `#DC1F3A`.
- Redesigned movie and series pages with backdrops, episode artwork, source
  selection, progress, bookmarks and profile-specific recommendations.
- Playback requires a separate installation of mpv. Bloodio controls its
  video window over local IPC, tracks progress, and remembers track choices.
- Subtitle matching uses stream hints or bounded MovieHash reads, concurrent
  provider requests, forced and regional tracks, and up to three automatic
  candidates. Provider and local subtitle files are converted to plain SRT.
- On the first Mac launch, Bloodio copies compatible 0.2.0 profiles, bookmarks
  and progress into its new store. The old data stays in place. Reinstall
  addons, reconnect Trakt and choose your preferred tracks again.
- macOS apps are ad-hoc signed. Installers and Windows builds are unsigned.
  Apple notarization is unavailable. Windows support is experimental.

## 0.2.0 — 2026-12-27

### Added

- Home, Discover, Library, Addons and Settings in a native sidebar, with
  BloodHeroUI dark and light themes, Lucide icons and keyboard navigation.
- Continue Watching, genre-based recommendations, saved titles, watch
  counts, resume positions, library search and six orders and filters.
- Local profiles with separate libraries, history, track choices and
  optional Trakt watchlist imports via device authorization.
- Movie, series and anime discovery, including recent premieres, year and
  genre filters. Added Anime Kitsu and a way to replace a configured addon link.
- Automatic subtitle discovery across compatible Stremio providers,
  video hash and filename matching, primary and secondary language
  preferences, forced tracks, language grouping and manual overrides.
- Plain-text ASS/SSA dialogue alongside SRT and WebVTT subtitles.
- Player, streaming, shortcut, appearance, startup and update settings.
- Independently launch-tested app ZIPs alongside both native DMGs.

### Changed

- Blood now resolves the interface theme and icons, ranks library entries,
  validates subtitle descriptors and computes OpenSubtitles movie hashes.
- Settings opens with ⌘,. Addons moved to ⌘4. Use ⌘1 through ⌘5 to navigate.
- Updated the app to build 3. Application and embedded library signatures
  are ad hoc. Disk images are unsigned and Apple notarization is unavailable.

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
