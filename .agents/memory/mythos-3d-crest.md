---
name: Mythos homepage 3D crest (R3F)
description: Quirks and decisions for the homepage hero 3D Mythos crest scene in artifacts/mythos-website
---

# Mythos homepage 3D crest (R3F)

## Visual QA channel — NO automated tool renders the real 3D crest
- **CRITICAL:** every automated browser available here falls back to the **PNG**, not the WebGL crest. The `external_url` screenshot tool AND the Playwright `runTest` subagent both lack WebGL — `runTest` DOM inspection returns `canvas: null` with the fallback `<img>` at opacity 1. `app_preview` (localhost:80 proxy) is also stale/unreliable.
- **Consequence:** you CANNOT screenshot- or Playwright-verify any 3D-crest behavior (size, scroll response, lighting, pose). Those tools only confirm the PNG fallback path. The ONLY WebGL-capable observer is the user on their real screen — for 3D-crest changes, reason from the code and ask the user to confirm (after a hard refresh to bust any cached bundle).
- The hero visual panel is `hidden lg:flex` (only renders at ≥1024px). Tablet/mobile never mount the crest column at all.

## Vault preload coordination (desktop 3D path)
**Rule:** on the 3D-eligible desktop load, a full-screen loader covers the page while the GLB loads, then fades out to reveal the hero with the 3D crest ALREADY present — the user must never see a PNG→3D swap on this path. A single client context (the preload provider) is the one source of truth for `shouldUse3D` (detected pre-paint) and the hero-reveal gate; the crest and the hero entrance both consume it instead of detecting independently.
- **Why:** even an "invisible" crossfade still occasionally reads as a pop/takeover; gating the whole reveal behind the loader removes the swap moment entirely. Duplicate detection (crest vs. provider) caused desync where one path showed 3D and the other gated on a stale value.
- **How to apply (critical):** the 4.5s safety timeout (and any canvas error) must be **terminal for 3D on that page load** — latch a flag so the crest stays on the PNG fallback forever after, otherwise a GLB that finishes *after* the timeout re-triggers the exact late PNG→3D swap the loader exists to hide. Skip the loader entirely on mobile/tablet (<1024px), reduced-motion, and no-WebGL (those reveal immediately on the PNG). Build the hero entrance paused and play it only once `revealed` is true.

## No-flash first paint — the loader must beat SSR, not chase it
**Rule:** the loader must be the FIRST thing painted. Mounting it only after hydration (in a layout effect) is too late — the browser paints the SSR'd hero PNG first, so the user sees PNG → loader → reveal. The loader must be in the SSR HTML and opaque from frame 1.
- **Why:** the SSR hero HTML paints before any JS runs/hydrates; a layout effect (even pre-paint) can't undo that first SSR paint. A rAF fade-IN on the loader also leaks the PNG underneath during the fade.
- **How to apply:** render the loader during the initial/`init` phase so it's in SSR output; make it opaque immediately (only animate the fade-OUT). Decide skip-vs-show in a **pre-paint inline script** that runs before the body paints (mirror the exact 3D-eligibility check) and toggles a class on `<html>`; hide the loader for non-eligible via CSS (`html.vault-skip .vault-overlay{display:none}`) and add a `<noscript>` style so no-JS users aren't trapped.
- **App Router pitfall:** put that inline `<script>`/`<noscript>` at the **top of `<body>`, NOT in a manual `<head>`** — Next.js manages/reorders `<head>`, and a hand-authored `<head>` in the root layout causes a hydration mismatch. Add `suppressHydrationWarning` to `<html>` since the script mutates its className pre-hydration.

## Static-export Next: dev and build must NOT share a distDir
**Rule:** this site is a Next `output: "export"` static-export artifact whose production export goes to `dist/public` (served statically per artifact.toml). The dev server (`next dev`) must use a DIFFERENT distDir (the default `.next`) — set distDir conditionally via the Next config phase arg (`PHASE_DEVELOPMENT_SERVER` → `.next`, else `dist/public`).
- **Why:** with a single `distDir: "dist/public"`, running `pnpm build` fills that dir with static-export output (index.html, 404.html, no dev manifests). The next time `next dev` starts it reads the polluted distDir, can't find dev-only manifests (`routes-manifest.json`, `server/app-paths-manifest.json`), and every request 500s ("Internal Server Error"). Every build would silently re-break dev.
- **How to apply:** if the dev workflow 500s with ENOENT on `dist/public/.../*-manifest.json`, the distDir is shared. Fix the phase-conditional distDir, then `rm -rf .next dist` and restart the web workflow. Verify both: dev serves 200, and `pnpm build` still writes the export (with vault-overlay/vault-skip markers) to `dist/public`.

