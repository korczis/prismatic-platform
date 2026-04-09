#!/usr/bin/env bash
# =============================================================================
# scripts/check-gemini.sh
# =============================================================================
# End-to-end smoke test for the Gemini / Google Generative Language API key.
#
# Verifies that:
#   1. GEMINI_API_KEY is set in the current shell (or skips cleanly if not)
#   2. The key authenticates successfully (HTTP 200 from /models)
#   3. A real generateContent round-trip works on at least one model
#
# Designed to be CI-friendly: exits 0 (skip) when the key is not set, exits
# non-zero only when the key IS set but the upstream call fails.
#
# Models are tried in priority order with retry on transient overload.
#
# Usage:
#   scripts/check-gemini.sh             # full check
#   scripts/check-gemini.sh --strict    # fail loud if key is unset
#
# Related:
#   .envrc                — defines load_keychain_secret helper
#   .envrc.local          — exports GEMINI_API_KEY via Keychain (gitignored)
#   .envrc.example        — documents the Keychain setup
# =============================================================================

set -euo pipefail

STRICT=0
[[ "${1:-}" == "--strict" ]] && STRICT=1

# -----------------------------------------------------------------------------
# Step 1: env-var presence
# -----------------------------------------------------------------------------
if [[ -z "${GEMINI_API_KEY:-}" ]]; then
  if [[ "$STRICT" -eq 1 ]]; then
    echo "❌ GEMINI_API_KEY is not set (--strict)"
    echo ""
    echo "Set it via macOS Keychain:"
    echo "  security add-generic-password -a \"\$USER\" -s prismatic -l gemini-api-key -w \"<key>\" -U"
    echo "Then reload direnv:"
    echo "  direnv allow"
    exit 1
  fi
  echo "⏭️  GEMINI_API_KEY unset — skipping (use --strict to fail)"
  exit 0
fi

# -----------------------------------------------------------------------------
# Step 2: model list (auth check, lightweight)
# -----------------------------------------------------------------------------
echo "🔑 Auth check: GET /v1beta/models"
auth_code=$(curl -sS -o /dev/null -w "%{http_code}" \
  "https://generativelanguage.googleapis.com/v1beta/models?key=${GEMINI_API_KEY}" \
  || echo "000")

if [[ "$auth_code" != "200" ]]; then
  echo "❌ Auth failed (HTTP $auth_code)"
  exit 1
fi
echo "✅ Auth OK"

# -----------------------------------------------------------------------------
# Step 3: real generateContent call with fallback
# -----------------------------------------------------------------------------
# 2.5-flash sometimes returns 503 under load; flash-lite is the steady fallback.
# 2.0-flash kept as final fallback for very tight quota situations.
MODELS=(
  "gemini-2.5-flash"
  "gemini-2.5-flash-lite"
  "gemini-2.0-flash"
)

PAYLOAD='{"contents":[{"parts":[{"text":"Reply with exactly: GEMINI-OK"}]}]}'

for model in "${MODELS[@]}"; do
  echo "🧪 generateContent: $model"
  resp=$(curl -sS -w "\n%{http_code}" \
    -X POST "https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${GEMINI_API_KEY}" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    2>/dev/null || echo "000")

  http_code=$(echo "$resp" | tail -n1)
  body=$(echo "$resp" | sed '$d')

  case "$http_code" in
    200)
      if echo "$body" | grep -q '"text"'; then
        echo "✅ $model responded with content"
        echo "   tokens: $(echo "$body" | grep -o '"totalTokenCount":[0-9]*' | head -1 || echo 'n/a')"
        exit 0
      else
        echo "⚠️  $model returned 200 but no text content"
      fi
      ;;
    429)
      echo "⏳ $model: quota exhausted (429), trying next model"
      ;;
    503)
      echo "⏳ $model: overloaded (503), trying next model"
      ;;
    *)
      echo "❌ $model: HTTP $http_code"
      ;;
  esac
done

echo ""
echo "❌ All Gemini models failed or quota-exhausted"
echo "   The key authenticates (auth check passed) but no model is currently"
echo "   serving requests. This is usually transient; retry in a few minutes."
exit 1
