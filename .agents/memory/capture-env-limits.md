---
name: Headless capture limits (no WebGL, hidden reveals)
description: Why live 3D and below-fold content render blank/invisible in the screenshot tool, and how to verify them anyway
---

# Headless capture environment limits

## The screenshot/capture browser has NO WebGL
- Any R3F/three.js `<canvas>` renders blank in the screenshot tool (proven: the homepage 3D crest is also blank in capture). You cannot visually verify a live 3D scene here, and you cannot screenshot a live scene to produce a "poster" image.
- **Why:** the headless capture browser has no GPU/WebGL context.
- **How to apply:** for 3D heroes, ship a self-contained CSS (or static-image) fallback rather than a screenshot-derived poster. Never reference a poster file you can't generate — a missing `<img src>` 404s to a broken icon. Verify the *fallback* visually (it's what capture shows) and trust the gating logic + tsc/build for the live path.

## vh hero + ScrollReveal hide below-fold sections in static captures
- The screenshot tool captures from the top with no scrolling. A `min-h-[Nvh]` hero fills N% of whatever viewport height you request, so lower sections never enter the frame.
- `ScrollReveal` (gsap.from `autoAlpha:0`, `once:true`, start `"top 82%"`) leaves any block below the trigger line invisible because no real scroll fires it — even inside a tall requested viewport. The element still occupies layout space (so a sibling like a centered emblem can show), but its content stays at opacity 0.
- **How to apply:** to QA a below-fold section visually, temporarily (a) shrink the hero minHeight and/or (b) swap that section's `<ScrollReveal>` wrappers to plain `<div>`, capture, then revert. (gsap.from keeps content visible with JS off, so the static-export HTML shows it too — but the screenshot tool runs JS, which re-hides it.)