## Seamless load — avoid the "takeover" feel (PNG-only / pre-vault fallback)
**Rule:** the 3D crest must NOT visibly grow/scale-in while the PNG fallback cross-fades out, or it reads as the 3D "taking over" the logo spot.
- **Why:** a model scale-in reveal (e.g. 0.94→1.0) running during the PNG→3D crossfade looks like the crest swelling into place.
- **How to apply:** keep the model settle near-static (≈0.99→1.0), keep the crossfade short (~500ms), and keep PNG fallback px size ≈ the 3D's on-screen size so the swap is invisible. The GLB has bounding-box padding, so a normalized `CREST_TARGET_SIZE` of ~2.5 (camera z=5, fov=35) renders an emblem roughly matching a ~220px PNG.

## Crest scale must be scroll-INDEPENDENT (no resize on scroll)
- **Rule:** the hero crest's `targetScale` in the `useFrame` loop must NOT read hero scroll progress. Keep it the on-load settle only (≈`0.99 + 0.01*revealEase`). Scroll may drive subtle rotation/position drift, but never scale.
- **Why:** a scroll-coupled scale (e.g. `* (1 - p.scroll*0.1)`) reads to users as a "snap resize" — the damped target shrinks fast on the first scroll, and because the render loop pauses offscreen (`frameloop` never), it freezes at the shrunken size and never recovers. A `ScrollTrigger.refresh()` (fired at ~400ms + window `load`) can also make scroll progress jump, amplifying the snap.
- **How to apply:** if a user reports the crest changing size on scroll, there are TWO independent culprits — check both: (1) a `p.scroll` term in the model `targetScale` (remove just that factor); (2) a CSS `scale` transform on the canvas-containing wrapper (see next section). Neither can be verified by automated tools (no WebGL) — confirm via code reasoning + the user on their real screen.

## Canvas-ancestor CSS transforms cause a first-scroll resize snap
- **Rule:** never apply a CSS `scale` (or other size-changing) transform to any DOM ancestor that wraps the R3F `<Canvas>` — e.g. the hero entrance `[data-animate='hero-visual']` tween must use only `autoAlpha`/`y`, never `scale`.
- **Why:** R3F sizes the canvas from the wrapper's `getBoundingClientRect()`, which INCLUDES CSS transforms. With an entrance `scale: 0.96`, the canvas mounts measured at 0.96×; the transform clears when the entrance ends, but R3F doesn't re-measure until the **first scroll** (its resize observer ignores transform changes) — then it snaps to full size. This is a SEPARATE resize from the model `targetScale` and persists after the model-scale fix.
- **How to apply:** keep canvas-ancestor entrances size-neutral (translate + opacity only). The crest's own internal settle (`0.99→1.0`) supplies the "resolve-in" feel without scaling the wrapper.

## Hard constraints carried across phases
- No new WebGL sections, particles, postprocessing, or custom shaders; no Athena/Achilles 3D until explicitly requested (that's a later phase).
- Keep: instant PNG fallback (SSR/no-JS safe), crossfade only after model `loaded`, ~12s load-timeout → PNG, error boundary → PNG, mobile/reduced-motion/no-WebGL → PNG, DPR cap, three code-split + no global preload, canvas `pointer-events:none` + `aria-hidden`.
- Render loop pauses offscreen via IntersectionObserver → `frameloop` "always"/"never", default active=true so observer failure still renders.

## Harmless console noise
- drei emits `THREE.Clock: deprecated, use THREE.Timer` as a **warning** (library-internal). Not an error; safe to ignore unless drei is upgraded.

## Vertical framing / top-crop (durable rule)
- The crest's vertical fit is set by the **camera vertical FOV + distance**, NOT by the stage's pixel height. A taller stage alone does NOT add vertical headroom — the model still fills the same fraction of the vertical view.
- **Why:** the model is scaled to a target *max bounding-box dimension*, which under-accounts for the true silhouette + interaction rotation + scroll drift; too-tight margin clips the top.
- **How to apply:** to fix top-crop, reduce model target size and/or pull the camera back (increase headroom fraction), nudge the model down a touch, and keep scroll/drag excursions within the padding budget. Verify with an external_url screenshot (vertical framing is width-independent, so one clean capture validates all desktop widths).

## Portrait stage → horizontal is the size limiter
- A tall/narrow hero crest stage (column-capped width, much taller height) makes the canvas **portrait**, so the **horizontal** axis (side wings) — not vertical — becomes what caps how large the crest can be scaled.
- **Why:** the camera FOV is vertical; a portrait canvas has a *narrower* horizontal view, so growing the model risks clipping left/right before top/bottom.
- **How to apply:** when asked to enlarge the crest in a tall stage, check horizontal padding first; Y-axis drag/parallax rotation only *reduces* projected width (cos), so resting width is the worst case. To gain vertical headroom instead, lower the resting Y and/or pull the camera back rather than shrinking scale.
