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
links and Trakt sessions in Keychain, Windows Credential Manager or a
Secret Service keyring. It remembers remote subtitle choices by fingerprint.
All profiles share the operating system user's permissions. Local settings,
library and history are readable by that user. See [data locations](docs/usage.md#your-data).

Install a trusted, up-to-date mpv. It receives the selected address over
local IPC and manages its own media requests and redirects. Keep curl and
mpv TLS verification enabled. Use a trusted streaming server: applying its
settings changes the remote service. No server is included.

Verify downloads against the published SHA-256 checksums. The updater
relies on GitHub's release metadata and leaves installation to you. Current
Mac builds use ad-hoc signatures without notarization. Windows builds and
disk images are unsigned. Checksums cannot establish publisher identity.
Review the [upstream security policy](https://github.com/anomalyco/blood/blob/dev/.github/SECURITY.md)
before changing the toolchain. Keep signing credentials out of pull requests.
