# Security

Report vulnerabilities privately through
[GitHub security advisories](https://github.com/idsib/bloodio/security/advisories/new).
Provide the version, operating system, architecture, expected behavior and a
minimal reproduction with synthetic data. Omit tokens and media URLs.
The newest published version receives fixes. Prereleases are experimental.

Only install addons you trust. Providers can see your IP address and any
queries, content identifiers or media requests sent to them. Subtitle
providers may receive a stream filename, byte count and movie hash. Disable
**Find Subtitles** to skip discovery. Bloodio stores configured manifest
links, provider keys, Trakt sessions and profile-specific debrid keys in Keychain, Windows Credential Manager or a
Secret Service keyring. It remembers remote subtitle choices by fingerprint.
All profiles share the operating system user's permissions. Local settings,
library and history are readable by that user. See [data locations](docs/usage.md#your-data).
Bloodio stores up to 12 submitted searches per profile when history is enabled.
Suggestions use recent searches and loaded titles locally. After a 240 ms
pause, Bloodio may send the typed query (at least three UTF-8 bytes) to
installed Cinemeta and Anime Kitsu catalogs. Submitting searches all installed
searchable catalogs.

Cinemeta and Anime Kitsu are enabled by default and can receive catalog
queries. AniZip receives anime identifiers when you open matching titles.
Remove catalogs or disable AniZip in Settings → Integrations → Providers.
Other metadata services receive title identifiers when configured and enabled.
RPDB receives the IMDb IDs of visible posters. These settings apply to all
profiles. TheTVDB login and bearer requests are restricted to its HTTPS
API and cannot redirect. API keys and configured manifest URLs are excluded
from the public Cinemeta disk cache. Clear the clipboard after pasting a key.

Optional IntroDB downloads the same public timing list for every show.
Matching stays local. Optional local transcription launches FFmpeg and
whisper-cli from standard Homebrew paths. Only enable it with trusted tools
and model files. The local filename can be visible in FFmpeg process arguments.
Temporary audio and generated subtitles stay in the private player session.

Playback uses embedded libmpv with TLS verification enabled and a fixed
option set. Only validated HTTPS `.m3u8` paths enable nested HLS requests.
Their playlists can contact other HTTPS hosts. Local files, ordinary
streams and peer sources keep reference loading disabled.
The macOS and Windows packages bundle libmpv; Linux uses the
distribution `libmpv2`. Keep the operating system and package sources up to
date.

Use peer playback only for authorized content. Selecting a torrent or
choosing **Play** starts a
bundled helper that contacts peers and trackers, exposing your IP address
and the torrent hash. **Server** shares the torrent selection with your
streaming server. Applying server settings also affects its other clients.
Choosing a debrid service can add a transfer to that account. Provider-only
instructions require the named service. API keys pass to the helper through
stdin. Clear your clipboard after saving a key.

The helper serves a selected stream over a random loopback path. It checks
provider redirects and drops custom request headers on host changes.
For direct files, supported addon headers are limited to `User-Agent`,
`Referer` and `Origin`. The helper rejects private media destinations.

Verify downloads against the published SHA-256 checksums. The updater
relies on GitHub's release metadata and leaves installation to you. Current
Mac builds use ad-hoc signatures without notarization. Windows builds and
disk images are unsigned. Checksums cannot establish publisher identity.
Review the [upstream security policy](https://github.com/anomalyco/blood/blob/dev/.github/SECURITY.md)
before changing the toolchain. Keep signing credentials out of pull requests.
