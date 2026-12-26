# Roadmap

## 0.1.0-alpha.1 · First native build

- [x] Independent public repository, MIT license and contribution policy.
- [x] Blood core and native macOS interface.
- [x] Original identity, app icon and installer artwork.
- [ ] Separate Apple Silicon and Intel builds, tests and packaging.
- [ ] Reproducible measurements, checksums and a validated prerelease.

## Streaming and reliability

- [x] Addon installation and removal, catalogs, search, metadata and episodes.
- [x] Stream selection, native playback, subtitles and error recovery.
- [ ] Compare against Stremio using matched inputs and account for helper processes.
- [ ] Expand compatibility using tested addons; track unsupported sources explicitly.

## Handoff

- Integration branch: `develop`. The first prerelease is tracked in
  [milestone 1](https://github.com/idsib/bloodio/milestone/1).
- Work in progress: [compiler #6](https://github.com/idsib/bloodio/pull/6),
  [artwork #7](https://github.com/idsib/bloodio/pull/7),
  [addon engine #8](https://github.com/idsib/bloodio/pull/8) and `feature/native-app`.
- The Intel compiler needs its own sealed `std-store`. See the
  [compiler guide](docs/adr/001-blood.md) before rebuilding. The Intel Mac
  passed local H.264 playback, live provider requests and launch from a
  mounted disk image. The arm64 seed passed the core and protocol tests.
- Next: verify the native app and disk image on both CPU families, record
  benchmark results, review release notes, then merge through `release/*`.
  Publish only artifacts from the validated tree, with SHA-256 checksums.
  No Developer ID identity is available on the current Intel build host.
