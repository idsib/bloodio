# Using Bloodio

Bloodio uses macOS 15 or later. No account is required. The initial window
does not contact an addon until you choose one. You can play a file or
direct stream without installing anything.

## Choose a source

**Browse Cinemeta** installs the Cinemeta catalog and metadata provider.
In **Addons** (⌘4), install OpenSubtitles for subtitle discovery or Anime
Kitsu for anime catalogs. To install a custom provider, choose **Add addon**
and paste its complete manifest link. Use
`https://example.org/manifest.json` as a format example. A `stremio://`
link uses the same path over HTTPS. Configure providers that need accounts
on their own websites before installing them. **Configure** accepts a new
manifest link from the same host. Bloodio checks it before replacing the
saved link. **Reload** retries unavailable providers.

## Home and Library

**Home** (⌘1) shows in-progress titles, recommendations based on the genres
in your local library and previews of installed catalogs. Choose **See all**
to open a catalog in Discover. **Save** on a title adds a bookmark to
**Library** (⌘3). Click **Saved** to remove the bookmark. Watch history
keeps previously played titles in the list until cleared.

Library supports search, Last Watched, A–Z, Z–A, Most Watched, Watched and
Not Watched. **Mark watched** and **Watched** let you set or clear that
status. In the built-in player, reaching 90% counts a play and clears the
resume position. The latest episode and play count belong to the title.
Open a partially watched title and choose **Resume** to continue.

## Browse and search

1. In **Discover** (⌘2), switch between **Movie**, **Series** and **Anime**.
   Cinemeta offers **Popular** and **Featured** with genre filters. **New**
   starts with the first year offered by the provider. **Cinema** filters
   movies released in the past 120 days. Cinemeta anime uses its Anime
   series filter. Anime **New** sorts by premiere date. These local filters
   and extra genre filters on year pages apply to loaded titles; use
   **Load more** to include additional results.
2. **Load more** appends the next page. Anime **New** reorders the loaded
   titles by date and returns to the top. Other catalogs keep your place. If a
   request fails, the current titles stay visible. Click **Load more** again
   to retry. **Refresh** starts over at the first page. The grid holds up
   to 2,000 titles and stops when the provider runs out of new results.
3. Press ⌘F, enter a title and press Return. Search covers installed
   searchable catalogs. The result tabs filter by type. **Clear** returns to the
   selected catalog and filter. “No titles found” means the search returned
   no matches. A request failure shows an error instead.
4. Open a title for its poster, synopsis, runtime, genres, IMDb score and
   credits when available. Choose a season, then an episode to see its
   release date, summary and available sources. Specials follow numbered
   seasons. Selecting another episode cancels the previous lookup.
