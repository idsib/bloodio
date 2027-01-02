<p align="center">
  <img src="assets/branding/logo.png" width="560" alt="Bloodio — a red cherry with a play cutout and a falling drop">
</p>

**Bloodio** is a native media client for macOS, Windows and Linux. Browse
movies, series and anime, keep a separate library for each profile, and
play your files or HTTPS streams in an embedded [libmpv](https://mpv.io/installation/)
window. Compatible Stremio addons can supply authorized streams. The
[desktop player](docs/usage.md#find-something-to-play) also supports
one-click peer playback locally, through your server or via a debrid account.

[Android previews](Android/README.md) share Blood UI and Plasma on arm64
phones, tablets, Android TV and Google TV. Use the mobile or TV debug APK
for local testing. The [older TV prototype](AndroidTV/README.md) is separate.

The desktop application is written in [Blood](https://blood-lang.org/).
[BloodHeroUI](https://github.com/Porabuild/BloodHeroUI) supplies controls and
themes. [BloodUI](https://github.com/Mail-0/BloodUI) renders the original
artwork at build time.

## Download [Bloodio 5.0.0](https://github.com/idsib/bloodio/releases/tag/v5.0.0)

| Platform | Installer | Archive |
| --- | --- | --- |
| macOS 15+ · Apple Silicon | [DMG](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-macOS-arm64.dmg) | [ZIP](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-macOS-arm64.zip) |
| macOS 15+ · Intel | [DMG](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-macOS-x86_64.dmg) | [ZIP](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-macOS-x86_64.zip) |
| Windows x64 · experimental | [Setup](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Windows-x86_64-Setup.exe) | [ZIP](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Windows-x86_64.zip) |
| Linux x86_64 · Ubuntu 24.04 | [DEB](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Linux-x86_64.deb) | [tar.gz](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Linux-x86_64.tar.gz) |
| Linux arm64 · Ubuntu 24.04 | [DEB](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Linux-arm64.deb) | [tar.gz](https://github.com/idsib/bloodio/releases/download/v5.0.0/Bloodio-Linux-arm64.tar.gz) |

Choose one file and compare its SHA-256 with
[SHA256SUMS](https://github.com/idsib/bloodio/releases/download/v5.0.0/SHA256SUMS).
The Mac apps are ad-hoc signed and unnotarized. The disk images and Windows
builds are unsigned. Gatekeeper or SmartScreen may block them.

Playback uses libmpv inside Bloodio. macOS and Windows packages include the
runtime; the Linux DEB requests `libmpv2`. See
[installation and upgrades](docs/usage.md#installation) for details and the
0.2.0 Mac library import.

## Get started

1. Browse Cinemeta and Anime Kitsu on Home, or open a local file or direct
   HTTPS URL. Both catalogs are enabled by default. You supply a compatible,
   lawful playback source.
2. In **Addons**, install a trusted stream provider. Add **OpenSubtitles**
   for subtitle discovery. Choose a language under **Settings → Player**.
3. Open a title, choose an episode if applicable, then select **Play**.
   Video plays in the Bloodio window with custom controls, source switching,
   track selection, subtitle sync and styling, intro/credits skipping and
   next-episode autoplay.
4. Choose **Manage Profiles** to create separate libraries. Pick one of six
   red squirrels or six new cherry-themed foxes.

![Bloodio profile editor with twelve avatars](docs/screenshots/profiles.png)

[User guide](docs/usage.md) · [Changelog](CHANGELOG.md) ·
[Build from source](CONTRIBUTING.md) · [Architecture](ARCHITECTURE.md) ·
[Roadmap](ROADMAP.md) · [Security](SECURITY.md)

Bloodio is an independent implementation of the
[Stremio addon protocol](https://github.com/Stremio/stremio-addon-sdk/blob/master/docs/protocol.md).
It is unaffiliated with Stremio or Anomaly. See the [MIT license](LICENSE),
[third-party notices](docs/licenses/) and [visual identity](docs/branding.md).
See the [libmpv sources and build details](docs/licenses/libmpv.NOTICE)
and [LGPL license](docs/licenses/libmpv.LICENSE) for the bundled player.
Bloodio adapts the overlay scheduler and deferred player observations from
[blood-mp](https://github.com/abeb021/blood-mp/tree/08d24bdcb4bc8a3198e5d5d892e4c266d68c34e1)
under its [MIT license](docs/licenses/blood-mp.LICENSE).
