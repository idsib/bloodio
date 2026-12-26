# 002 · Implement the wire protocol in Blood

The [Stremio Core transport](https://github.com/Stremio/stremio-core/tree/e0b1862fd4b5a1f5714dba4d824ead0f580e9372/src/addon_transport)
defines percent-encoded resource paths and query-style extras inside a path
segment. We follow those conventions, including episode video IDs, search
and subtitle hints, and test them against fixtures and public addons.

The full Rust crate also includes accounts, a library, events, models,
notifications, runtime and platform environment contracts. Bloodio needs
the addon protocol and native playback. A focused implementation keeps
these separate and avoids shipping an additional runtime. This is a scope
decision; there is no measured speed comparison between the two libraries.

The first implementation supports HTTPS manifests and JSON resources.
Legacy JSON-RPC, IPFS, player/library event transmission, proxy headers
and peer-to-peer or archive transports require separate validation. Never
send user activity to an addon simply because its manifest advertises events.