5. Choose a source and **Play**. A trailer is separate from the title.
   Bloodio asks before opening an external site. Use **Retry details** or
   **Retry streams** after a provider failure. Press ⌘[ to return.
   Cinemeta supplies metadata. Playback requires a compatible source and
   permission to watch it.

If a first page fails, check your connection and click **Refresh**.
Bloodio blocks unexpected redirects. Report a repeatable error with the
provider name and HTTP status if available. Omit private links and searches.

The app supports up to 16 installations. If one fails to load, use
**Addons → Reload** to try again, or **Remove** to forget its configuration.
Only install providers you trust. They can see your IP address, searches
and requested identifiers. An installed subtitle provider may also receive
the filename, size and video hash for the chosen stream.

## Playback

Use ⌘O to open a local file or ⌘L to paste a direct HTTPS media link.
AVKit provides floating controls, a scrubber and picture in picture.
With the video focused, press Space to play or pause and ←/→ to move
ten seconds by default within the available range. Change the interval in
**Settings → Shortcuts**. Use ⌃⌘F for full screen.
For live HLS the server determines how far back you can seek.
Available containers, codecs, hardware acceleration and HDR depend on
macOS and the Mac's hardware. H.264 MP4 is a useful starting point.
An HTTPS HLS playlist also needs compatible tracks and accessible segments.

Direct playback skips streams that require custom proxy headers. External
HTTPS destinations open in your browser only after confirmation. Torrent,
IPFS, archive, legacy JSON-RPC, DRM and insecure HTTP transports are outside
this release. When a provider has no compatible source, try another
provider or open a supported file.

### Automatic audio and subtitles

1. In **Settings → Player**, choose **Preferred Audio Language**. The
   default follows the Mac's language. **Original language** uses title
   metadata, then country information, then the device language. **Default
   (media file)** keeps the player's choice unless a secondary language matches.
2. Set **Preferred Language** for subtitles and optionally a fallback.
   **None** (the default) and **Forced** skip regular automatic captions.
   With **Use Forced Subtitles** on, matching audio uses a forced track for
   translated phrases or signs when available. With no regular language
   selected, this applies when the audio matches a preferred audio language.
   Turn this switch off to request full captions in the same language as
   the audio. If the player reports no audio track, forced matching waits
   for one; manual choices remain available.
3. **Find subtitles** asks compatible installed addons in parallel for
   catalog streams. Where the source supports byte ranges, Bloodio can read
   the first and last 64 KiB to compute a missing movie hash. A rejected
   range falls back to the available hints. Turn discovery off to skip
   provider requests and matching reads. Embedded tracks and subtitles
   supplied with the stream remain available. Direct files and pasted URLs
   never trigger a catalog lookup.
4. Open the player's subtitles menu to see languages, track counts and
   sources. **Show Only Preferred Languages** also keeps the current
   selection and tracks with unknown languages visible. A preferred
   embedded track wins; a fallback language waits for provider results.
   A provider failure leaves the video playing. Try another track or file
   if captions are absent or mistimed.
5. Use **Audio**, select a subtitle track, or choose **Subtitles off** to
   override automatic selection. Choices are remembered per profile and
   catalog title. External provider choices apply to the same episode;
   a previous episode's subtitle URL is never applied to a different one.
   Clearing watch history removes remembered track choices.

**Open subtitle file…** accepts UTF-8 `.srt`, `.vtt`, `.ass` and `.ssa`
files up to 2 MiB. File paths are never saved. ASS/SSA support covers
standard timed dialogue rendered as plain text. Rich styles, drawings,
fonts, archives and sidecar overlays in picture in picture are unsupported.

### Optional mpv

The built-in player is the default. Choose **Player…** or **Bloodio →
Default Player…**, select **mpv**, then **Save**. Bloodio checks for the
registered `io.mpv` application, `mpv.app` in Applications or your own
Applications folder, and the standard Homebrew and MacPorts locations.
Reopen the dialog after installing mpv. Bloodio does not bundle it.

The preference applies to files, direct streams and compatible addon
sources. The external process receives the selected address, including any
access parameters, over a private pipe. Only select a trusted installation.
mpv manages its own tracks, controls, media requests and redirects. Bloodio
can pass a saved position to mpv. Watch progress, subtitle discovery and
the sidecar overlay use the built-in player. If mpv
is missing or reports a playback error, you can retry in Bloodio.

## Settings and local data

Use **Settings** (⌘5 or ⌘,) to change the startup page, light or dark
appearance, poster density, recommendations, playback behavior, seek
interval and subtitle size. **Streaming** sets the preferred forward
buffer and adaptive bitrate for the next stream. AVFoundation can adjust
both. **Updates → Check now** contacts GitHub for the latest stable version.

**Account → Manage Profiles** switches between up to eight local profiles.
Each holds up to 1,000 library titles, its own watch history and its own
Trakt connection. **Content → Clear history** keeps bookmarks. Deleting a
profile removes its library and local credentials. Addons and app-wide
preferences are shared. Profiles do not restrict access on a shared Mac.

**Integrations → Trakt** requires a client ID from an app you register with
Trakt. Enter the ID, select **Connect**, open Trakt's activation page and
approve the device code. **Import** adds up to 100 recent movies and 100
shows with IMDb IDs to your library. Importing again skips existing
bookmarks. Bloodio does not send viewing history to Trakt. **Disconnect**
removes the local credentials. Revoke authorization on Trakt separately.

Local preferences hold settings, titles, video IDs, viewing progress, track
preferences, public presets and addon names and hosts. macOS Keychain holds
custom manifest links, Trakt credentials and manually selected provider
subtitle URLs. Removing an addon deletes its manifest link and prevents
automatic reuse of its saved URL while absent. Ad-hoc builds can trigger
Keychain prompts after upgrades. Keep a separate copy of the provider's
setup instructions.

Bloodio maintains an in-memory poster cache. It sends no player events or
library updates to addons. Cinemeta can redirect public catalog pages to
`cinemeta-catalogs.strem.io` and small posters to `live.metahub.space`.
These hosts can see your IP address and the requested page or poster.
macOS, the browser, providers and media hosts
have their own network and history policies. Never share configured links
or media addresses in screenshots or diagnostics.
