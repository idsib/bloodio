<p align="center">
  <img src="assets/branding/logo.png" width="560" alt="Bloodio — a bitten cherry with one drop of juice beside the lowercase wordmark">
</p>

**Bloodio** brings native streaming to macOS on Apple Silicon and Intel.
Its [Blood](https://blood-lang.org/) core handles addon requests, catalogs,
episode selection, streams, seeking and subtitles. AppKit and AVKit provide
the interface and hardware-assisted playback of supported web streams and files.

Bloodio is an independent open-source client for the
[Stremio addon protocol](https://github.com/Stremio/stremio-addon-sdk/blob/master/docs/protocol.md).
It is unaffiliated with Stremio or Anomaly. Users supply their own lawful sources.

**macOS 15 or later** · Apple Silicon and Intel · [Roadmap](ROADMAP.md) · [Build from source](CONTRIBUTING.md)

## Download

Choose `arm64` for Apple Silicon or `x86_64` for Intel on the
[0.1.0 release page](https://github.com/idsib/bloodio/releases/tag/v0.1.0).
Verify your download against `SHA256SUMS` before opening the disk image.
Drag **Bloodio** to **Applications**.

The app and its Blood library are ad-hoc signed. The disk images are
unsigned. This release has no Developer ID signature or Apple notarization,
so Gatekeeper may block it.

## Get started

- Choose **Browse Cinemeta** for movies and series. Switch between Popular,
  New and Featured, use **Load more** to continue, or press ⌘F to search.
  Select a season and episode to see the available sources. Cinemeta supplies
  metadata; a compatible stream addon supplies playback.
- Use **Addons** (⌘,) to install OpenSubtitles or paste a trusted HTTPS
  or `stremio://` manifest link. Each provider sees the requests sent to it.
- **Open File** (⌘O) and **Open URL** (⌘L) play compatible local media or
  direct HTTPS streams, including HLS, without a catalog or account.
- Use Space to pause, ←/→ to seek ten seconds and ⌃⌘F for full screen.
  Choose an audio track or subtitles in the player. **Player…** lets you
  make an installed [mpv](https://mpv.io/) your default.

[Using Bloodio](docs/usage.md) covers search, episodes, playback, subtitles,
privacy and unsupported transports. [Report an issue](https://github.com/idsib/bloodio/issues)
without sharing personal links or viewing history.

The [visual identity](docs/branding.md) pairs an original cherry with a
wide lowercase wordmark set in [Anton](docs/licenses/Anton.OFL). The
transparent logo, app accents and installer share the same red, `#DC1F3A`.
See the [welcome screen](docs/screenshots/welcome.png) and
[resource measurements](Benchmarks/README.md).

## License

[MIT](LICENSE). See [third-party notices](docs/licenses/) for Blood, Anton
and the Stremio Core protocol reference.
