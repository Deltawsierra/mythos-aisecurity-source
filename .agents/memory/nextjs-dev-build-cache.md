---
name: Next.js static-export dev server failures (Mythos website)
description: Two distinct Mythos dev-server failure modes — recurring unstyled-page CSS 404 from output:export in dev, and 500s after a local production build — plus the prevention/recovery for each.
---

# Recurring unstyled page — `output: "export"` during `next dev`

**Symptom:** the page renders with NO styling at all (raw HTML, default serif
fonts, blue links). The served HTML links `/_next/static/css/app/layout.css` but
that chunk returns **404 from the server itself** (a direct `curl` to the dev port
404s — it is NOT browser/proxy caching; the dev server already sends
`Cache-Control: no-store`). Recurs after recompiles/refreshes.

**Root cause:** enabling `output: "export"` for the dev server (Next 15, App
Router, webpack). Export mode changes how the App Router CSS chunk is emitted and
it intermittently goes missing after a recompile, leaving the page unstyled until
`.next` is cleared.

**Prevention (the real fix):** `output: "export"` is a *build-time* concern only.
Scope it to the build phase in `next.config.ts` (the config is a `(phase) =>`
function): only set `config.output = "export"` when NOT
`PHASE_DEVELOPMENT_SERVER`. Dev then runs as a standard server; the production
build still exports a fully static site to `dist/public`. Keep the dev/build
`distDir` split (dev `.next`, build `dist/public`).
**Why this is safe:** the site is fully static with no server-only features, and
the production build still runs with `output: "export"`, so any export violation
would still surface at build time.

**Recovery if it happens:** `rm -rf .next dist` in the artifact dir, then restart
the dev workflow.

**Related dev-only fix — `allowedDevOrigins`:** the user views dev through
Replit's proxy (a `*.replit.dev` host), so `/_next/*` asset requests arrive with a
cross-origin Origin header. Next's `allowedDevOrigins` does NOT honor a literal
`"*"` — the dev log shows `⚠ Blocked cross-origin request ... to /_next/* resource`
and assets (incl. the CSS chunk) can fail to load. Fix: set `allowedDevOrigins`
(dev-only) to the concrete domains from `process.env.REPLIT_DEV_DOMAIN` /
`REPLIT_DOMAINS` (re-evaluated each dev start) plus `*.replit.dev` / `*.repl.co`
fallbacks. Verify the warning is gone in fresh logs after a workflow restart.

# Next.js static-export dev server vs. local production build

**Symptom:** the `next dev` server (Next 15.5.x, App Router, `output: "export"`)
starts 500ing with:
- `Could not find the module ".../next-devtools/userspace/app/segment-explorer-node.js#SegmentViewNode" in the React Client Manifest`
- `TypeError: __webpack_modules__[moduleId] is not a function`

**Trigger:** running a local production build (`pnpm run build` / `next build`)
while the `next dev` workflow is running. Build/dev contention corrupts the dev
server's working state and its client manifest goes out of sync. An *interrupted*
build (killed mid-run) corrupts it the same way.

**Why:** even though the config already separates dist dirs by phase
(dev → `.next`, production export → `dist/public`), two Next processes operating
at the same time still leave the dev manifests inconsistent. This is an
environment/process issue, not an application code defect.

**Fix / recovery:**
1. `rm -rf .next dist` in the artifact dir.
2. Restart the dev workflow (clean recompile).
3. Verify routes (curl returns 200).

**How to apply / avoid:**
- Do NOT run the local production build to "verify" things while dev is running.
  Use `pnpm run typecheck` for local verification; rely on the deploy pipeline's
  isolated build for the real production build.
- Deployments build in a separate production environment, so they never affect
  local dev — this crash only comes from running the build locally alongside dev.
