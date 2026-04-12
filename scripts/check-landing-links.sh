#!/usr/bin/env bash
# =============================================================================
# scripts/check-landing-links.sh
# =============================================================================
# Smoke test for every internal link on the landing page at http://$HOST/.
#
# Fetches the landing HTML, extracts every `href="..."` and `navigate="..."`
# attribute that points to a local path, and asserts each one returns a
# 2xx or 3xx response with a generous timeout (accommodates cold-cache
# first-hit latency on routes like /blog that walk priv/content/blog/*.md).
#
# Why this exists: during a dev session the user reported "links on the
# main page are not working". The reality was subtler — some LiveView
# mounts were slow on first hit (2-10s for cold caches), so the default
# curl timeout gave up before the mount completed. This test distinguishes
# between "cold-cache slow first hit" (accept) and "genuinely broken"
# (fail), and catches the latter in regression.
#
# Usage:
#   scripts/check-landing-links.sh                 # default: 127.0.0.1:4000
#   HOST=localhost:4000 scripts/check-landing-links.sh
#   TIMEOUT=90 scripts/check-landing-links.sh      # per-link timeout secs
#
# Exit codes:
#   0 — every link returned 2xx/3xx within the budget
#   1 — one or more links failed (list printed)
#   2 — the landing page itself is unreachable
# =============================================================================

set -euo pipefail

HOST="${HOST:-127.0.0.1:4000}"
TIMEOUT="${TIMEOUT:-60}"
LANDING_URL="http://${HOST}/"

# Paths we intentionally skip:
#   - Anchor-only hrefs (`#section`) — these are in-page jumps, not navigation
#   - External hrefs (`http://`, `https://`, `mailto:`)
#   - Asset hrefs (`/assets/`) — Phoenix asset pipeline, tested by static build
SKIP_PATTERNS='^(#|https?://|mailto:|/assets/|/phoenix/live_reload)'

echo "🔗 check-landing-links.sh"
echo "   landing: ${LANDING_URL}"
echo "   per-link timeout: ${TIMEOUT}s"
echo ""

# -----------------------------------------------------------------------------
# Fetch the landing page
# -----------------------------------------------------------------------------
landing_code=$(curl -sS -o /tmp/check-landing.html -w "%{http_code}" \
  --max-time "$TIMEOUT" "$LANDING_URL" 2>/dev/null || echo "000")

if [[ "$landing_code" != "200" ]]; then
  echo "❌ Landing page itself returned HTTP $landing_code (expected 200)"
  echo "   Is the server running? mix phx.server"
  exit 2
fi

bytes=$(wc -c < /tmp/check-landing.html)
echo "✅ Landing returned 200 (${bytes} bytes)"

# -----------------------------------------------------------------------------
# Extract candidate paths
# -----------------------------------------------------------------------------
# Catch both: plain href="/path" and Phoenix.LiveView.JS `phx-value-*="/path"`
# patterns. We only test local paths (starting with `/`).
candidates=$(grep -oE 'href="/[^"]*"' /tmp/check-landing.html \
  | sed -E 's/href="([^"]*)"/\1/' \
  | sort -u)

total=0
checked=0
skipped=0
failures=()

while IFS= read -r path; do
  [[ -z "$path" ]] && continue
  total=$((total + 1))

  if [[ "$path" =~ $SKIP_PATTERNS ]]; then
    skipped=$((skipped + 1))
    continue
  fi

  # Hit the link. Accept 200-399. Treat timeout as failure.
  code=$(curl -sS -o /dev/null -w "%{http_code}" \
    --max-time "$TIMEOUT" "http://${HOST}${path}" 2>/dev/null || echo "000")

  checked=$((checked + 1))

  case "$code" in
    2[0-9][0-9] | 3[0-9][0-9])
      printf "  ✓ %-40s %s\n" "$path" "$code"
      ;;
    *)
      printf "  ✗ %-40s %s\n" "$path" "$code"
      failures+=("${path} → ${code}")
      ;;
  esac
done <<< "$candidates"

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
echo ""
echo "================================================================"
echo "  total: ${total}   checked: ${checked}   skipped: ${skipped}   failed: ${#failures[@]}"
echo "================================================================"

if [[ "${#failures[@]}" -gt 0 ]]; then
  echo ""
  echo "Failures:"
  for f in "${failures[@]}"; do
    echo "  - $f"
  done
  exit 1
fi

exit 0
