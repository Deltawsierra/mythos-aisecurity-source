---
name: Careers Open Talent — no-storage / no-PII-logging constraint
description: Hard privacy rules for the mythos-website /careers Open Talent flow and the shared api-server email path.
---

# Open Talent application — privacy is a hard constraint

The `/careers` Open Talent flow (mythos-website form → api-server `POST /api/careers/open-talent`
→ Resend email to the hiring inbox) is **email-only**. Applicant data and the uploaded resume must
never be persisted (no DB, no localStorage, no public/uploads folder) and must never be logged.

**Why:** product requirement — the site stores nothing about applicants; the resume lives only in the
outbound email. A resume is buffered in memory (multer `memoryStorage`) only long enough to base64-attach
it to the Resend payload, then discarded with the request scope.

**How to apply:**
- `lib/email.ts` is shared by inquiries AND careers. The Open Talent **email subject embeds the
  applicant's full name**, so logging `subject` (or `to`) anywhere in `sendEmail` leaks PII. Keep email
  logs to `provider`/`status` only. Never log the Resend response **body** — it can echo request fields
  (e.g. the applicant's reply-to address); throw status-code-only errors.
- In the careers route, never log `req.ip` or any form field. Spam-drop logs (honeypot / too-fast) must
  carry no identifying data.
- Resume validation is defence-in-depth: extension + MIME + size **and** magic-byte sniffing
  (`%PDF-`, ZIP `PK\x03\x04` for docx, OLE `D0 CF 11 E0` for legacy doc) before attaching, because the
  file is emailed straight to staff.
- Rate-limit runs as middleware **before** multer parses, so a caller can't force a 10MB in-memory
  buffer per request before being rejected.
