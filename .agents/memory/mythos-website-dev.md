---
name: Mythos website dev & verification
description: Non-obvious gotchas when developing/verifying the artifacts/mythos-website Next.js static-export site.
---

# Mythos website (artifacts/mythos-website) — non-obvious gotchas

The obvious stuff (stack, scripts, routes, workflow name) is discoverable from
`package.json`, `next.config.ts`, and the `app/` tree. Only the surprises are here.

## `next build` still disrupts the running dev server
`next.config.ts` deliberately isolates output dirs (dev → `.next`, production export →
`dist/public`) and scopes `output:"export"` to the build phase — the comments imply
this makes building safe alongside `next dev`. It does not: running `next build` while
the dev workflow runs still left the heaviest route (`/`) returning 500.
**Why:** the separate distDir prevents the worst corruption but doesn't fully insulate
the live dev server.
**How to apply:** prefer `tsc --noEmit` for routine verification. If a real `next build`
is required (e.g. QA), run it, then restart the `artifacts/mythos-website: web`
workflow and re-curl every route for 200. A workflow restart (not a `.next` wipe) is
the first recovery step for post-build / stale-cache 500s.
Exception — `MODULE_NOT_FOUND: Cannot find module './NNN.js'` (webpack chunk) on a
route renders that page UNSTYLED (it 500s then falls back to the bare error page, so the
symptom looks like "CSS isn't loading"). This shows up after a task MERGE updates source
under a now-stale `.next`. A plain restart reuses the corrupted cache and does NOT fix it:
`rm -rf .next` first, THEN restart the workflow so it rebuilds chunks from scratch.
Two more recurring traps: (1) a real `next build` takes longer than the bash-tool
2-min timeout and backgrounded jobs + their `/tmp`/`.local` logs are wiped between
tool calls (repo-root files survive) — so the build rarely completes cleanly via the
tool; lean on `tsc` + live-dev verification instead. (2) Every `next build` re-compresses
`public/opengraph.jpg` to a smaller file, polluting the diff; restore it read-only with
`git show HEAD:artifacts/mythos-website/public/opengraph.jpg > <that path>` so the change
set stays scoped.

## Screenshotting below-the-fold sections
**Why:** Heroes use `min-h-[Nvh]` (e.g. `min-h-[80vh]`), and the screenshot tool both
(a) can't scroll and (b) sizes the page to the requested viewport height — so a tall
viewport just stretches the hero to N% of that height, never revealing lower sections.
**How to apply:** load `path` with the section's `#anchor` (e.g. `/demo#demo-form`); the
browser jumps to it on load. Give anchored sections `scroll-mt-*` so the fixed header
doesn't overlap them.

## curl verification: routes 308-redirect to a trailing slash
**Why:** `next.config.ts` sets `trailingSlash`, so `next dev` answers `/use-cases` with a
308 whose body is just the path string (`/use-cases/`, ~11 bytes). `curl` without `-L`
returns that stub, making every content grep return 0 — looks like the page rendered
nothing when it actually renders fine.
**How to apply:** always `curl -L` (or request the trailing-slash URL directly) when
verifying served HTML. Separately, `&` in JSX text (e.g. `R&D`) serializes to `R&amp;D`
in the HTML, so a literal `grep "R&D"` finds 0 — grep the escaped form or a sibling word.
Caveat: the bash tool often CANNOT reach `$REPLIT_DEV_DOMAIN` at all (curl exits 7 /
HTTP 000, 0 bytes — outbound network is restricted from the shell), so a "0 matches"
grep there can be a connectivity failure, not empty HTML. Verify the running site with
the screenshot tool (it hits `localhost:80` through the proxy) rather than shell curl.

## Page metadata titles: never hardcode a brand suffix
Root `app/layout.tsx` sets `title.template = "%s | Mythos AI Security"`, so every
per-page `metadata.title` plain string gets that suffix appended automatically.
A page that bakes in its own suffix (seen: `"Request Demo Video | Mythos"`)
double-suffixes to `"Request Demo Video | Mythos | Mythos AI Security"`.
**How to apply:** page `title` is the bare page name only (e.g. `"Investors"`,
`"Request Demo Video"`); let the template add the brand. Use
`title: { absolute: "…" }` only to fully bypass the template.

