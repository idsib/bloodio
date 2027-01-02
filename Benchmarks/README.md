# Bloodio benchmarks

The 0.4.0 embedded player is measured by `scripts/benchmark.py`; the
sections below preserve earlier 0.1.0–0.3.0 measurements under their own
versions and workloads.

## Sidebar and search edges · 2027-01-01

[Raw runs](edges-intel-2027-01-01.jsonl) from a MacBookPro15,2 with
i7-8559U, 8 logical CPUs, 16 GiB and macOS 15.8.5 x86_64. Alternated
pre-change and rebuilt bundles. Six runs per synthetic snapshot include
startup and PNG capture with /usr/bin/time -l. Three playback runs per
mode used scripts/benchmark.py on one silent 1080p24 testsrc2 H.264
clip for 120 uploads. Medians follow.

| Scene | CPU seconds before → after | Peak MiB before → after | System GPU busy |
|---|---|---|---|
| Carousel | 0.285 → 0.280 | 83.4 → 82.8 | Unmeasured |
| Scrolled shelves | 0.365 → 0.360 | 83.9 → 83.8 | Unmeasured |
| VideoToolbox copy | 2.304 → 2.316 | 149.4 → 144.1 | 40 → 41% |
| Software | 2.855 → 2.783 | 135.0 → 142.6 | 28 → 32% |

Short runs, coarse UI timing, background apps including an idle emulator,
uncontrolled thermals and system-wide GPU counters limit attribution.
These runs show mixed results and do not establish a general speedup.
Other architectures and sustained playback remain unmeasured.

## Compact player and bounded torrent reads · 2027-01-01

MacBookPro15,2, Intel Core i7-8559U, 8 logical CPUs, 16 GiB,
macOS 15.8.5, optimized x86_64. The previous round’s final measurements
are the baseline for this pass. [Raw runs](compact-intel-2027-01-01.jsonl)
are grouped by phase. Values below are medians.

| Workload | Before | After |
| --- | ---: | ---: |
| Seven seeks (ms) | 46.096 | 26.307 |
| Torrent payload received (MiB) | 1.875 | 0.828 |
| VideoToolbox CPU time (s) | 2.540 | 2.240 |
| VideoToolbox peak RSS (MiB) | 144.809 | 141.301 |
| VideoToolbox first upload (ms) | 171.523 | 176.021 |
| VideoToolbox median render and upload (ms) | 5.436 | 6.541 |
| VideoToolbox p95 render and upload (ms) | 6.880 | 7.994 |
| VideoToolbox 119 intervals (s) | 4.958 | 4.957 |
| VideoToolbox device GPU busy (%) | 39.200 | 42.100 |
| Software CPU time (s) | 3.170 | 2.744 |
| Software peak RSS (MiB) | 143.020 | 134.809 |
| Software first upload (ms) | 80.746 | 80.939 |
| Software median render and upload (ms) | 5.264 | 6.095 |
| Software p95 render and upload (ms) | 6.666 | 7.205 |
| Software 119 intervals (s) | 4.957 | 4.956 |
| Software device GPU busy (%) | 37.222 | 39.667 |

Each of five runs of `Peer/TestSeekRanges` uses a fresh loopback seeder
and a 24 MiB random file with 64 KiB pieces. Seven HTTP range reads
at 0, 20, 6, 16, 2, 23 and 0 MiB verify 64 KiB each. Times exclude
metadata setup. Payload includes speculative reads. This isolates reader
scheduling and does not measure internet swarm performance or demuxer latency.

Three pairs per phase used `scripts/benchmark.py`, automatic then software.
Each run uploads 120 frames from a synthetic silent 1080p24 H.264 clip.
CPU time and peak resident memory cover the app process. GPU utilization
is the median of per-run means of system-wide samples. Other applications,
thermals and power state were uncontrolled. Timing covers uploads, not
presentation or dropped frames. These runs exclude subtitle inference,
live streams, Apple Silicon and extended leak testing.

## Local playback and torrent seeks · 2027-01-01

MacBookPro15,2, Intel Core i7-8559U, 8 logical CPUs, 16 GiB,
macOS 15.8.5, optimized x86_64. The baseline includes the existing UI
changes before this performance pass. [Raw runs](native-intel-2027-01-01.jsonl)
are grouped by phase. Values below are medians.

