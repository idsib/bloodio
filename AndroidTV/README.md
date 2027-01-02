# Bloodio TV

The dedicated Android TV app uses native Android views and platform video
decoding on Android TV 6 or later. It shares Bloodio's branding, built-in
catalog and public artwork routes. It has no WebView or bundled media runtime.

## Profiles

Choose a profile on launch or use **Add profile** to create up to five
local profiles. The first profile retains the original TV watchlist.
Select the top-right avatar to switch profiles or rename the active one.
Switching profiles clears the search and session add-on. Profiles share
this device and have no PIN protection.

## Remote

- Left and Right move through posters. Up returns to the tabs. Down restores
  the selected poster. OK opens details, including **Add to my list**.
- The centered magnifying glass opens **Search** using the most recently selected Movies or Series catalog.
  **My list** keeps up to 100 titles per profile.
- **Open** accepts a local video through an installed system file picker,
  a direct HTTPS video, or an HTTPS streaming add-on manifest for this
  session. Only use trusted providers and media you have permission to play.
- Select **Play** or choose a series episode to request streams. Without a
  provider, select **Open → Streaming add-on** and then choose the title again.
  The provider receives the selected title or episode ID. The catalog
  receives submitted queries. Add-on addresses stay in memory.
- During playback, OK toggles pause, Left and Right seek ten seconds and
  Back returns to the shelf.

This first TV build supports direct HTTPS sources compatible with the
device decoder. Peer playback, desktop profiles, subtitle generation,
advanced track controls and desktop library sync are unavailable on TV.
A file picker may be absent on some TV images.

## Local build and verification

Set JAVA_HOME to JDK 17 and ANDROID_HOME to an SDK with Android platform
35 revision 2 and Build Tools 35.0.0. The build uses bash, Python 3 and
zip. From the repository root run

```sh
bash AndroidTV/build.sh
adb install -r dist/Bloodio-TV.apk
```

The APK uses a local debug identity under .build/tv. The build verifies its
signature, alignment and Leanback launcher. Keep the local identity for
in-place updates. No release credentials are used.

For the instrumentation test set ANDROID_SERIAL to a dedicated TV emulator
and FFMPEG to an FFmpeg executable with libx264. Run
`bash AndroidTV/test.sh`. The test needs live access to the default catalog
and places a generated silent clip only in its separate test APK.

Verified on an Android TV API 28 x86 emulator, two virtual cores, 1536 MiB
RAM and software graphics, at 1280 × 720 and 1920 × 1080. The test covers
profile selection, centered search, poster paging, focus restoration, details, play, pause, seeking and Back.
Physical TV decoder support and third-party providers were not tested.
