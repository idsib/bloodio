# Releasing Bloodio

## Build and test

Use a logged-in macOS 15+ session and Xcode command line tools. Install a
[native Blood compiler](adr/001-blood.md) and run `bash scripts/package.sh --live`.
The script checks Blood and the generated ABI, tests the native windows and
playback, verifies live Cinemeta browsing, builds the app and creates
`dist/Bloodio-macOS-$(uname -m).dmg` and a matching `.zip` app archive.
The archive is extracted independently. Both copies must pass the same
bundle checks and launch from outside the checkout. Repeat provider failures after
diagnosing the cause. A release needs successful live tests on both CPUs.
Each native job also records `workload-<arch>.jsonl` for the live catalog
and generated 1080p playback test. Keep these separate from the DMG assets.
Use `bash scripts/package.sh --live --mpv --fullscreen` on a Mac with mpv
and a desktop session to exercise external playback and full-screen transitions.
The two pinned Python wheels are build tools for the Finder layout only.

The image is compressed, mounted read-only and checked for the Applications
link, window layout, artwork, volume icon, license files, app signature and
CPU and deployment target of both binaries. The mounted executable must
load the native library and display its welcome window. To repeat the
mount test on the matching Mac, run:

```sh
.build/packaging/bin/python scripts/dmg.py --verify "dist/Bloodio-macOS-$(uname -m).dmg"
```

Only run that command on trusted builds: it launches the mounted app.

## Signing

By default the library and app have ad-hoc signatures. The disk image has
no Developer ID signature or notarization. Disclose this prominently with
the downloads. An ad-hoc signature checks integrity without establishing
the developer's identity. Gatekeeper can block downloaded builds.

For a Developer ID distribution, use a trusted Mac with a Developer ID
Application identity and a `notarytool` Keychain profile. Set
`BLOODIO_IDENTITY` and `BLOODIO_NOTARY_PROFILE` privately in that shell
before running the package script. The build signs the library and app
with hardened runtime and timestamps, signs the DMG, submits it to Apple
and requires acceptance and a valid stapled ticket. Repeat the mount and
Gatekeeper checks on each CPU after signing. Keep credentials and profile
details out of the repository, logs, pull requests and untrusted builds.

## Publish

1. Cut `release/<version>` from `main`. Review the changelog, version and
   build in `Resources/Info.plist`, user guide, screenshots, raw measurements
   and known limitations.
2. Open a PR to `main`. Development checks use
   the checksum-pinned Apple Silicon seed. The [installer workflow](../.github/workflows/package.yml)
   builds both compilers from the pinned revision. Each CPU uses one
   [native job](../.github/workflows/native.yml) for the compiler test,
   app tests, packaging and mounted launch. The Apple Silicon job stages
   the Intel compiler; the Intel job builds its own standard library.
   GitHub-hosted jobs use ad-hoc app signatures, have read-only repository
   permissions and never publish releases.
3. Merge only after both native jobs pass. Check the `main` run and its
   commit. Download the two `Bloodio-macOS-*` artifacts from that run.
   Each must contain one DMG, one ZIP and one two-line checksum file.
   In their common directory, combine `SHA256-arm64.txt` and
   `SHA256-x86_64.txt` into `SHA256SUMS` and verify `shasum -a 256 -c SHA256SUMS`.
   If signing locally, generate fresh checksums from the final stapled
   images after the same tests. Never mix revisions or signing modes.
4. Tag the tested `main` commit. Attach both images, both ZIPs and `SHA256SUMS` to a
   draft with the release notes, signing status, minimum OS, known gaps
   and verification instructions. Mark alpha builds as prereleases.
   Verify the uploaded files against the local hashes before publishing,
   then check the public downloads. Delete only merged release branches.
