# Using Bloodio

## Installation

Download the [package for your platform](../README.md#download-bloodio-040)
and compare its hash with `SHA256SUMS` from the same release. Use
`shasum -a 256 FILE` on macOS, `Get-FileHash FILE -Algorithm SHA256` in
PowerShell or `sha256sum FILE` on Linux.

- **macOS 15 or later:** open the DMG or extract the ZIP, then drag
  Bloodio to Applications. The app bundles libmpv, so no separate player is
  needed. Mac builds are ad-hoc signed, without Developer ID or
  notarization. Gatekeeper may block the download.
- **Windows x64 (experimental):** run Setup for the current user or extract
  the entire ZIP. Keep the executable, `libmpv-2.dll`, `LICENSE.LGPL`,
  fonts, `bloodio.rgba` and resources together. Use a current Windows
  installation with Direct3D 12 and system curl. SmartScreen may warn about
  the unsigned installer.
- **Linux:** the DEB targets Ubuntu 24.04 on Intel/AMD or arm64. Run
  `sudo apt install ./Bloodio-Linux-x86_64.deb` with the matching filename.
  Alternatively install `libmpv2`, extract the tarball and run
  `./Bloodio/Bloodio` with its bundled `libwgpu_native.so`, fonts and
  `bloodio.rgba`. You need glibc 2.39+, X11 or Wayland, a Vulkan driver,
  the [desktop libraries](../scripts/linux/package.sh), curl, `xdg-utils`,
  Zenity or KDialog, and `secret-tool` with an unlocked Secret Service
  keyring for credentials.

**Upgrading from 0.2.0 on a Mac:** quit the old app before launching.
With no existing preferences, Bloodio copies compatible profiles,
bookmarks, watched counts and resume positions. It leaves the old
preferences and Keychain entries intact. Reinstall addons, reconnect
Trakt and choose languages and avatars again. Keep your old data until you
have checked the import. The
[previous release](https://github.com/idsib/bloodio/releases/tag/v0.2.0)
remains available.

## Find something to play

![Home before installing any addons](screenshots/welcome.png)

- **Home** shows Cinemeta and Anime Kitsu shelves by default, along with
  titles in progress. Swipe sideways on a trackpad, drag
  the posters, use Shift with the mouse wheel or select the arrows.
  A sideways swipe on Spotlight fades to the next or previous title.
  Spotlight artwork scrolls away with its title. You can interrupt a shelf
  animation with a swipe or drag. Hovering
  highlights the border without resizing the poster.
  **Settings → Content** lets you hide Spotlight or choose its catalog.
  **For you** uses genres from saved and watched titles to rank unseen
  titles locally. Turn off **Recommendations** to hide it.
- On Home, Discover or Library, press **Command/Ctrl + K** or click
  **Search** to expand the button into a focused search field.
  Press Return to see results in Discover or Escape to cancel.
  Choose a suggested title to search for it. With an empty field, the
  six most recent searches appear first. Use × to forget one or **Clear**
  to forget all 12 saved searches for this profile. Turn off **Remember
  watch and search history** in Settings → Content to stop saving searches.
- On macOS, resize the window down to 740 × 500 points. In narrow windows
  the settings categories use icons and playback options follow title details.
  Artwork fades into the sidebar and search bar. Distant poster rows load
  as you approach them, keeping scrolling lightweight on large catalogs.
- **Discover** groups titles by catalog and genre. Use **Search** at the
  top to search installed catalogs and **Clear** to return to browsing.
  Select a poster for details, credits, trailers and sources.
  For Cinemeta titles, Bloodio checks other metadata addons only if
  Cinemeta can't return matching details. Optional enrichment services
  and stream searches are separate.
  Choose a season and episode to see the relevant sources. Disable
  **Settings → Content → Search Streams** to wait for **Find streams**.
- **Library** lists bookmarks and history for the selected profile.
  **Filter library** narrows that list locally.
  Use **+ Library** or **✓ Saved** on the title page to toggle a bookmark.
  Mark a title watched or unwatched, or filter and sort the library.
- **Addons** offers Cinemeta, Anime Kitsu and OpenSubtitles. To add
  another provider, paste its configured HTTPS or `stremio://` link ending
  in `/manifest.json`. Stremio stream addons such as Torrentio work when
  their manifests, resource paths and stream rows are compatible. Install
  only trusted providers. **Retry** reconnects an offline provider. Confirm
  **Remove** to forget its saved configuration.
  If macOS needs permission to unlock a saved addon, choose **Retry** to
  bring up the Keychain prompt. Bloodio can start while the addon is locked.
- Opening a poster prefers details from its catalog provider. Bloodio
  shares pending requests and caches details in memory for six hours.
  If a refresh fails, it can reuse details up to seven days old.
  Home and Discover reuse catalog pages for up to ten minutes. Search
  results are excluded from this cache. Bloodio also keeps a limited set
  of public Cinemeta catalog pages and images on disk for quicker startup.
- For an authorized torrent, select its name or **Play** to start the bundled
  helper. Peers and trackers can see your IP address and the torrent hash.
  The chart button shows live peer count, download and upload rates, the
  selected file’s cached percentage and the info hash. Uploading remains
  disabled. Cached coverage can fall as older pieces are evicted. External
  servers only expose the hash here. Use **Retry** after an interruption
  to reopen the same source at the saved position.
  Catalog **Play** starts the built-in player at the saved position when
  available. **Switch source → Server** in the player sends the hash, file
  selection and available trackers to your configured streaming server.
- To use a debrid account, copy its API key and choose **Settings
  → Streaming → Debrid → Paste & save key** beside Real-Debrid, TorBox or
  Premiumize. Clear the clipboard afterward. Select the service by name
  beside a source. The service receives the hash and may add a
  transfer to your account. Provider-only sources require the matching
  service. A configured addon that returns a playable HTTPS link already
  has what it needs. **Remove key** forgets this profile's local key.

Catalog and subtitle providers do not guarantee a playable source.
Bloodio accepts direct HTTPS media, including HLS links whose path ends
in `.m3u8` and whose segments use HTTPS. It opens external links after
confirmation. For direct files it accepts validated `User-Agent`, `Origin`
and `Referer` request headers. It skips unsupported headers, archives,
DRM and unsupported transports. For your own media, **Open file** and
**Open URL** work without an account or addon.

## Playback inside Bloodio

![Bloodio playback controls](screenshots/playback.png)

Playback is embedded in the Bloodio window using libmpv. The interface
keeps the platform title bar and native window controls. The sidebar shares
the app background in both appearances. The player fills the content area with a black canvas and
cherry-red accent controls.

- **Play or pause**, adjust the slider beside the speaker, click the speaker to
  mute, or toggle fullscreen. Controls fade after 2.5 seconds, including
  while paused. Move the pointer or use a control to bring them back.
  Elapsed and total time stay centered as the controls change. Drag the
  seek bar to preview a position and release to jump there.
- The speed gauge offers 0.5×, 1×, 1.25×, 1.5×, 1.75×, 2× and 4×.
  The information button shows title details and up to three upcoming
  episodes when available.
- On seekable videos, jump by the configured interval or drag the timeline
  to preview a time. Release to seek. The center arrows jump ten seconds.
  Previous and next episode controls appear in the bottom bar when available.
  Volume changes apply to this playback.
- **Buffering** shows progress toward resuming playback. Network streams
  can start as soon as the first frame is ready. After a stall, cached
  streams wait for one second of media, or two seconds if the buffer
  setting exceeds six seconds.
- **Switch source** opens the source drawer with **Quality**, **HDR**,
  **Codec**, **Language** and **Provider** filters. Changing sources keeps
  the current position, play count and fullscreen state. Use **Next** on
  the timeline or press `N` to advance manually.
- **Audio track** (`A`) selects the audio language and adjusts audio sync
  in 50 ms steps, including when a single audio track is available.
- **Subtitles** (`C`) offers **Off**, **Open file…**, **Style**,
  size (`A−`/`A+`), inline tracks and up to 500 provider results in pages
  of 16. The track list scrolls independently so you can keep the size
  and sync controls in reach. Adjust subtitle sync in 100 ms steps. Use **+** if sound or text
  arrives early and **−** if it arrives late. **Reset** clears that offset.
  Both offsets apply immediately to the current source.
- **Skip intro and credits** uses chapter markers
  such as `Intro`, `Opening`, `Credits` or `Outro`, or their Spanish
  equivalents. Turn on **Settings → Player → Control → IntroDB skip buttons**
  for additional episode markers. Bloodio caches the public list for a week
  and checks episode IDs locally. It ignores timings that extend more than
  five seconds beyond the video. Contains data from [IntroDB](https://introdb.app)
  under the [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/).
- With autoplay enabled, Bloodio starts fetching **Next episode** sources
  from the same provider with 90 seconds left. The last 15 seconds show the upcoming
  episode title, a thumbnail when available, a countdown and a progress bar.
  Choose **Play now** to advance early or **Cancel autoplay** to stay. At the end, Bloodio plays a
  matching source without leaving the player. If no match is available,
  choose a source in the player. Bloodio keeps the playback method and respects filters
  and `bingeGroup` and skips specials and future episodes. Cancelling
  clears the queue. You can still start the next episode manually.
- **Recovery** retries a failed network stream once from the saved position,
  then tries one compatible alternative from the same provider. Direct streams never switch to peer playback automatically.
  Peer episodes can continue through the same provider and playback method.
- On macOS and Windows, **Pause Playback When Minimized** pauses playback
  when the window is minimized or switched to the compact window. On Linux,
  **Pause in Compact Window** applies when closing to Bloodio's compact
  window. The Linux window host does not report desktop minimization.
  Restoring resumes only an automatic pause; a manual pause stays paused.

Bloodio saves progress every 15 seconds and when you stop or switch
sources. Resume applies to the matching video. A play counts once at 90%
completion. Direct URLs and local files stay out of the library. Temporary
subtitle files are removed when playback ends.

## Subtitles and tracks

![Audio and subtitle drawer](screenshots/tracks.png)

Under **Settings → Player**, the **Subtitles**, **Audio** and **Control**
tabs set preferred and secondary languages, volume,
fullscreen start, autoplay, seek interval, buffer and adaptive bitrate.

Open **Subtitle style** in **Settings → Player** or **Subtitles → Style**
during playback. The preview updates as you change
the font, size, bold weight, shadow, text and background colors, opacity
and vertical position. Shadow intensity adjusts the black shadow on text.
For adjustable shadow blur, leave background opacity at zero so the subtitle
box stays sharp. A position of 100% places the text at the bottom.
Changes apply even while paused and persist across videos. **Reset style**
restores centered, white (`#FFFFFF`) Helvetica Neue Regular at the bottom,
with a soft black shadow and transparent background. If the selected font
is missing, the system supplies a fallback. Embedded text styling is
ignored. Bitmap subtitles retain their original artwork.

### Optional local transcription

Enable **Settings → Player → Subtitles → Generate missing subtitles locally**
for local videos with audio and no embedded subtitles. Install FFmpeg and
[whisper-cli](https://github.com/ggml-org/whisper.cpp) in `/opt/homebrew/bin`
or `/usr/local/bin`. Place a trusted multilingual `ggml-base.bin` model in
`~/Library/Application Support/Bloodio/`. Bloodio never downloads a model.
It processes one minute of audio at a time, using FFmpeg’s default audio
track. Captions can lag playback, especially after a seek. Selecting a track
or **Off** stops transcription. Session files are removed when playback closes.

![Player settings](screenshots/player-settings.png)

1. **Device language** follows the operating system. **Original language**
   uses title metadata, then country and the device language. **Default**
   keeps mpv's audio choice unless a secondary language matches.
2. **None** and **Forced** skip automatic full captions. With **Use Forced
   Subtitles** on, matching audio uses a forced track for translated phrases
   or signs. With no regular subtitle language, the audio must match a
   preferred audio language. Disable forced matching for full captions in
   the same language as the audio.
3. **Find Subtitles** asks compatible addons concurrently for catalog
   streams. They can receive the video ID, filename, size and movie hash.
   To obtain a missing hash, Bloodio can read the first and last 64 KiB of
   a range-capable source. Turning discovery off skips these requests.
   Embedded tracks and subtitles included with a stream remain available.
4. A matching embedded track takes priority. Fallback languages wait for
   provider results. Bloodio distinguishes regional variants and tries up
   to three automatic downloads. **Show Only Preferred Languages** keeps
   the selected track and tracks with unknown languages visible.
5. Choose an audio or subtitle track to override the automatic selection.
   **Off** disables subtitles. With history enabled, choices are remembered
   by profile and title. Remote choices require the same video and a
   matching current provider result. **Open subtitle file** accepts UTF-8
   SRT, WebVTT and standard ASS/SSA dialogue up to 2 MiB. Formatting,
   drawings and embedded fonts are discarded. Local paths are never saved.

## Settings

- **Interface → UI Language** switches between English and Spanish.
  **Theme** changes appearance. **Content** controls the board, stream
  searches, recommendations and history. **Clear history** keeps bookmarks
  and removes resume positions, recent searches and remembered tracks.
- **Integrations → Providers:** Cinemeta and Anime Kitsu are enabled by
  default. To add AIOMetadata, copy
  your configured AIOMetadata HTTPS link ending in `/manifest.json` and
  choose **Paste manifest**. These share the installations in **Addons**.
  Use **Retry** to reconnect or **Remove** to uninstall.
- **Enabled services:** AniZip starts enabled. For services that require a
  key, copy your API key and select **Paste &
  enable** for that service. Clear your clipboard afterward. Toggle a
  service off to keep its key, or choose **Remove → Delete key** to forget
  it. Services are shared across profiles. Bloodio adds the defaults once
  on first launch or upgrade. Later removals and disabled settings persist.
  Enabled services receive identifiers for titles you open. The original
  catalog and playback IDs stay intact if a lookup fails.
  - **TMDB** (v3 key) and **TheTVDB** (v4 project key) provide additional
    title details and artwork. **OMDb** fills gaps in credits and ratings.
    **MDBList** adds critic and audience scores.
  - **Fanart.tv** uses TMDB movie or TVDB series IDs for artwork and
    transparent logos. **AniZip** maps Kitsu and anime IMDb IDs without
    an API key. Both can supply artwork when the original image fails.
  - **RPDB** receives visible poster IMDb IDs and overlays ratings on
    posters. If a rated poster fails, the original poster is used.
- **Integrations → Trakt:** enter a client ID from your registered Trakt app,
  choose **Connect**, open the activation page and approve the device code.
  Import up to 100 movies and 100 shows with IMDb IDs. Importing again
  skips existing bookmarks. Bloodio does not send viewing history to Trakt.
  **Disconnect** deletes local credentials. Revoke access on Trakt separately.
- **Playback** controls surround sound,
  hardware-accelerated decoding, automatic pausing and **Custom MPV
  Config**. Enter display options such as `deband=yes; scale=lanczos` and
  save. Only [approved presentation options](../Core/settings.blood) are
  accepted. **Desktop App** controls **Quit on Close** and **Escape Key
  Exits Fullscreen**. With Quit on Close off, closing shows a compact
  window with **Open Bloodio** and **Quit**.
- **Streaming** loads options from your saved server when you open the
  page. Use **Refresh** to reconnect or **Save & check** after editing
  the address. HTTPS is required outside loopback.
  **Server Options** can change the HTTPS endpoint, cache size, caching
  drive, torrent profile and transcode profile on that server. These changes
  affect its other clients.
- **Manage Profiles:** create up to eight profiles with up to 1,000
  library records per profile. Profiles share addons and device settings.
  Deleting a profile removes its local library and Trakt credentials.
- **Updates → Check now** contacts GitHub for the latest stable
  release. Download verifies the exact asset size and SHA-256 supplied by
  GitHub. **Show download** reveals the local file for manual installation.
  Use the release page for a Windows installer or Linux DEB.

## Shortcuts

Use Command on macOS and Ctrl on Windows and Linux. The shortcuts also
appear under **Help → Shortcuts**.

| Keys | Action |
| --- | --- |
| Command/Ctrl + 1 through 6 | Home, Discover, Library, Addons, Settings, Manage Profiles |
| Command/Ctrl + K or F | Focus search on Home, Discover or Library |
| Command/Ctrl + O or L | Open a file or URL outside playback |
| Space, Left/Right, Up/Down | Pause or resume, seek, adjust volume during playback |
| F, M | Fullscreen, mute |
| A, C | Audio track, subtitles |
| N, S | Next episode, skip recognized intro or credits |
| Escape | Back, exit fullscreen when enabled, or stop playback |
| Command/Ctrl + Q | Quit |

## Your data

`preferences.json` holds settings, addon names and identifiers, the server
address, profile names, titles, video IDs, history and track preferences.
The `Updates` folder sits beside it.

| Platform | Default folder | Custom manifest links, Trakt credentials, provider and debrid keys |
| --- | --- | --- |
| macOS | `~/Library/Application Support/Bloodio` | Keychain |
| Windows | `%APPDATA%\Bloodio` | Credential Manager |
| Linux | `$XDG_CONFIG_HOME/Bloodio` or `~/.config/Bloodio` | Secret Service |

Profiles share the same operating system account. Keep preferences, device
codes, configured links, screenshots of your library and media addresses
private. See [Security](../SECURITY.md) for what providers can observe.
