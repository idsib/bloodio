# Security

Report vulnerabilities privately through
[GitHub security advisories](https://github.com/idsib/bloodio/security/advisories/new).
Provide the version, macOS build, architecture, expected behavior and a
minimal reproduction with synthetic data. Omit tokens and media URLs.
The newest published version receives fixes. Prereleases are experimental.

Only install addons you trust. Providers can see your IP address and any
queries, content identifiers or media requests sent to them. Never put
secrets in a bug report. A checksum can detect a damaged download; check
the release notes for Developer ID and notarization status separately.

Builds must keep Apple's system TLS verification enabled. Blood's own TLS
implementation is pre-alpha. Review the [upstream security policy](https://github.com/anomalyco/blood/blob/dev/.github/SECURITY.md)
before changing the toolchain. Restrict signing credentials to reviewed
release jobs and never pass them to pull request builds.
