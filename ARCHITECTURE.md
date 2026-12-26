# Architecture

Bloodio uses a native Blood library loaded by a macOS application. The two
targets share a source tree. See [ADR 001](docs/adr/001-blood.md) for the
compiler and [ADR 002](docs/adr/002-addons.md) for the protocol boundary.

## Request path

1. The native client validates a manifest URL and fetches at most 512 KiB.
2. `Core/addons.blood` matches each request against that provider's types,
   resource descriptors, ID prefixes and catalog extras. It emits a relative
   path. Unsupported combinations produce no request.
3. `Sources/Engine.swift` owns the input and result buffers across the C
   ABI. The generated header and dynamic library come from the same build.
   The caller checks the thread-local trap code before using a result.
4. `Sources/Addon.swift` preserves the configured prefix and query string.
   `Sources/Client.swift` uses a cookie-free, ephemeral URLSession. Redirection
   is limited to the original HTTPS host and port. Responses are bounded
   while downloading. Provider order determines result order, independent
   of completion time. One bad catalog card does not discard its siblings.
5. `Core/captions.blood` parses bounded UTF-8 WebVTT and SubRip files into
   timed plain text. The application owns the resulting cue list.

No addon code executes in the app. Each provider sees the queries and IDs
sent to it. Manifest matching prevents a non-search catalog from receiving
search text. Network peers are still a trust decision for the user.