| Workload | Before | After |
| --- | ---: | ---: |
| Seven seeks (ms) | 435.370 | 46.096 |
| Torrent payload received (MiB) | 17.094 | 1.875 |
| VideoToolbox CPU time (s) | 2.716 | 2.540 |
| VideoToolbox peak RSS (MiB) | 162.637 | 144.809 |
| VideoToolbox first upload (ms) | 219.448 | 171.523 |
| VideoToolbox median render and upload (ms) | 5.490 | 5.436 |
| VideoToolbox p95 render and upload (ms) | 8.428 | 6.880 |
| VideoToolbox 119 intervals (s) | 6.745 | 4.958 |
| VideoToolbox device GPU busy (%) | 45.462 | 39.200 |
| Software CPU time (s) | 3.281 | 3.170 |
| Software peak RSS (MiB) | 188.855 | 143.020 |
| Software first upload (ms) | 117.884 | 80.746 |
| Software median render and upload (ms) | 4.951 | 5.264 |
| Software p95 render and upload (ms) | 8.824 | 6.666 |
| Software 119 intervals (s) | 4.954 | 4.957 |
| Software device GPU busy (%) | 58.273 | 37.222 |

Each of five runs of `Peer/TestSeekRanges` uses a fresh loopback seeder
and a 24 MiB random file with 64 KiB pieces. Seven HTTP range reads
at 0, 20, 6, 16, 2, 23 and 0 MiB verify 64 KiB each. Times exclude
metadata setup. Payload includes speculative reads. This isolates reader
scheduling and does not measure internet swarm performance or demuxer latency.

Three pairs per phase used `scripts/benchmark.py`, automatic then software.
Each run uploads 120 frames from a synthetic silent 1080p24 H.264 clip.
CPU time and peak resident memory cover the app process. GPU utilization
is the median of per-run means of system-wide samples. Other applications,
thermals and power state were uncontrolled. Timing covers uploads, not
presentation or dropped frames. These runs exclude subtitle inference,
live streams, Apple Silicon and extended leak testing.

## 0.4.0 build 5 · Embedded libmpv playback (Intel)

Three local runs on 2026-12-29 on a MacBook Pro 15,2, Intel Core i7-8559U at
2.70 GHz, 16 GiB RAM, 8 logical CPUs, macOS 15.8.5, optimized x86_64 build.
Power state was not recorded. The harness generates a silent 24-second
1920 × 1080 H.264 `testsrc2` clip at 24 fps with the pinned
`imageio-ffmpeg` wheel and runs the optimized desktop executable with `--benchmark` and
`--benchmark-software`. The [raw Intel samples](player-intel-2026-12-29.jsonl)
contain three chronological pairs, each automatic then software. The first
two pairs are from earlier 0.4.0 builds. The table shows the last pair,
after the windowed video framing fix.

| Metric | Auto-copy (`hwdec=auto-copy`) | Software (`hwdec=no`) |
| --- | ---: | ---: |
| Decoder reported by mpv | `videotoolbox-copy` | `no` |
| First frame upload (µs) | 267,196 | 161,231 |
| Span for 119 upload intervals (µs) | 4,921,241 | 4,916,663 |
| Upload/loop median (µs) | 36,100 | 36,267 |
| Upload/loop p95 (µs) | 41,634 | 41,984 |
| Process CPU time (s) | 5.154 | 5.561 |
| Peak RSS (bytes) | 144,826,368 | 164,081,664 |
| Sampled GPU busy (%) | 55–86 | 54–88 |

Limitations: the clip is synthetic and silent. Each run stops after 120
uploads, including the first frame. Process times include decoder and
renderer startup. `render_upload_ns` measures the loop around
`render_frame` and the upload, including libmpv frame pacing/waiting, so
these numbers are not pure upload latency. GPU busy was sampled through
`ioreg` and includes other activity on this Mac. This
measures embedded playback only, not browsing, network video or energy.
Native CI runs the same harness on all five targets and uploads its JSONL
samples as `measurements-*` artifacts. Benchmark textures stay at
1920 × 1080 even on smaller displays. Normal playback sizes the texture
to the window. An automatic run can fall back to software; check `decoder`.

## 0.1.0 build 2 · Browse and play

