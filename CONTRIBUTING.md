# Contributing

Start with an issue describing the observable behavior, operating system version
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
| `release/*` | Prepare a version from `main`, validate the native packages and merge to `main`. |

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

Follow [the compiler guide](docs/adr/001-blood.md) for your platform.
Use Bash from the repository root, including Git Bash on Windows.

```sh
bash scripts/core.sh
bash scripts/test.sh --player-check
```

The first command verifies both package locks and builds the artwork and
optimized app in `.build/desktop`. The second also checks and lints Blood,
runs release-mode tests and captures native Home, profile and player
screens in `.build/`. Use a desktop session with the platform renderer
available. On macOS, a separate fixture checks migration in a temporary home.

- `--player-check` requires mpv. It uses a generated silent WAV and SRT
  to verify IPC, pause, seek, subtitle loading and end-of-file handling.
- `--vault-check` writes, reads, changes and deletes an isolated test
  credential in the operating system's credential store.
- `--live` contacts Cinemeta, Anime Kitsu, OpenSubtitles and a fixed public
  GitHub fixture for browsing, search, pagination, metadata and byte ranges.

For focused work, run `blood test -k 'test name'` in `Core/` with the
matching compiler and native environment. Keep provider art, user profiles
and credentials out of commits. Use `--snapshot FILE profiles` on the built
executable for the synthetic avatar picker. See [branding](docs/branding.md).

`bash scripts/package.sh --player-check --live` runs checks and creates
the native installer and archive in `dist/`. See [releasing](docs/releasing.md)
for platform verification and signing. The [benchmarks](Benchmarks/README.md)
are historical measurements from earlier Mac releases.