## Installing deps in this monorepo trips the root husky git-guard
**Why:** a plain `pnpm install` runs the root `prepare` script (husky), which fails/
hangs against the repo's git-guard and aborts the install (a stale `.git/config.lock`
can also linger and is not removable by the main agent).
**How to apply:** install with `pnpm install --ignore-scripts`. The lockfile still
updates normally; you just skip the `prepare:husky` hook. Don't fight the
`.git/config.lock` — it doesn't block `--ignore-scripts` installs.

## The real artifact routing config lives in `.replit-artifact/artifact.toml`
The top-level `artifacts/<name>/artifact.toml` is EMPTY (managed elsewhere); cat-ing it
tells you nothing. The actual deployment routing is in
`artifacts/<name>/.replit-artifact/artifact.toml`: `mythos-website` maps `paths=["/"]`
(prod `serve="static"` from `dist/public`, SPA rewrite `/* -> /index.html`) and
`api-server` maps `paths=["/api"]` -> port 8080 (prod health `/api/healthz`). Combined
with `.replit` `[deployment] router="application"`, this is what makes the site's
same-origin relative `/api/...` POSTs resolve in production.
**How to apply:** to verify prod routing, read `.replit-artifact/artifact.toml`, not the
empty sibling `artifact.toml`. A single publish builds+serves BOTH services under the
application router (no per-service publish step). `app/layout.tsx` uses
`next/font/google` (Inter, DM_Serif_Display) which self-hosts fonts at BUILD time — fine
for the no-runtime-external-requests consent posture, but the deploy build needs network
to fonts.googleapis.com (Replit deploy envs have it).

## Forms backend is same-origin; email honesty matrix is deliberate
The 3 forms POST to the Express api-server at the RELATIVE path `/api/inquiries`
(site at root `/`, API at `/api` — same origin in dev and behind the prod autoscale
router), so there is intentionally NO public API-URL env var.
**Why:** email uses the Resend Replit connection (`@replit/connectors-sdk`
`proxy("resend","/emails")`) with a `RESEND_API_KEY` fetch fallback. Honesty is a
hard rule: production NEVER fakes email success — if no provider is bound or a send
fails it returns an honest error; dev simulates+logs so local flows work without
credentials. Real prod sends require the Resend connection bound to this Repl
(addIntegration + proposeIntegration), not just account-level authorization.

## Form inquiry-type labels are coupled to the api-server email-subject map
The website now submits ALL inquiries through ONE `ContactForm` as `formType:"contact"` with a
slug `inquiryType` (e.g. `"assessment"`, `"investor"`, `"demo"`); `?intent=` preselects it. The
`formType:"demo"`/`"investor"` branches + `DEMO_PREFIX` in `artifacts/api-server/src/lib/inquiry.ts`
are now LEGACY (kept valid, but no website form hits them). The live email-subject path is
`CONTACT_PREFIX` (keyed by slug) + `CONTACT_LABELS` (slug→label for the email body row).
**Why:** the contact-form value is a stable slug, so renaming a visible option does NOT break the
subject lookup anymore — but the slug→wording in `CONTACT_PREFIX`/`CONTACT_LABELS` is internal-email
copy that website `tsc` can never validate, so stale wording (e.g. "Investor Deck Request" after the
CTA became "Request Investor Materials") drifts silently.
**How to apply:** when inquiry copy/intent changes, update the matching `CONTACT_PREFIX`/`CONTACT_LABELS`
slug entry in the SAME change. It is a cross-artifact coupling the website typecheck cannot catch. If
you ever re-point the website at the `demo`/`investor` formTypes, the `DEMO_PREFIX` key must equal the
exact lowercased label string the form submits.

## Cookie consent treats GPC as a silent opt-out (no banner)
When `navigator.globalPrivacyControl` is true and no choice is stored, the consent
component records a denied decision and SKIPS the banner entirely (rather than
showing it pre-set to off).
**Why:** GPC is a legally valid opt-out signal; nagging a user who already signaled
"no" is worse UX and arguably non-compliant. They can still opt in via the footer /
`/privacy` "Cookie Settings" button.
**How to apply:** consent is SSR-safe via a `mounted` flag (renders null on the
server, no hydration flash); all third-party scripts are gated in
`lib/consentScripts.ts` and stay inert until real GA4/LinkedIn IDs are filled in.

## /privacy legal copy is coupled to real consent behavior — recurring traps
`/privacy` is a legal page, so every factual claim must match the live consent code.
Three traps that have bitten (or nearly bitten) edits here:
1. The consent preference lives in `localStorage` (`mythos.cookie-consent.v1`) with NO
   TTL — it persists until the user clears it or `CONSENT_VERSION` bumps. So NEVER state
   a fixed consent-cookie duration (e.g. "up to 12 months") in the page or banner; say it
   persists until cleared / version change. (A user-supplied template's "12 months" line
   was caught in review as inaccurate.)
