# Contributing

Start with an issue describing the observable behavior, affected macOS version
and CPU. Remove keys, configured URLs and viewing history from examples.
Use [private reporting](SECURITY.md) for security issues.

## Branches

| Branch | Scope and destination |
| --- | --- |
| `main` | Stable, validated release history. Tag releases here. |
| `develop` | Integration branch for the next milestone. |
| `feature/*` | One capability, based on and merged to `develop`. |
| `fix/*` | Regression and its test; target `develop`, or the affected release branch. |
| `perf/*` | Measurement or optimization with reproducible evidence, targeting `develop`. |
| `docs/*` | Documentation and editorial work targeting `develop`. |
| `release/*` | Freeze a version from `develop`, validate and merge to `main`, then synchronize `develop`. |

Name branches after their purpose. Describe the branch scope, related issue,
tests, results and any limitations in the pull request. Use Conventional
Commits such as `fix(addons): preserve configured manifest paths`, with a
body explaining why the change is necessary and how it works. Keep commits
independently reviewable. Follow Semantic Versioning and update the
[changelog](CHANGELOG.md). Preserve upstream notices and asset licenses.

Before submitting, run the checks relevant to your changes. Attach a
screenshot for UI changes and paired measurements for performance claims.
Do not submit media, private addon configuration or personal information.
