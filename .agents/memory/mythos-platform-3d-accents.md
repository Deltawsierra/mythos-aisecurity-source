---
name: Mythos /platform hero video + lower-section 3D accents
description: /platform hero is a video panel (no live 3D); the shield/spear GLBs are decorative scroll-rotated accents in lower sections.
---

# /platform — hero video + decorative lower-section 3D accents

The /platform hero is NOT live 3D. It is a clean cinematic summary: the
shield/spear release-gate loop is the **full-section background video**
(object-cover, poster always present) with a left-weighted dark→transparent
gradient so the left copy reads and the shield/spear stay visible on the right.
Left column only — eyebrow + serif headline (bronze "system/AI/evidence") + body
+ glowing horizon divider + three lucide icon points (Compass / Brain /
FileSearch) with vertical separators. NO hero CTA buttons / process row / outcome
cards / right callouts / "What Achilles Tests" strip. The optimized Athena shield
+ Achilles spear GLBs live in the LOWER sections as small, purely decorative
floating accents (shield in the Assurance Path section, spear in the Release Gate
section), upper-right, behind the content.

## Why the split
A looping video reads as cinematic on every device (poster fallback covers
mobile / reduced-motion / no-JS) without paying the WebGL cost in the hero. The
expensive 3D is demoted to optional ambience further down the page.
**Why:** hero must always look finished on first paint; live 3D in the hero made
the most important screen the most fragile.

## Hero background video (poster-always, full-bleed)
The video is the full-section background (`absolute inset-0`, object-cover), NOT
a contained panel — the hero owns ALL gradient overlays; the video component
carries none. The section is pulled under the fixed header with `-mt-16
lg:-mt-20` + matching inner top padding (`pt-28 lg:pt-32`) for a true full-bleed
look without touching layout/nav. Readability uses two overlays: a desktop
left→transparent 90deg gradient (`hidden lg:block`) and a gentler all-over mobile
scrim (`lg:hidden`).
Always render the `<img>` poster (SSR-safe, no hydration mismatch, no layout
shift). Mount the `<video>` only on the client behind `min-width:768px` +
`prefers-reduced-motion:no-preference` AND in view, cross-fade it over the poster
on the `playing` event, and pause it offscreen (IntersectionObserver). Decorative
→ `aria-hidden` + `pointer-events-none`, muted/loop/playsInline, no controls. So
mobile / reduced-motion / no-JS get the static poster automatically.

## Floating accents — scroll-linked rotation
Motion = idle hover + very slow idle yaw + a scroll-linked yaw. **The scroll
progress must be read from the PARENT `<section>` (via `wrapRef.closest("section")`),
not from the small absolutely-positioned wrapper** — the wrapper gives a useless
"section progress" because it is only a few hundred px tall.
**How to apply:** feed `ScrollTrigger.onUpdate(self.progress)` into a mutable
ref and read it inside `useFrame`; never drive rotation through React state.
No drag/click (decorative). Element is `pointer-events-none`, `z-0` behind a
`relative z-10` Container; section needs `relative isolate overflow-hidden`.

## Gating, fallback, preload
Same desktop(≥1024) + !reduced-motion + WebGL gate as the homepage crest,
re-checked on matchMedia `change`; only then dynamic-import the `ssr:false`
canvas. Bronze-glow CSS fallback + CanvasErrorBoundary + 12s load timeout + IO
render-loop pause. GLBs are preloaded **route-local on /platform only**, via an
outer gate component that dynamically imports an inner `useGLTF.preload` child —
so the three/drei chunk never downloads on mobile / reduced-motion / no-WebGL or
on any other route.

## Constraints
Bronze / antique-gold / ember palette only (no blue/cyan); no new deps. The old
two-flanking-draggable-canvas armory hero (ArmoryObject3D / ArmoryCanvas) was
removed entirely in favor of this.
