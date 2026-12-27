<p align="center">
  <img src="assets/branding/logo.png" width="560" alt="Bloodio — a bitten cherry with one drop of juice beside the lowercase wordmark">
</p>

**Bloodio** brings native streaming to macOS on Apple Silicon and Intel.
Its [Blood](https://blood-lang.org/) core handles catalogs, library ordering,
episode selection, stream requests, seeking and subtitle files.
[BloodHeroUI](https://github.com/Porabuild/BloodHeroUI) supplies the components,
themes and icons for the native AppKit interface. AVKit plays compatible files
and web streams with hardware acceleration where available.

Bloodio is an independent open-source client for the
[Stremio addon protocol](https://github.com/Stremio/stremio-addon-sdk/blob/master/docs/protocol.md).
It is unaffiliated with Stremio or Anomaly. Users supply their own lawful sources.

**macOS 15 or later** · Apple Silicon and Intel · [Roadmap](ROADMAP.md) · [Build from source](CONTRIBUTING.md)

## Download

**[Bloodio 0.2.0](https://github.com/idsib/bloodio/releases/tag/v0.2.0)** · macOS 15+

| Mac | Disk image | Standalone app |
| --- | --- | --- |
| Apple Silicon (arm64) | [DMG](https://github.com/idsib/bloodio/releases/download/v0.2.0/Bloodio-macOS-arm64.dmg) | [ZIP](https://github.com/idsib/bloodio/releases/download/v0.2.0/Bloodio-macOS-arm64.zip) |
| Intel (x86_64) | [DMG](https://github.com/idsib/bloodio/releases/download/v0.2.0/Bloodio-macOS-x86_64.dmg) | [ZIP](https://github.com/idsib/bloodio/releases/download/v0.2.0/Bloodio-macOS-x86_64.zip) |

Choose one file. Compare `shasum -a 256` for your download with
[SHA256SUMS](https://github.com/idsib/bloodio/releases/download/v0.2.0/SHA256SUMS).
Open the disk image or unzip the archive and drag **Bloodio** to **Applications**.
Each app includes its compiled Blood library, artwork and licenses.

The app and its Blood library are ad-hoc signed. The disk images are
unsigned. This release has no Developer ID signature or Apple notarization,
so Gatekeeper may block it.

## Get started

- **Home** (⌘1) brings together Continue Watching, local recommendations
  and catalog previews. Choose **Browse Cinemeta** to get started.
- **Discover** (⌘2) offers movies, series and anime. Choose Popular, New or
  Featured, filter the catalog or press ⌘F to search. Select a season and
  episode for its sources. Cinemeta supplies metadata. Playback requires a
  compatible source.
- **Library** (⌘3) keeps saved titles, progress and watched status in the
  active profile. Sort by last watched, title or play count.
- **Addons** (⌘4) installs Cinemeta, Anime Kitsu, OpenSubtitles and trusted
  HTTPS or `stremio://` manifests. Providers see the requests sent to them.
- **Settings** (⌘5 or ⌘,) saves your appearance, profile, language and playback
  choices. Select a preferred subtitle language under **Player** for
  automatic captions. You can also import your Trakt watchlist.
- **Open File** (⌘O) and **Open URL** (⌘L) play compatible local media or
  direct HTTPS streams, including HLS, without a catalog or account.
- Use Space to pause, ←/→ to seek ten seconds and ⌃⌘F for full screen.
  Manual audio and subtitle choices take priority in the built-in player.
  **Default Player…** lets you use an installed [mpv](https://mpv.io/).

[Using Bloodio](docs/usage.md) covers search, episodes, playback, subtitles,
privacy and unsupported transports. [Report an issue](https://github.com/idsib/bloodio/issues)
without sharing personal links or viewing history.

The [visual identity](docs/branding.md) pairs an original cherry with a
wide lowercase wordmark set in [Anton](docs/licenses/Anton.OFL). The
transparent logo, app accents and installer share the same red, `#DC1F3A`.
See the [welcome screen](docs/screenshots/welcome.png), [player preferences](docs/screenshots/player-settings.png) and
[resource measurements](Benchmarks/README.md).

## License

[MIT](LICENSE). See [third-party notices](docs/licenses/) for Blood,
BloodHeroUI, Lucide, Anton and Stremio Core. The
[architecture notes](ARCHITECTURE.md) describe the subtitle behavior reference.
