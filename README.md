<p align="center">
  <img src="assets/branding/logo.png" width="560" alt="Bloodio — a bitten cherry with one drop of juice beside the lowercase wordmark">
</p>

**Bloodio** brings native streaming to macOS on Apple Silicon and Intel. Built with
[Blood](https://github.com/anomalyco/blood) and Apple's system frameworks.

Bloodio is an independent open-source client for the
[Stremio addon protocol](https://github.com/Stremio/stremio-addon-sdk/blob/master/docs/protocol.md).
It is unaffiliated with Stremio or Anomaly. Users supply their own lawful sources.

**macOS 15 or later** · Apple Silicon and Intel · [Roadmap](ROADMAP.md) · [Build from source](CONTRIBUTING.md)

## Download

Choose `arm64` for Apple Silicon or `x86_64` for Intel on the
[0.1.0-alpha.1 release page](https://github.com/idsib/bloodio/releases/tag/v0.1.0-alpha.1).
Verify your download against `SHA256SUMS` before opening the disk image.
Drag **Bloodio** to **Applications**.

The app and its Blood library are ad-hoc signed. The disk images are
unsigned. This alpha has no Developer ID signature or Apple notarization,
so Gatekeeper may block it.

## Get started

- Choose **Browse Cinemeta** to install a catalog for movies and series.
  Supply a compatible stream addon to play a title from a catalog.
- Use **Addons** (⌘,) to install OpenSubtitles or paste a trusted HTTPS
  or `stremio://` manifest link. Each provider sees the requests sent to it.
- **Open File** (⌘O) and **Open URL** (⌘L) play compatible local media or
  direct HTTPS streams without requiring a catalog or account.

[Using Bloodio](docs/usage.md) covers search, episodes, playback, subtitles,
privacy and unsupported transports. [Report an issue](https://github.com/idsib/bloodio/issues)
without sharing personal links or viewing history.

The [visual identity](docs/branding.md) pairs an original cherry with a
wide lowercase wordmark set in [Anton](docs/licenses/Anton.OFL).

## License

[MIT](LICENSE). See [third-party notices](docs/licenses/) for Blood, Anton
and the Stremio Core protocol reference.