[Raw Intel sample](workload-intel-2026-12-26.jsonl) · [Historical harness](https://github.com/idsib/bloodio/blob/5a89123/Benchmarks/Workload.swift)

One run on 2026-12-26 on a MacBookPro15,2, Intel Core i7-8559U, 16 GiB,
macOS 15.8.5 (24H350), Swift 6.1.2, optimized x86_64 integration executable
from the sources in `5a89123`. Power state was not recorded. At that revision, run
`bash scripts/test.sh` followed by `bash scripts/benchmark.sh > workload.jsonl`.

The test uses fresh preferences, opens Cinemeta Popular, appends the second
movie page, switches to series and leaves the grid open during playback.
It samples the test process via `proc_pid_rusage`. Times and CPU are
cumulative; `elapsedMS` starts after AppKit setup. Poster counts are for
visible cards only. A separate process generates the ten-second, silent
1920 × 1080 H.264 clip at 24 fps before measurement.

| Point in this run | Physical footprint |
| --- | ---: |
| Welcome, after one second | 12.8 MiB |
| 100 movies, 10 visible posters | 29.3 MiB |
| 50 series, two seconds after the first poster | 42.3 MiB |
| Six seconds into playback with the grid open | 44.6 MiB |

During the 6.034-second playback interval the process used 158 ms of CPU
time, about 2.6% of one logical CPU. This short synthetic clip is simple
to decode. The sample includes test instrumentation, excludes system video
services and GPU use, and provides no measurement of network video or
energy. Catalog timing and artwork depend on the live service and caches.
The final sample follows a window close while the harness still holds
references to the surface and player. It is not a leak test.

## Alpha · Launch benchmark

[The launch harness](https://github.com/idsib/bloodio/blob/v0.2.0/Benchmarks/Launch.swift)
measures the time from starting a fresh process to its first
visible window. It samples the next 10 seconds without user input. See the
[raw Intel samples](launch-intel-2026-12-26.jsonl).

## Machine and inputs

- MacBook Pro 15,2, Intel Core i7-8559U at 2.70 GHz, 16 GiB RAM
- macOS 15.8.5 (24H350), Swift 6.1.2, power connected
- Bloodio 0.1.0 build 1 (optimized local x86_64 build, app sources at `d8b0abe`)
- Stremio 5.1.33 (`/Applications/Stremio.app`, Developer ID signed by its vendor)
- Date: 2026-12-26, no media playing

Build and run the historical harness from the `v0.2.0` checkout:

```sh
xcrun swiftc -O -warnings-as-errors Benchmarks/Launch.swift -o .build/launch
.build/launch "/path/to/Bloodio.app" "/Applications/Stremio.app" > samples.jsonl
```

Each trial gets a fresh short `/tmp` home (`HOME`, `CFFIXED_USER_HOME`,
`TMPDIR`); writes to the real home and reads from it outside the app bundle
are blocked. Preferences for the tested bundle are denied. The harness
runs 7 interleaved pairs; the order reverses on alternating pairs. It checks
about every 10 ms for a layer-0 window of at least 300 × 160 points,
then samples the process tree at 0, 1, 2, 5 and 10 seconds: process count,
physical footprint, resident bytes, CPU time, idle wakeups, disk I/O and
energy from `proc_pid_rusage`. It records newly started `com.apple.WebKit.*`
XPC helpers separately because launchd parents them and they are not in the
app's process tree. No paths, window titles, provider data or network
responses are written to the samples.

## Results

Medians over 7 interleaved pairs, with the minimum–maximum in parentheses.
Values are from the final AC-powered campaign.

| Metric (median, range) | Bloodio | Stremio |
| --- | --- | --- |
| Bundle size | 1.1 MiB | 319.8 MiB |
| First visible window | 369 ms (264–733) | 890 ms (611–1116) |
| Processes after 10 s | 1 (1–1) | 2 (2–2) |
| Process-tree physical footprint | 15.1 MiB (15.0–15.3) | 235.4 MiB (188.4–245.6) |
| Process-tree resident bytes | 39.7 MiB (39.6–40.1) | 212.7 MiB (201.7–221.1) |
| CPU time after 10 s | 305 ms (226–344) | 4743 ms (4399–5039) |
| Idle wakeups after 10 s | 6 (3–9) | 311 (76–455) |
| Disk bytes read | 0 KiB (0–40 KiB) | 0 KiB (0–188 KiB) |
| Disk bytes written | 0 KiB (0–0 KiB) | 28 KiB (28–28 KiB) |
| New WebKit XPC helpers | 0 (0–0) | 3 (3–3) |
| New WebKit helper footprint | 0 MiB (0–0) | 329.8 MiB (307.2–366.7) |

The median of the seven within-pair differences was 478 ms to first
window in Bloodio's favor. At 10 seconds, Bloodio's process tree used a
median of 220.3 MiB less physical memory per pair. Stremio's process tree
includes its child Node streaming server. The table keeps new WebKit
services separate because other applications may have started them.

## Limitations

- The first window can be a splash screen. The harness does not test
  readiness for input, browsing, or playback. It leaves OS caches intact.
- Network access is available because Stremio loads its remote Web UI at
  startup; Bloodio launches its native window without a network request.
  Stremio also starts a local streaming server (a child Node process included
  in its process tree) and opens listening sockets. Results include those
  differences and the network-dependent part of Stremio's startup.
- Only processes alive at sample time contribute to the totals. Reused
  WebKit helpers are absent from the count of new services.
- `ri_energy_nj` was unavailable on this Intel host: every sample returned
  zero, so the optional energy field is omitted from the JSON. CPU frequency,
  power state, network timing and background OS activity affect absolute
  numbers even with paired trials.
- The machine supports Intel only; no local Apple Silicon benchmark was
  possible. Native arm64 validation comes from the GitHub Actions installer
  job, not from these measurements.
- Bundle bytes are the uncompressed files in the app bundle, not installed
  disk usage or download size.
