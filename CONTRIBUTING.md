# Contributing

Start with an issue describing the observable behavior, affected macOS version
and CPU. Remove keys, configured URLs and viewing history from examples.
Use [private reporting](SECURITY.md) for security issues.

## Branches

| Branch | Scope and destination |
| --- | --- |
| `main` | Stable, validated release history. Tag releases here. |
| `feature/*` | One capability, based on `main`. |
| `fix/*` | Regression and its test. |
| `perf/*` | Measurement or optimization with reproducible evidence. |
| `docs/*` | Documentation and editorial work. |
| `release/*` | Prepare a version from `main`, validate both installers and merge to `main`. |

Target `main` or the active release branch. Delete a short-lived branch
only after confirming its commits reached `main`.

Name branches after their purpose. Describe the branch scope, related issue,
tests, results and any limitations in the pull request. Use Conventional
Commits such as `fix(addons): preserve configured manifest paths`, with a
body explaining why the change is necessary and how it works. Keep commits
independently reviewable. Follow Semantic Versioning and update the
[changelog](CHANGELOG.md). Preserve upstream notices and asset licenses.

Before submitting, run the checks relevant to your changes. Attach a
screenshot for UI changes and paired measurements for performance claims.
Do not submit media, private addon configuration or personal information.

## Local checks

On macOS 15+ install Xcode Command Line Tools and follow
[the compiler guide](docs/adr/001-blood.md). Run `blood pkg fetch` in `Core/`
to verify the locked packages before your first `blood test`. Run `bash scripts/test.sh`
for Blood checks, release-mode tests, a generated C header, and native
Swift integration tests against offline URL fixtures. `bash scripts/test.sh --live`
also sends fixed public queries to Cinemeta, Anime Kitsu, OpenSubtitles and Stremio's
static example addon. It checks live movie and series pages, metadata,
poster images, search, pagination, retry and native rendering. It retrieves
stream descriptors and parses a public Big Buck Bunny subtitle without playing remote media. The offline suite
generates a short silent H.264 clip, checks playback and exercises AppKit
with synthetic provider responses and isolated preferences. It also serves
generated HLS fragments and WebVTT on loopback, switches two silent AAC
tracks and verifies sidecars after seeking. Add `--fullscreen` for actual
full-screen transitions and `--mpv` to decode a generated clip in the
detected mpv installation. Run in a
logged-in macOS session. `bash scripts/test.sh --screenshots` also captures
the fresh welcome window and Player settings in `.build/`. With `--live --screenshots`
the test also captures `.build/movie.png` and `.build/series.png` locally.
Keep provider artwork out of commits.

After building the tests, `bash scripts/benchmark.sh` writes resource
samples as JSON lines. It contacts Cinemeta. See the
[benchmark notes](Benchmarks/README.md) for what the samples cover.

Run `bash scripts/app.sh` for an optimized application. After the tests
pass, `bash scripts/app.sh --tested-core` can reuse the tested library and
its generated header from the same checkout. The app is in
`.build/$(uname -m)/Bloodio.app`. The build verifies the bundle signature,
both Mach-O architectures against the host, artwork and launch.

Use `xcrun swift-format format --in-place --recursive Sources Tests Benchmarks`
for Swift. See [branding](docs/branding.md) for export and artwork checks.

Run `bash scripts/package.sh` for the tests, app, verified DMG and standalone ZIP
in `dist/`. Add `--live` for release validation. See [releasing](docs/releasing.md)
for signing and validation.
