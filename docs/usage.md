# Using Bloodio

## Installation

Download the [package for your platform](../README.md#download-bloodio-030)
and compare its hash with `SHA256SUMS` from the same release. Use
`shasum -a 256 FILE` on macOS, `Get-FileHash FILE -Algorithm SHA256` in
PowerShell or `sha256sum FILE` on Linux.

- **macOS 15 or later:** open the DMG or extract the ZIP, then drag
  Bloodio to Applications. Install [mpv](https://mpv.io/installation/) in
  Applications. On Apple Silicon you can also use `brew install mpv`.
  Bloodio also checks your personal
  Applications folder, MacPorts and `PATH`. Mac builds are ad-hoc signed,
  without Developer ID or notarization. Gatekeeper may block the download.
- **Windows x64 (experimental):** run Setup for the current user or extract
  the entire ZIP. Keep the executable and `bloodio.rgba` together.
  Install `mpv.exe` under `Program Files\mpv` or add its folder to `PATH`,
  then restart Bloodio. Use a current Windows installation with Direct3D 12
  and system curl. SmartScreen may warn about the unsigned installer.
- **Linux:** the DEB targets Ubuntu 24.04 on Intel/AMD or arm64. Run
  `sudo apt install ./Bloodio-Linux-x86_64.deb` with the matching filename.
  Alternatively extract the tarball and run `./Bloodio/Bloodio` with its
  bundled `libwgpu_native.so` and `bloodio.rgba`. You need glibc 2.39+,
  X11 or Wayland, a Vulkan driver, the [desktop libraries](../scripts/linux/package.sh),
  curl, mpv, `xdg-utils`, Zenity or KDialog, and `secret-tool` with an
  unlocked Secret Service keyring for credentials.

**Upgrading from 0.2.0 on a Mac:** quit the old app before launching
0.3.0. With no existing 0.3.0 preferences, Bloodio copies compatible
profiles, bookmarks, watched counts and resume positions. It leaves the
old preferences and Keychain entries intact. Reinstall addons, reconnect
Trakt and choose languages and avatars again. Keep your old data until you
have checked the import. The [previous release](https://github.com/idsib/bloodio/releases/tag/v0.2.0)
remains available.

## Find something to play

![Home before installing any addons](screenshots/welcome.png)

- **Home** offers **Browse Cinemeta** on first use. Later it shows titles
  in progress and catalog picks based on genres you save or watch.
- **Discover** lets you choose a catalog and genre, search and load more
  results. Select a poster for details, credits, trailers and sources.
  Choose a season and episode to see the relevant sources. Disable
  **Settings → Content → Search Streams** to wait for **Find streams**.
- **Library** lists bookmarks and history for the selected profile.
  Use **+ Library** or **✓ Saved** on the title page to toggle a bookmark.
  Mark a title watched or unwatched, or filter and sort the library.
- **Addons** offers Cinemeta, Anime Kitsu and OpenSubtitles. To add
  another provider, paste its configured HTTPS or `stremio://` link ending
  in `/manifest.json`. Install only trusted providers. **Retry** reconnects
  an offline provider. Confirm **Remove** to forget its saved configuration.

Catalog and subtitle providers do not guarantee a playable source.
Bloodio accepts direct HTTPS media and opens external links after confirmation.
It skips sources that require proxy headers, torrent hashes alone, archives,
DRM or unsupported transports. For your own media, **Open file** and
**Open URL** work without an account or addon.

## Playback and subtitles

![Bloodio playback controls and available tracks](screenshots/playback.png)

mpv opens the video in a separate window. Keep Bloodio open to control
pause, seek, volume, fullscreen, audio and subtitles. **Stop** or navigating
to another section ends playback. Bloodio saves catalog progress periodically
and when you stop. Resume applies to the matching video. A play counts
once at 90% completion. Direct URLs and local files stay out of the library.

Under **Settings → Player**, use the **Subtitles**, **Audio** and **Control**
sections to set preferred and secondary languages, subtitle size, volume,
initial fullscreen, seek interval, buffer and adaptive bitrate.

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
   a range-capable HTTPS source. Turning discovery off skips these requests.
   Embedded tracks and subtitles included with a stream remain available.
4. A matching embedded track takes priority. Fallback languages wait for
   provider results. Bloodio distinguishes regional variants and tries up
   to three automatic downloads. **Show Only Preferred Languages** keeps
   the selected track and tracks with unknown languages visible.
5. Choose an audio or subtitle track in Bloodio to override the automatic
   selection. **Off** disables subtitles. With history enabled, choices are
   remembered by profile and title. Remote choices require the same video
   and a matching current provider result. **Open subtitle file** accepts
   UTF-8 SRT, WebVTT and standard ASS/SSA dialogue up to 2 MiB. Formatting,
   drawings and embedded fonts are discarded. Local paths are never saved.

## Settings

- **Interface → UI Language** switches between English and Spanish.
  **Theme** changes appearance. **Content** controls the board, stream
  searches, recommendations and history. **Clear history** keeps bookmarks
  and removes resume positions and remembered tracks.
- **Integrations → Trakt:** enter a client ID from your registered Trakt app,
  choose **Connect**, open the activation page and approve the device code.
  Import up to 100 movies and 100 shows with IMDb IDs. Importing again
  skips existing bookmarks. Bloodio does not send viewing history to Trakt.
  **Disconnect** deletes local credentials. Revoke access on Trakt separately.
- **Device → Playback → Playback** controls surround sound, hardware decoding,
  pausing when the mpv window is minimized and **Custom MPV Config**.
  Enter display options such as `deband=yes; scale=lanczos` and save.
  Only [approved presentation options](../Core/settings.blood) are accepted.
  **Desktop App** controls **Quit on Close** and **Escape Key Exits Fullscreen**.
  With Quit on Close off, a small window lets you reopen Bloodio or quit.
- **Device → Streaming** checks a compatible server you operate. HTTPS is
  required outside loopback. Review the server address before checking.
  **Server Options** can change the HTTPS endpoint, cache size, caching
  drive, torrent profile and transcode profile on that server. These changes
  affect its other clients. Bloodio does not ship a streaming server.
- **Account → Manage Profiles:** create up to eight profiles with up to 1,000
  library records per profile. Profiles share addons and device settings.
  Deleting a profile removes its local library and Trakt credentials.
- **Help → Updates → Check now** contacts GitHub for the latest stable
  release. Download verifies the exact asset size and SHA-256 supplied by
  GitHub. **Show download** reveals the local file for manual installation.
  Use the release page for a Windows installer or Linux DEB.

## Shortcuts

Use Command on macOS and Ctrl on Windows and Linux. The shortcuts also
appear under **Help → Shortcuts**.

| Keys | Action |
| --- | --- |
| Command/Ctrl + 1 through 6 | Home, Discover, Library, Addons, Settings, Manage Profiles |
| Command/Ctrl + O or L | Open a file or URL outside playback |
| Command/Ctrl + comma | Settings |
| Space, Left/Right, F | Pause or resume, seek, toggle fullscreen during playback |
| Escape | Back, exit fullscreen when enabled, or stop playback |
| Command/Ctrl + Q | Quit |

## Your data

`preferences.json` holds settings, addon names and identifiers, the server
address, profile names, titles, video IDs, history and track preferences.
The `Updates` folder sits beside it.

| Platform | Default folder | Custom manifest links and Trakt credentials |
| --- | --- | --- |
| macOS | `~/Library/Application Support/Bloodio` | Keychain |
| Windows | `%APPDATA%\Bloodio` | Credential Manager |
| Linux | `$XDG_CONFIG_HOME/Bloodio` or `~/.config/Bloodio` | Secret Service |

Profiles share the same operating system account. Keep preferences, device
codes, configured links, screenshots of your library and media addresses
private. See [Security](../SECURITY.md) for what providers can observe.
