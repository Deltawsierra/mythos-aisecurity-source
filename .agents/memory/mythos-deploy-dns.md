---
name: Mythos website deployment & DNS gotchas
description: Non-obvious lessons for hosting mythos-website off Replit (Railway/GitHub) and the GoDaddy apex-domain TLS problem.
---

# Mythos deployment & DNS gotchas

Durable lessons for moving `artifacts/mythos-website` + `artifacts/api-server` off Replit. Most of
this is NOT recoverable by reading the repo because it concerns external hosting/DNS behavior.

## Same-origin coupling breaks off Replit
- The website is a **static export** (`output:"export"`, served from `dist/public`). The contact &
  careers forms `fetch` **relative** `/api/inquiries` and `/api/careers/open-talent`.
- This only works because Replit's **application router** serves web `/` and api `/api` on **one
  origin**. Railway (and most hosts) give each service its **own domain**, so relative `/api` has
  nowhere to go and forms break (they degrade gracefully to an "email us directly" message).
- **Fix:** keep them one origin — make the Express `api-server` also serve `dist/public`
  (`express.static` + SPA/404 fallback after the `/api` routes), OR make the frontend API base a
  build-time `NEXT_PUBLIC_*` absolute URL + set `ALLOWED_ORIGINS`/`SITE_URL` for CORS.

## Other off-Replit deployment facts
- `next start` does **NOT** work with `output:"export"` — there is no server build. Serve the static
  files (e.g. `npx serve dist/public -l $PORT`). Railway injects `$PORT`; the API throws if `PORT` is unset.
- Email: on Replit it uses the **Resend connection** (`@replit/connectors-sdk`, no key). Off Replit
  that connection doesn't exist — you must set `RESEND_API_KEY`. Provider precedence: API key >
  connection > none (none → honest 503, never a fake success in production).
- Canonical site URL is **hardcoded to the apex** `https://mythosaisecurity.com` in
  `app/layout.tsx` (`metadataBase`) and `app/sitemap.ts`. If www becomes the public host, update both
  and rebuild so canonical/OG/sitemap match.
- Monorepo: `catalog:`/`workspace:*` only resolve from the repo root with `pnpm-workspace.yaml`
  present — deploy the whole repo, install from root. Toolchain: Node 24.x, pnpm 10.26.x.

## GoDaddy apex ("naked domain") TLS warning — root cause
- **Symptom:** `mythosaisecurity.com` shows "this site may be trying to steal your data" and is
  blocked on corporate networks; `www.` works fine.
- **Why:** `www` is a CNAME to the Railway host (valid TLS). The apex `@` had two **A records**
  `15.197.225.128` + `3.33.251.168`, which are **GoDaddy's domain-forwarding/parking IPs**, not the
  real host — they serve no valid cert for the apex, so browsers warn and filters block.
- **Fix (durable):** move DNS to **Cloudflare** (free) which supports apex **CNAME flattening**;
  point `@` and `www` at the Railway host, SSL mode "Full", delete the forwarding A records.
- **Fix (GoDaddy-only):** GoDaddy Forwarding `apex → https://www...`, **Permanent 301, forward only,
  masking OFF, HTTPS on** (cert provisioning is slow/flaky).
- **Why this matters:** GoDaddy can't point an apex at a hostname, so it silently falls back to
  forwarding/parking IPs — an apex that "resolves" is not the same as an apex that serves your site
  with a valid certificate.
