---
name: GSAP scroll reveals on Mythos site
description: Why scroll-triggered reveals must use standalone gsap.from, not from-tweens inside a ScrollTrigger-driven timeline
---

Scroll-in reveals on the Mythos site must use **standalone `gsap.from` / `gsap.fromTo` calls, each with its own `scrollTrigger`** — never `from` tweens nested inside a `gsap.timeline({scrollTrigger})`.

**Why:** `from` tweens inside a ScrollTrigger-driven timeline are a known footgun: on a ScrollTrigger refresh they can re-record their "to" value as the *already-hidden* start state and stay stuck at `autoAlpha:0` permanently. This bit the AssuranceLoopDiagram (labels stayed invisible). The site's proven `ScrollReveal`/`StaggerReveal` components avoid it by using standalone tweens.

**How to apply:**
- Mirror `components/motion/ScrollReveal.tsx` / `StaggerReveal.tsx`: standalone `gsap.from(targets, {autoAlpha, y/scale, stagger, ease, clearProps:"transform", delay, scrollTrigger:{trigger, start: SCROLL_START, once:true}})`. Sequence via `delay`, not timeline position.
- Use `gsap.from` (never CSS `opacity:0`) so content stays visible if JS never runs.
- Reduced motion: branch early with `gsap.set(...)` to the final state and skip all tweens (true no-animation), don't just shorten durations.
- Verification gotcha: an isolated test route is unreliable for these reveals — it lacks the homepage's post-intro `ScrollTrigger.refresh()`, and the screenshot tool can't scroll so it captures the pre-reveal (hidden) state even when the element is in view at load. Don't conclude a reveal is broken from a static screenshot of an isolated route.
- Reliable check: use the Playwright **testing skill** (`runTest`) against the REAL page — have it scroll the section into view and assert the revealed labels are actually visible. The natural scroll fires `onEnter`, so no code changes are needed. Fallback for a quick static screenshot: temporarily set `scrollTrigger:undefined` + `delay:0` (play-on-load).
