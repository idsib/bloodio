# Releasing Bloodio

1. Set the version in `Core/network.blood`, `Core/package.blood`,
   `Resources/Info.plist`, `scripts/windows/Bloodio.iss` and
   `scripts/linux/package.sh`. Increment the bundle build. Update the
   changelog, downloads, screenshots, [user guide](usage.md) and
   [benchmarks](../Benchmarks/README.md).
2. Follow [the compiler guide](adr/001-blood.md). Run
   `bash scripts/package.sh --player-check --live` and test the credential
   backend with `--vault-check` in an unlocked session. Never use real
   account secrets or viewing history for fixtures. Include
   `docs/licenses/libmpv.LICENSE` and `docs/licenses/libmpv.NOTICE` and
   check the source links when updating the runtime.
3. Open a PR to `main`. The [package workflow](../.github/workflows/package.yml)
   and [native jobs](../.github/workflows/native.yml) validate the pinned
   runtime preparation, optimized tests, rendering, embedded libmpv playback,
   benchmarks and two distribution formats per target. Review failures
   before merging. Confirm the final `main` commit and download its five
   `Bloodio-*` artifacts and five `measurements-*` benchmark artifacts.
   Exclude the compiler artifact.

| Target | Verification |
| --- | --- |
| macOS arm64 and x86_64 | Check the CPU, deployment target, resources and signature. Mount the DMG read-only, verify the Finder layout, extract the ZIP separately and launch both copies. |
| Linux x86_64 and arm64 | Extract tar.gz and DEB independently. Open native X11 windows and render Vulkan snapshots with the packaged shared library. |
| Windows x86_64 | Extract the ZIP and install Setup into a temporary directory. Render with Direct3D WARP and run the embedded playback check in both copies, then verify uninstallation. |

The Mac jobs build the pinned libmpv 0.42.0 dylib from upstream source with
pinned MPVKit codec archives and verify it inside the app bundle. Windows
downloads the pinned upstream LGPL libmpv 0.42.0 archive; Linux installs
`libmpv-dev` and requires `libmpv2` at runtime. macOS uses SF Pro; Windows
and Linux bundle pinned Inter 4.1 fonts. The packages do not require a
separately installed mpv on macOS or Windows.
Intel waits for the Apple Silicon job to build its compiler. If GitHub
cannot assign a macOS 15 runner, rerun the affected job and its dependents.
Retries use macOS 26 runners with the same macOS 15 deployment target.
On a matching Mac, repeat a trusted image's launch and layout checks with
`.build/packaging/bin/python scripts/dmg.py --verify "dist/Bloodio-macOS-$(uname -m).dmg"`.

## Signing

Hosted build jobs have read-only repository permissions and no signing
secrets. The Mac app is ad-hoc signed. The DMGs and Windows packages are
unsigned. Disclose the lack of Apple notarization and publisher signatures.
For Developer ID distribution, set `BLOODIO_IDENTITY` and
`BLOODIO_NOTARY_PROFILE` privately on a trusted Mac. Verify the signed app,
the accepted notarization and stapled DMG on each architecture. Regenerate
checksums after signing. Never mix revisions or signing modes.

## Publish

Each artifact contains two packages and `SHA256-<target>.txt`. Put them
in a fresh directory, check the exact ten filenames against the README,
then run:

```sh
LC_ALL=C sort -k2 SHA256-*.txt > SHA256SUMS
test "$(wc -l < SHA256SUMS)" -eq 10
shasum -a 256 RELEASE-NOTES.md >> SHA256SUMS
shasum -a 256 -c SHA256SUMS
```

Tag the tested `main` commit with an annotated `vX.Y.Z` tag. Attach the
ten packages, `RELEASE-NOTES.md` and `SHA256SUMS` to a draft with English release notes,
installation, migration, signing and verification details. Compare the
GitHub asset sizes and SHA-256 digests with local files. The updater
requires the exact DMG, Windows ZIP and Linux tar.gz names in
`Core/updates.blood`. Publish only after all assets pass. Verify the
public downloads and latest-release metadata, and preserve earlier tags.
Delete a branch only after confirming its commits have reached `main`.
