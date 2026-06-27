---
name: pnpm install blocked by husky in main agent
description: How to add npm deps in this pnpm monorepo when the husky prepare hook trips the git-write sandbox block.
---

# Adding dependencies fails on the husky `prepare` hook

`pnpm add` / `pnpm install` in this repo runs the root `prepare` script (`husky`),
which writes git config (`core.hooksPath`). The main-agent sandbox blocks that git
write and the whole command exits 254 with:
`Destructive git operations are not allowed in the main agent ... /.git/config.lock`.

**Fix:** prefix the command with `HUSKY=0`, which makes husky a no-op
(`prepare: HUSKY=0 skip install`) so no git write is attempted.

    HUSKY=0 pnpm --filter @workspace/<pkg> add <dep>
    HUSKY=0 pnpm --filter @workspace/<pkg> add -D <devDep>

**Why:** husky v9 honors `HUSKY=0` to skip git-hook installation.
`--ignore-scripts` did NOT help here.

**Also:** never `rm`/touch anything under `.git/` (e.g. `.git/config.lock`) — the
sandbox blocks the entire bash command immediately (none of your other commands in
that call run). Just leave stale locks alone and use `HUSKY=0`.

**How to apply:** any time you need to install/remove an npm package in a workspace
package, use `HUSKY=0` + `pnpm --filter`. Verify with
`pnpm --filter @workspace/<pkg> run typecheck` (not `build`, which needs PORT/BASE_PATH).
