---
name: Mythos website (Next.js monorepo artifact)
description: Non-obvious gotchas for the mythos-website Next.js artifact in this pnpm monorepo
---

# Mythos website — environment gotchas

## Installing packages into a workspace package
- The `installLanguagePackages` package-management tool installs at the **workspace root**, which pnpm blocks with `ERR_PNPM_ADDING_TO_ROOT`.
- **How to apply:** install into a specific artifact with bash instead, e.g. `pnpm --filter @workspace/mythos-website add <pkg>`.

## 500 Internal Server Error after a package install
- A package install reboots all workflows; the Next.js dev server can come back serving a 500 until restarted.
- **How to apply:** after any install or mid-run asset swap, restart the `artifacts/mythos-website: web` workflow, then re-screenshot. The build passing (`pnpm run build`) confirms the code is fine even while the dev server 500s.

## GSAP animation in the App Router
- Pages and section components are server components; GSAP runs only on the client. Keep the server markup intact and wrap regions in thin `"use client"` motion components rather than converting the page tree to client.
- **Why:** preserves SSR/streaming and keeps content crawlable; full client conversion is unnecessary and costly.
- Drive entrances with `gsap.from(...)` + `clearProps` (never start from a CSS-hidden state) so content is fully visible if JS never runs or fails.
- Gate every animation behind `gsap.matchMedia` with a `prefers-reduced-motion` branch (simplified fade / no travel).
- **How to apply:** for any new animated region, add a small client wrapper that does `useGSAP` + `matchMedia`; don't hide content via initial CSS.

## .next build output is gitignored and untracked
- `artifacts/mythos-website/.next/` is covered by root `.gitignore` and now has 0 tracked files (it was committed in early phases but has since been untracked).
- It regenerates on every build (incl. preview/RSC keys); leave it untracked.
- **How to apply:** running `pnpm run build` re-creates `.next/` but git ignores it — no action needed; don't re-add it.

## Page copy is hardcoded — content/site.ts PAGE_CONTENT is unused
- `content/site.ts` exports a tidy `PAGE_CONTENT` map (per-page metaTitle / heroHeadline / heroSubline / heroBadge / heroCta) that *looks* like the canonical copy source, but it is imported nowhere — every `app/**/page.tsx` hardcodes its own `<PageHero>` copy and exports its own `metadata`.
- **Why it matters:** editing copy in `site.ts` has zero on-page effect. Live copy lives in the specific `page.tsx`; shared CTAs / taglines / brand strings in `lib/constants.ts` *are* used; nav/footer labels in `content/navigation.ts` *are* used.
- **How to apply:** before editing site copy, `rg "PAGE_CONTENT"` and grep the literal string under `app/` to confirm where it actually renders. Either wire pages to `PAGE_CONTENT` as a single source of truth or delete the unused module to remove the trap.

## Homepage hero content is gated behind the vault preloader (screenshots mislead)
- The hero is held hidden by a *paused* GSAP entrance (`HeroMotion`) that only plays once `HeroPreloadProvider` reports `revealed` — on the desktop 3D path that is after the Black Vault loader streams the crest GLB (or a 4.5s timeout); on mobile/reduced-motion/no-WebGL it's immediate.
- **Why it matters:** a fresh load / screenshot captures the first ~0.3–1s of the entrance, so the headline / CTAs / crest look "missing" (still `autoAlpha:0`). This is NOT a bug. A real JS/hydration failure would leave content fully VISIBLE (its SSR state), not hidden — so hidden hero = motion JS ran fine, just mid-reveal.
- **How to apply:** when QAing the hero visually, retry the capture (a larger viewport sometimes lands later in the timeline) for a settled frame before concluding anything is broken.

## Background-video pattern (hero + section)

Mythos uses HTML `<video>` background components (hero forge, and the
Athena/Achilles platform section) with a consistent recipe — keep new ones
consistent with it:

- **Gate**: only enable the video when `min-width: 768px` AND
  `prefers-reduced-motion: no-preference`. Below that (mobile / reduced-motion /
  SSR / load failure) a static CSS gradient fallback shows instead. This is how
  the spec's mobile + reduced-motion requirements are met without JS branching
  on render.
- **Lazy mount + offscreen pause**: mount the `<video>` only when the section
  nears the viewport (IntersectionObserver, rootMargin ~300px) and pause it when
  scrolled away.
- **Fallback must stay visible.** The static fallback (e.g. the platform
  section's two-sided bronze-left / ember-right radial glow) is always rendered
  *under* the video. **Gate the heavy base-darkening overlay (`bg-obsidian/55`)
  to the active/playing state** — i.e. `{active && <overlay/>}`. If you darken
  unconditionally, the overlay dims the fallback glows when there is no video
  (mobile/reduced-motion), making the fallback look flat.
  **Why:** the dark overlay exists to tame bright video frames; with no video it
  only hurts. Gating on `active` (client state, false on server + first paint)
  introduces no hydration mismatch. The vignette/edge-fade can stay always-on.
