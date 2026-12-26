# Roadmap

## 0.1.0-alpha.1 · First native build

- [x] Independent public repository, MIT license and contribution policy.
- [x] Blood core and native macOS interface.
- [x] Original identity, app icon and installer artwork.
- [x] Separate Apple Silicon and Intel builds, tests and packaging.
- [x] Reproducible measurements, checksums and a validated prerelease.

## 0.1.0 · Stable catalog browsing

[Milestone 2](https://github.com/idsib/bloodio/milestone/2) tracks
[the Cinemeta regression](https://github.com/idsib/bloodio/issues/13).

- [x] Use Blood for manifest validation, catalog filters, page decoding and next offsets.
- [x] Follow verified public catalog and poster redirects while protecting configured links.
- [x] Test live movies, series, search, scrolling, retry and empty results in AppKit.
- [x] Require live provider checks before packaging both native installers.

## Streaming and reliability

- [x] Addon installation and removal, catalogs, search, metadata and episodes.
- [x] Stream selection, native playback, subtitles and error recovery.
- [x] Compare [Intel launches](Benchmarks/README.md) with Stremio and report WebKit helpers separately.
- [ ] Measure browsing and playback with matching catalogs and media on both CPUs.
- [ ] Expand compatibility using tested addons; track unsupported sources explicitly.

## Handoff

- Base short-lived work on `main` and tag validated releases there.
  [Milestone 1](https://github.com/idsib/bloodio/milestone/1) covers the first prerelease.
- Compiler bootstrap, artwork, addon engine and native app landed through
  PRs #6–#10. The Intel compiler needs its own sealed `std-store`; see the
  [compiler guide](docs/adr/001-blood.md) before rebuilding.
- `Benchmarks/` holds the paired launch harness, Intel measurements, raw JSON
  and limitations. Measure on Apple Silicon hardware before making claims
  about arm64 performance; the hosted arm64 job validates each installer.
- The apps and libraries are ad-hoc signed. Their disk images are
  unsigned. Developer ID signing and notarization require credentials on
  a trusted build host; see [the release guide](docs/releasing.md).
