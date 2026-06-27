#!/usr/bin/env sh
#
# Blocks commits that include files which must never be committed to version
# control. Two categories are checked:
#
#   1. Build output  — auto-generated on every build and already covered by
#      .gitignore (e.g. `**/.next/`, `dist/`, `out/`, `*.tsbuildinfo`).
#   2. Secret files  — credentials and private keys that would leak if
#      committed (e.g. `.env`, `.env.local`, `*.pem`, `*.key`).
#
# Used by the pre-commit hook, and runnable directly:
#   sh scripts/check-staged-files.sh

set -eu

# Staged files being added/copied/modified.
staged=$(git diff --cached --name-only --diff-filter=ACM)

# --- Build output -----------------------------------------------------------
# - any path under a `.next/` directory
# - any path under a `dist/` or `out/` directory
# - TypeScript incremental build info files
build_violations=$(printf '%s\n' "$staged" \
  | grep -E '(^|/)(\.next|dist|out)/|\.tsbuildinfo$' \
  || true)

# --- Secret files -----------------------------------------------------------
# - `.env` and `.env.<anything>` (e.g. .env.local, .env.production)
#   except committed templates (.env.example / .env.sample / .env.template)
# - PEM and private key files
secret_violations=$(printf '%s\n' "$staged" \
  | grep -E '(^|/)\.env($|\.)|\.pem$|\.key$' \
  | grep -vE '(^|/)\.env\.(example|sample|template)$' \
  || true)

status=0

if [ -n "$build_violations" ]; then
  echo "" >&2
  echo "✖ Commit rejected: build artifacts are staged." >&2
  echo "" >&2
  echo "The following files are auto-generated build output and must never be" >&2
  echo "committed (they are regenerated on every build):" >&2
  echo "" >&2
  printf '%s\n' "$build_violations" | sed 's/^/    /' >&2
  echo "" >&2
  echo "These paths are already covered by .gitignore. To fix this:" >&2
  echo "    git restore --staged <file>      # unstage the file(s)" >&2
  echo "" >&2
  echo "If a file was force-added with 'git add -f', remove it from tracking:" >&2
  echo "    git rm --cached -r <path>" >&2
  echo "" >&2
  status=1
fi

if [ -n "$secret_violations" ]; then
  echo "" >&2
  echo "✖ Commit rejected: secret files are staged." >&2
  echo "" >&2
  echo "The following files look like secrets or private keys and must never" >&2
  echo "be committed (doing so leaks credentials into version control):" >&2
  echo "" >&2
  printf '%s\n' "$secret_violations" | sed 's/^/    /' >&2
  echo "" >&2
  echo "To fix this:" >&2
  echo "    git restore --staged <file>      # unstage the file(s)" >&2
  echo "" >&2
  echo "If a file was force-added with 'git add -f', remove it from tracking:" >&2
  echo "    git rm --cached <path>" >&2
  echo "" >&2
  echo "Store secrets via Replit Secrets / environment variables instead." >&2
  echo "" >&2
  status=1
fi

exit "$status"