2. GA4 does NOT log/store IPs, so the old Universal-Analytics "IP anonymization" framing is
   wrong — the page must not say it and `gtag('config', ID)` must NOT pass the legacy
   `anonymize_ip` flag (a no-op in GA4 that just contradicts the copy).
3. Name the real GA cookies: `_ga` and `_ga_<measurement-id-without-G->` (for
   `G-NZ4W73J9MG` that is `_ga_NZ4W73J9MG`), not the generic `_ga_<container-id>`.
**Why:** overstating/misstating behavior on a legal page is a compliance risk.
**How to apply:** when editing `/privacy` or `components/consent/CookieConsent.tsx`,
re-verify each claim against `lib/consent.ts` + `lib/consentScripts.ts` first.

## Hero 3D crest: keep the GLB small or it silently falls back forever
`HeroPreloadProvider` has a hard vault-loader timeout (`VAULT_TIMEOUT_MS`, a few seconds)
that LATCHES the static PNG crest permanently once it fires — so an oversized model shows the "Opening the Vault"
loader, then settles on the static image with NO error in the console. A 13 MB crest
(three 2048² PNG textures, ~11.7 MB) lost this race on normal connections.
**Why:** the timeout is intentional UX (don't trap a visitor behind the loader); the fix
is making the model load fast, not extending the timeout.
**How to apply:** optimize crest/decorative GLBs the same way as the sibling models in
`public/models/optimized/` — convert textures PNG→WebP with `gltf-transform webp`
(keeps 2048 resolution; ~13 MB→~2.5 MB, visually identical). That emits
`EXT_texture_webp`, which drei `useGLTF` decodes natively. Do NOT add draco/meshopt/KTX2
— no decoder is wired anywhere, so those would break the load. Geometry is tiny
(~1.5 MB); textures are always the bloat. Verify: the GLB must serve well under that timeout.

## "use client" components must not import the big data modules
A `"use client"` component that imports from a large data module (e.g. the
~1300-line `data/useCaseDeepDives.ts`) ships that module's ENTIRE long-form copy
into the browser bundle — even if it only needs one tiny derived value. The
use-cases overview page first-load JS jumped to ~24 kB until the card's deep-dive
link stopped importing the deep-dive data just to map number→slug.
**Why:** Next bundles whatever a client component imports; tree-shaking can't drop
the big arrays because the helper functions close over them.
**How to apply:** for a small derived value needed client-side, put it in a
separate data-free module (here: `data/useCaseSlugs.ts`, the single source of
truth for number→slug) and import THAT from the client; keep the heavy data module
server-only. Guard the two against drift with a build-time assertion in the heavy
module (server-only, so it costs the client nothing).

## Generated background plates leak stray text / signage / maps
**Why:** Even with `text, words, letters, signage, map, chart` in the negativePrompt, the
image model baked a legible "ASSURANCE" wall label plus a world-map network into the first
investor-hero plate. On a brand/cinematic page that reads as fake copy / a fake chart.
**How to apply:** prompt cinematic backgrounds as ABSTRACT light/structure ("abstract
constellation of bronze nodes"), never literal maps/dashboards; load the negativePrompt
heavily (text, words, letters, signage, labels, numbers, map, continents, chart, graph,
dashboard, ui). Always open the PNG and inspect before wiring it in; regenerate if any
glyphs/charts appear. For off-center focal art, pair a left-weighted 90deg gradient scrim
(copy column stays dark/readable, art glows on the open side) with a separate 180deg scrim
for mobile.

## Media optimization recipe (verified no-banding on this site's plates)
The cinematic hero/background PNGs and the transparent gold logos/crest here quantize
extremely well: `pngquant --quality=65-90 --speed 1 --strip` IN PLACE (temp out ->
replace only if smaller) cut the 12 largest plates 66-86% (21.3MB->5.0MB) with NO
visible banding -- verified by screenshotting every hero page AND opening the logo/crest
PNGs directly. Keeping the `.png` filename means ZERO code-reference churn (no WebP
import/`<source>` edits, no risk of a missed reference).
**Why:** these plates are dark, low-frequency gradients + crisp gold linework -- ideal for
256-colour palettes with dithering; WebP's only win here would be marginal and not worth
the reference churn + banding-test cost.
**How to apply:** pngquant in place at `--quality=65-90` first; only reach for WebP if a
specific image visibly bands. pngquant is in `replit.nix` (added during that session);
reinstall via package management if absent. For the autoplay/muted background-loop MP4s,
re-encode with `ffmpeg -c:v libx264 -crf 26 -preset medium -pix_fmt yuv420p -an
-movflags +faststart` (~85% smaller, visually equivalent; `-an` is safe because they are
decorative muted loops). Leave already-small assets alone (e.g. a 404KB hero MP4).
Two refinements learned later:
1. TEXT/document images (the 12 example-report page PNGs: tables, dashboards, small text —
   NOT dark gradient plates) need a HIGHER pngquant floor: `--quality=80-95` kept text crisp
   at -62% (27.85MB->10.69MB). Do NOT use the 65-90 plate floor on text images; verify a
   couple of the densest pages by opening them before batching.
2. The "~85% smaller" MP4 win only holds when the source is NOT already lean. Two of the
   loops were already efficient H.264 (~1.5-1.9 Mbps); a CRF-26 re-encode saved only 8-10%,
   so it was REVERTED — generation loss on a brand cinematic loop isn't worth single-digit-MB.
   `ffprobe` the bitrate/audio first; skip the re-encode if the clip is already well-encoded.

## Route transitions must be opacity-only (no transform)
There is a per-route entry fade in `app/template.tsx` (a `template.tsx` remounts on every
navigation, unlike `layout.tsx`). It uses an opacity-only CSS animation (`.route-fade-in`).
**Why:** a `transform`/translateY on this wrapper would break `position:sticky` (the report
theater's sticky panel) and throw off GSAP/ScrollTrigger geometry; opacity creates only a
transient stacking context and does NOT change the containing block for the fixed header.
The global `@media (prefers-reduced-motion: reduce)` rule already neutralizes it.
**How to apply:** keep any route/page transition here opacity-only and short; never add a
transform to a wrapper that ancestors sticky or ScrollTrigger-driven content.

## GLBs in public/models/optimized/ are already optimized -- do not recompress
The 3 crest/decorative GLBs (1.7-2.5MB each) already ship WebP textures (`EXT_texture_webp`,
which drei `useGLTF` decodes natively). There is NO draco/meshopt/KTX2 decoder wired
anywhere, so adding that compression would BREAK the loader. Geometry is tiny; textures
were the bloat and are already handled. Leave them as-is.

## Removing a workspace package touches 5 places, not 1
Cleanly dropping a `@workspace/*` lib (e.g. the orphaned `lib/db`) means: delete its dir,
remove the `catalog:` dep from each consumer's `package.json`, remove the lib from the
project `references` in BOTH the root `tsconfig.json` AND the consumer's tsconfig, drop the
`pnpm --filter <pkg> push`-style line from `scripts/post-merge.sh`, and remove its
`pnpm-workspace.yaml` catalog version pin -- then `pnpm install` to regen the lockfile.
**Why:** miss the tsconfig references and `typecheck:libs` breaks; miss the post-merge
filter and the next merge's reconcile script fails on a now-missing package.
**How to apply:** grep the package name across `*.json`, `tsconfig*.json`,
`pnpm-workspace.yaml`, and `scripts/` before declaring it removed.

## /example-report "Download PDF" is a pre-generated static asset
The download is a committed file at `public/example-report/ai-deployment-assurance-evidence-pack.pdf`
(NOT client-side generated — static export forbids new runtime deps). Regenerate it from the 12
source page PNGs with `node artifacts/mythos-website/scripts/generate-example-report-pdf.mjs`
(uses sharp + ImageMagick `convert`). The script stamps an obsidian/bronze footer banner repeating
"Illustrative example only — fictional data" on EVERY page — that disclaimer must survive any
regen, since the PDF travels off-site where the page's surrounding disclaimer is gone.
**Why sharp needs special resolution:** sharp is only in the pnpm virtual store with no root
`node_modules/sharp` symlink, so the script uses `createRequire` against
`node_modules/.pnpm/node_modules/_.js` to load it. Plain `import "sharp"` from inside the artifact
fails with ERR_MODULE_NOT_FOUND.
**How to apply:** if the page images change, rerun the script and re-verify a page footer; the
`Button` download path renders a native `<a download>` (Next `Link` drops the `download` attr).
