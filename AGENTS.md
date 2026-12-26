# Working on Bloodio

- Target macOS arm64 and x86_64 only. Keep the primary application logic in
  Blood and the macOS interface in native frameworks. Avoid web runtimes.
- Read [CONTRIBUTING.md](CONTRIBUTING.md) and the affected code first.
  Keep changes focused. Update tests, user documentation and the changelog.
- Treat addons, artwork, subtitles, media and redirects as untrusted. Never
  print configured URLs, access tokens, viewing history or signing material.
- Verify on both architectures before release. Keep raw measurements and
  describe the machine, workload and limitations for every benchmark.
- Never edit upstream repositories. Pin compiler inputs and workflow actions.
  Keep signing secrets out of untrusted builds.
