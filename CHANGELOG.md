# Changelog

## 5.0.0 — 2027-01-02

- Fixed overlapping navigation controls in compact Windows layouts.
- Android now applies bundled subtitle fonts and adjustable glyph shadows.
  Optional IntroDB skip buttons follow episode changes in the Media3 queue.
  Public timings are cached locally for a week.

- Android now keeps search inline with live suggestions and restores catalog
  focus. Added launcher icon and TV banner previews, adaptive and monochrome
  icon resources, settings groups, encrypted profile storage, manifest
  validation, add-on management and HTTPS streaming server controls.

- Android previews now defer offscreen artwork, skip static shelf scroll
  messages, and use an immediate focus ring on devices with up to 2 GiB.
  Added Anime Kitsu, paginated Cinemeta grids, eight profiles, twelve
  avatars, search history clearing, playback speed and subtitle preferences.
  Compatible series can queue the next episode in the same Media3 player.

- Added separate Android TV and mobile previews in `Android/` with a shared
  Blood UI adapter for Plasma, profiles, catalog browsing, saved titles,
  per-profile search and progress, and Media3 playback. Added local builds,
  playback tests and emulator measurements. Desktop and the earlier TV
  preview remain separate.

- Centered desktop playback times and improved seek accuracy at both ends
  of the timeline. Widened the vertical pointer target.
- Added local profiles and watchlists to Android TV, with the official
  wordmark, centered search icon and animated remote focus.

- Restored the volume slider beside mute whenever the desktop playback controls are visible.

- Added an Android TV preview with D-pad navigation, catalog search, a
  local watchlist, direct HTTPS and file playback, and emulator tests.

- Softened artwork edges around the sidebar and search bar. Skipped blur
  on padded pages and deferred poster controls for distant shelves.
- Reused the video conversion buffer during resize and released it when
  minimizing the player while retaining the last displayed frame.

- Added live title suggestions and recent searches for each profile.
- Supported macOS windows down to 740 × 500 with compact settings and
  stacked title details.
- Integrated blood-mp's progress redraw scheduler and deferred nonessential
  libmpv property observations until the file loads.

- Limited torrent prefetch for bounded range requests. Reduced offscreen
  rendering and released unused shelf textures during playback.
- Simplified player popups with a compact track list and fixed controls.
  Moved server selection out of catalog rows into the in-player source menu.

- Adapted verified torrent read-ahead to probes, seeks and continuous play.
- Reduced redundant video conversions, timeline updates and peer polling.
  Retired replaced external subtitle tracks during playback.
- Compacted subtitle controls and added persistent glyph shadow intensity
  and blur. Added optional local Whisper transcription and IntroDB skip buttons.

- Refined heading weights, text sizes and line spacing across Bloodio.
- Added an episode preview with artwork, countdown, progress and Play now.
- Streaming loads Server Options automatically from the saved server.
- Enabled Cinemeta, Anime Kitsu and AniZip by default with artwork fallback.
  Services that require keys still need configuration.

- Fixed startup restoration for saved stream providers and missing Library
  covers. Centered the Continue Watching removal icon.
- Torrent names and Play now start local playback directly. Playback Options
  show more file details and keep server and debrid actions available.
- Kept episode transitions in the player, including peer playback. Removed
  the player logo and tightened subtitle controls.

- Added playback speed, current title and episode information, and live
  torrent statistics. Volume expands on hover and paused controls fade.
  Updated the subtitle layout and filled play and pause icons.
- Kept the local torrent session alive across interrupted range requests
  and added an in-player retry for stalled peer streams.

- Blended the sidebar and search bar into the content and refreshed the
  playback controls. Audio tracks (A) and subtitles (C) have compact panels.
  Episode controls moved to the bottom bar alongside volume. Circular
  ten-second jumps flank play and pause.
- Removed the initial network buffer wait, combined rapid seeks and reused
  the player layout for video frames with unchanged geometry.

- Added horizontal catalog shelves, a rotating Home Spotlight with a
  selectable source, and keyboard search with Command/Ctrl + K or F.
- Fixed diagonal trackpad swipes, momentum and interrupted shelf animations.
  Drag posters or use Shift with the scroll wheel to browse horizontally.
- Spotlight artwork scrolls away with its title. Added a grid-and-plus
  Add-ons icon and subtle blur along the sidebar and search bar.
- Smoothed Spotlight fades and interrupted shelf movement. Discarded
  artwork no longer triggers redraws. Search now expands in place
  with Return to submit and Escape to dismiss.
- Added Spotlight and title artwork, transparent logos,
  soft gradients and Lucide icons throughout navigation, Settings and the
  player. Player controls fade over video and the scrubber expands on hover.
  Removed the macOS app icon rim. Local builds can supply JetBrains Sans.
- Grouped Settings by task. Integrations now manages Cinemeta, Anime Kitsu,
  AIOMetadata, Trakt and optional TMDB, TheTVDB, OMDb, MDBList, Fanart.tv,
  RPDB and AniZip lookups. Keys and configured manifests use the system
  credential store. Additional services are off by default.
- Restored local recommendations on Home, kept Discover searches separate
  and fixed artwork loading as shelves scroll into view.
- Matched the sidebar to the app background in both appearances and
  stopped redrawing idle screens every second.
- Shared in-flight title requests, preferred the originating catalog provider
  and bounded the in-memory metadata cache. Locked addons can be retried
  after launch without blocking the main window on Keychain.
- Reused catalog results between Home, Spotlight and Discover. Multi-provider
  searches now stay active until the last response arrives.
- Read catalog and title responses in a single validation pass. Cinemeta
  titles query other metadata addons only if the primary lookup fails.
  Enabled enrichment services fill gaps without delaying playback.
- Fixed missing subtitles in the embedded player. Customize text subtitles
  in Settings or during playback with a live preview and reset. The default
  is white Helvetica Neue Regular with a soft black shadow.
- Added a bundled helper for authorized peer playback and optional
  per-profile Real-Debrid, TorBox and Premiumize accounts. Peer playback
  requires confirmation. Provider-only sources stay with their service.
- Optimized macOS video conversion and scaling. Player events and new
  frames wake the native window directly. Metal reuses textures, and minimized
  playback skips video conversion and uploads.
- Added a volume slider, buffering progress, independent audio and subtitle
  timing controls, and a reset for each offset. Seeking is available only
  when the source supports it.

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
