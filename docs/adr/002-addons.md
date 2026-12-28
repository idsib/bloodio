# 002 · Implement the wire protocol in Blood

The [Stremio Core transport](https://github.com/Stremio/stremio-core/tree/e0b1862fd4b5a1f5714dba4d824ead0f580e9372/src/addon_transport)
defines percent-encoded resource paths and query-style extras inside a path
segment. We follow those conventions, including episode video IDs, search
and subtitle hints, and test them against fixtures and public addons.

Cinemeta 3.0.14 returns HTTP 307 for ordinary movie and series catalogs
while search can return HTTP 200 directly. The original host restriction
blocked browsing even though search passed. For requests from
`v3-cinemeta.strem.io`, Blood accepts the corresponding path on
`cinemeta-catalogs.strem.io` prefixed by its own catalog ID (`top`, `year`
or `imdbRating`). It checks the media type, genre and numeric offset.
For `images.metahub.space`, only a matching small IMDb poster path on
`live.metahub.space` may cross hosts. Both rules match public HTTPS URLs
in full. Other cross-host redirects for addon requests fail closed.

The full Rust crate also includes accounts, a library, events, models,
notifications, runtime and platform environment contracts. Bloodio needs
the addon protocol and native playback. A focused implementation keeps
these separate and avoids shipping an additional runtime. This is a scope
decision; there is no measured speed comparison between the two libraries.

For details and playback we studied the MIT-licensed
[selection logic](https://github.com/Stremio/stremio-core/blob/e0b1862fd4b5a1f5714dba4d824ead0f580e9372/src/models/meta_details.rs),
[video ordering](https://github.com/Stremio/stremio-core/blob/e0b1862fd4b5a1f5714dba4d824ead0f580e9372/src/types/resource/meta_item.rs)
and [player model](https://github.com/Stremio/stremio-core/blob/e0b1862fd4b5a1f5714dba4d824ead0f580e9372/src/models/player.rs).
Bloodio keeps a title ID separate from its selected video ID. A matching
`defaultVideoId` takes priority; otherwise the first released episode is
selected, with specials after numbered seasons. Both inline and fetched
streams belong to that video. An external link always needs confirmation.
Bloodio uses Blood and native desktop APIs on each platform. The
[upstream notice](../licenses/Stremio.LICENSE) ships with the app.

Bloodio supports HTTPS manifests and JSON resources.
Legacy JSON-RPC, IPFS, player/library event transmission, proxy headers
and peer-to-peer or archive transports require separate validation. Never
send user activity to an addon simply because its manifest advertises events.
