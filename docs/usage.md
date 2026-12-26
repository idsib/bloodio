# Using Bloodio

Bloodio uses macOS 15 or later. No account is required. The initial window
does not contact an addon until you choose one. You can play a file or
direct stream without installing anything.

## Choose a source

**Browse Cinemeta** installs the Cinemeta catalog and metadata provider.
In **Bloodio → Addons** (⌘,), install OpenSubtitles for subtitle discovery
or choose **Add addon** and paste a provider's complete manifest link. Use
`https://example.org/manifest.json` as a format example. A `stremio://`
link uses the same path over HTTPS. Configure providers that need accounts
on their own websites before installing them.

## Browse and search

1. Use the catalog menu to switch between **Movie** and **Series**. Cinemeta
   offers **Popular** and **Featured** with genre filters. **New** uses a
   year instead and starts with the first year offered by the provider.
2. **Load more** appends the next page without moving your place. If that
   request fails, the current titles stay visible. Click **Load more** again
   to retry. **Refresh** starts over at the first page. The grid holds up
   to 2,000 titles and stops when the provider runs out of new results.
3. Press ⌘F, enter a title and press Return. Search covers installed
   searchable catalogs across movies and series. **Clear** returns to the
   selected catalog and filter. “No titles found” means the search returned
   no matches. A request failure shows an error instead.
4. Select a result, choose an episode if available, then a source. Press
   ⌘[ to return. Cinemeta supplies metadata. Playback requires a compatible
   source and permission to watch it.

If a first page fails, check your connection and click **Refresh**.
Bloodio blocks unexpected redirects. Report a repeatable error with the
provider name and HTTP status if available. Omit private links and searches.

The app supports up to 16 installations. If one fails to load, use
**Addons → Reload** to try again, or **Remove** to forget its configuration.
Only install providers you trust. They can see your IP address, searches
and requested identifiers. An installed subtitle provider may also receive
the filename, size and video hash supplied by a stream provider.

## Playback

Use ⌘O to open a local file or ⌘L to paste a direct HTTPS media link.
AVKit provides transport controls, full screen and picture in picture.
Available containers, codecs, hardware acceleration and HDR depend on
macOS and the Mac's hardware. H.264 MP4 is a useful starting point.
An HTTPS HLS playlist also needs compatible tracks and accessible segments.

Use the player window's **Subtitles off** menu to select a provider track
or **Open subtitle file** for a UTF-8 `.srt` or `.vtt` sidecar up to 2 MiB.
External text is rendered in the player overlay. Rich formatting, subtitle
archives and sidecar overlays in picture in picture are unsupported.

Direct playback skips streams that require custom proxy headers. External
HTTPS destinations open in your browser only after confirmation. Torrent,
IPFS, archive, legacy JSON-RPC, DRM and insecure HTTP transports are outside
the initial release. When a provider has no compatible source, try another
provider or open a supported file.

## Local data

The app saves public presets and addon names and hosts in preferences.
It stores custom manifest links in macOS Keychain. Removing an addon
deletes its saved link. Ad-hoc builds can trigger Keychain prompts after
upgrades. Keep a separate copy of the provider's setup instructions.

Bloodio maintains an in-memory poster cache. It sends no player events or
library updates to addons. Cinemeta can redirect public catalog pages to
`cinemeta-catalogs.strem.io` and small posters to `live.metahub.space`.
These hosts can see your IP address and the requested page or poster.
macOS, the browser, providers and media hosts
have their own network and history policies. Never share configured links
or media addresses in screenshots or diagnostics.
