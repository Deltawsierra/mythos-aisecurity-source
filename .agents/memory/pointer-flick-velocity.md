---
name: Pointer flick/throw velocity
description: For drag-to-spin/throw interactions, measure release velocity in DOM pointer events, not in the render loop.
---

# Measure flick velocity in pointer events, not the render loop

For any "drag then release with momentum" interaction (e.g. the Mythos hero 3D
crest free-spin), compute angular/linear velocity inside the DOM pointer
handlers using **event timestamps** (`(e.timeStamp - last.t) / 1000`), not by
diffing rotation between `useFrame`/rAF frames.

**Why:** a quick flick can start and end (pointerdown→move→up) entirely
*between* two animation frames. If velocity is only sampled in the render loop
while `dragging` is true, `pointerup` flips `dragging=false` before any frame
measures it, so the release branch coasts with stale/zero velocity and the flick
has no momentum. This was a real review-caught FAIL.

**How to apply:**
- Track `lastMove = { t, ...rotation }`; on each pointermove set
  `vel = clamp(lerp(vel, deltaRot / max(dt, 1/240), ~0.6), -CAP, CAP)`.
  The `1/240` floor avoids divide-by-tiny-dt spikes; the cap bounds pathological
  flicks / timestamp anomalies.
- Seed `lastMove` and zero velocity on pointerdown (a fresh grab must interrupt
  any in-flight momentum/return).
- On pointerup, if `e.timeStamp - lastMove.t` is large (~>100ms) zero the
  velocity — the user held still before releasing, so don't fling.
- The render loop then only integrates the release physics when `!dragging`
  (friction coast + spring home), and clamps its own `dt` (e.g. `min(delta,1/30)`)
  so a tab stall / offscreen-resume can't integrate one huge step.
