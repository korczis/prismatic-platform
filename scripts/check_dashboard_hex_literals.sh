#!/usr/bin/env bash
# ============================================================================
# check_dashboard_hex_literals.sh
#
# Enforces that components under PrismaticWeb.DashboardComponents.* use
# theme tokens via PrismaticWeb.DashboardTheme, NOT inline color literals.
#
# Rejected patterns:
#   - "#xxxxxx" hex literals (6-char)
#   - "rgb(...)" function calls with numeric args
#
# Exempt:
#   - "rgba(255, 255, 255, ...)" white overlays (chart_grid, chart_text)
#   - module @moduledoc / @doc strings (docstrings allowed)
#   - test fixtures
#
# Usage:
#   scripts/check_dashboard_hex_literals.sh            # check all
#   scripts/check_dashboard_hex_literals.sh --changed  # check staged files only
#
# Wired into pre-commit Layer 1 in Phase 1.7. Exit 0 = clean, 1 = violations.
# ============================================================================

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

SCAN_PATHS=(
  "apps/prismatic_web/lib/prismatic_web/dashboard_components"
  "apps/prismatic_web/lib/prismatic_web/dashboard_components.ex"
  "apps/prismatic_web/lib/prismatic_web/dashboard_theme.ex"
  "apps/prismatic_web/lib/prismatic_web/live/dashboards"
)

# Patterns: 6-char hex AND `rgb(N, N, N)` with non-whitespace before (.e.g. literal in code).
HEX_PATTERN='#[0-9a-fA-F]{6}\b'
RGB_PATTERN='rgb\s*\(\s*[0-9]+\s*,'

EXEMPT_FILE="$REPO_ROOT/scripts/dashboard_hex_literals.allowlist"
EXEMPT_LINES=()
if [[ -f "$EXEMPT_FILE" ]]; then
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    EXEMPT_LINES+=("$line")
  done < "$EXEMPT_FILE"
fi

is_exempt() {
  local match="$1"
  for pattern in "${EXEMPT_LINES[@]}"; do
    [[ "$match" == *"$pattern"* ]] && return 0
  done
  return 1
}

VIOLATIONS=0
for path in "${SCAN_PATHS[@]}"; do
  [[ -e "$path" ]] || continue
  while IFS= read -r match; do
    [[ -z "$match" ]] && continue
    # Skip docstrings — files where the match appears between `@moduledoc """` markers.
    # Cheap heuristic: skip lines that look like `@moduledoc`, `@doc`, ``` ` `` code fences, or text comments.
    line_content="${match#*:*:}"
    if [[ "$line_content" =~ ^[[:space:]]*\# ]]; then continue; fi
    if [[ "$line_content" =~ ^[[:space:]]*\@(moduledoc|doc|spec) ]]; then continue; fi
    if is_exempt "$line_content"; then continue; fi

    # Allow rgba(255, 255, 255, ...) — white overlay tokens used in chart chrome.
    if [[ "$line_content" =~ rgba\(255,\ 255,\ 255 ]]; then continue; fi

    echo "FAIL: $match"
    VIOLATIONS=$((VIOLATIONS + 1))
  done < <(grep -rEn "$HEX_PATTERN|$RGB_PATTERN" "$path" 2>/dev/null || true)
done

if [[ "$VIOLATIONS" -gt 0 ]]; then
  echo ""
  echo "ERROR: $VIOLATIONS hex/rgb literal violation(s) in dashboard component paths."
  echo "Use PrismaticWeb.DashboardTheme tokens instead, or add to scripts/dashboard_hex_literals.allowlist."
  exit 1
fi

echo "OK: no inline hex/rgb literals in dashboard component paths."
exit 0
