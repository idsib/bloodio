# Launch benchmark

`Launch.swift` measures cold launch to first visible window and the first
10 seconds of idle behavior for paired builds. Raw samples from the initial
Intel campaign are in [launch-intel-2026-12-26.jsonl](launch-intel-2026-12-26.jsonl).

## Machine and inputs

- MacBook Pro 15,2, Intel Core i7-8559U at 2.70 GHz, 16 GiB RAM
- macOS 15.8.5 (24H350), Swift 6.1.2, power connected
- Bloodio 0.1.0 (`Bloodio-macOS-x86_64` build from the release tree)
- Stremio 5.1.33 (`/Applications/Stremio.app`, Developer ID signed by its vendor)
- Date: 2026-12-26, otherwise idle machine, no media playing

Build and run the harness on the machine under test:

```sh
xcrun swiftc -O -warnings-as-errors Benchmarks/Launch.swift -o .build/launch
.build/launch "/path/to/Bloodio.app" "/Applications/Stremio.app" > samples.jsonl
```

Each trial gets a fresh short `/tmp` home (`HOME`, `CFFIXED_USER_HOME`,
`TMPDIR`); writes to the real home and reads from it outside the app bundle
are blocked. Preferences for the tested bundle are denied. The harness
runs 7 interleaved pairs; the order reverses on alternating pairs. It records
the time until a layer-0 on-screen window of at least 300 × 160 pixels appears,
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

In paired trials, Bloodio reached its first window a median of 478 ms sooner,
used 220.3 MiB less process-tree physical footprint, 4517 ms less CPU time and
303 fewer idle wakeups after 10 s, and started no WebKit helpers. Including
the separately counted WebKit helpers, Stremio's median physical footprint
after 10 s was about 565 MiB (235.4 MiB process tree plus 329.8 MiB helpers).
Stremio's process tree includes its child Node streaming server.

## Limitations

- This is a cold launch and idle comparison, not browsing or playback. No
  addon, catalog, subtitle or media request is issued by the harness.
- Network access is available because Stremio loads its remote Web UI at
  startup; Bloodio launches its native window without a network request.
  Stremio also starts a local streaming server (a child Node process included
  in its process tree) and opens listening sockets. Results include those
  differences and the network-dependent part of Stremio's startup.
- WebKit XPC helpers are attributed to a trial by process start rather than
  parentage. This is accurate while the machine is idle, but another app
  launching a WebKit helper at the same moment could be counted. Helper
  footprint is reported separately from the app process tree.
- `ri_energy_nj` was unavailable on this Intel host: every sample returned
  zero, so the optional energy field is omitted from the JSON. CPU frequency,
  power state, network timing and background OS activity affect absolute
  numbers even with paired trials.
- The machine supports Intel only; no local Apple Silicon benchmark was
  possible. Native arm64 validation comes from the GitHub Actions installer
  job, not from these measurements.
- Bundle bytes are the uncompressed files in the app bundle, not installed
  disk usage or download size.
