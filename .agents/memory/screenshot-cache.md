---
name: external_url screenshot caching
description: The external_url screenshot tool can return a stale cached image keyed by URL
---
The `screenshot` tool with `type=external_url` may return a STALE cached capture
for a URL even after the dev server has recompiled and serves new HTML.

**Why:** the screenshot service caches by exact URL. After a restart/rebuild the
first capture can show pre-change UI, leading to false "my change didn't apply"
conclusions.

**How to apply:** before trusting an external_url screenshot for QA, confirm the
live HTML actually changed (e.g. `curl ... | grep <new-marker>`). To force a
fresh capture, append a cache-busting query param (e.g. `?v=<n>`). The
`app_preview` proxy is also stale for this project — external_url is the reliable
visual surface, but still bust its cache.
