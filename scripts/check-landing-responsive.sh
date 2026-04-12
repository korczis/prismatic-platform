#!/usr/bin/env bash
# =============================================================================
# scripts/check-landing-responsive.sh
# =============================================================================
# Static responsive-design lint for the landing LiveView template.
#
# This is a pragmatic extension of the FLLM doctrine: the unrendered HEEx
# source must not use classes that lock the layout or typography to a
# single breakpoint. Specifically it blocks:
#
#   1. Fixed-size hero/section headings `text-[4-9]xl` without a `sm:`
#      or `md:` or `lg:` responsive variant on the SAME element
#   2. Grid columns `grid-cols-[3-6]` without any responsive breakpoint
#      prefix (`sm:grid-cols-` / `md:grid-cols-` / `lg:grid-cols-`)
#      nearby on the same element
#   3. `hidden` used without a breakpoint prefix AND without a JS-toggle
#      trigger (`phx-click`, `x-data`, `JS.toggle`) — a catch for forgotten
#      debug overrides that hide content on every viewport
#
# Scope: runs only against
#   apps/prismatic_web/lib/prismatic_web/live/landing/decision_landing_live.ex
# That file is the single canonical landing template; expanding the scope
# to every HEEx in the umbrella would flood the output with pre-existing
# violations that are out of scope for this gate.
#
# Usage:
#   scripts/check-landing-responsive.sh
#   TEMPLATE=path/to/other.ex scripts/check-landing-responsive.sh
#
# Exit codes:
#   0 — no violations
#   1 — violations found (list printed)
# =============================================================================

set -euo pipefail

TEMPLATE="${TEMPLATE:-apps/prismatic_web/lib/prismatic_web/live/landing/decision_landing_live.ex}"

if [[ ! -f "$TEMPLATE" ]]; then
  echo "❌ Template not found: $TEMPLATE"
  exit 1
fi

echo "📐 check-landing-responsive.sh"
echo "   template: $TEMPLATE"
echo ""

violations=0

# -----------------------------------------------------------------------------
# Rule 1: text-[4-9]xl without a responsive prefix on the same element
# -----------------------------------------------------------------------------
# Matches class="... text-4xl ..." where no `sm:text-` / `md:text-` /
# `lg:text-` appears in the same class attribute.
echo "Rule 1: large headings must scale across breakpoints"
rule1_hits=$(grep -nE 'class="[^"]*text-[4-9]xl[^"]*"' "$TEMPLATE" \
  | grep -vE '(sm|md|lg|xl|2xl):text-' || true)

if [[ -n "$rule1_hits" ]]; then
  echo "  ✗ found fixed large-text classes without responsive scaling:"
  echo "$rule1_hits" | sed 's/^/    /'
  violations=$((violations + $(echo "$rule1_hits" | wc -l | tr -d ' ')))
else
  echo "  ✓ pass"
fi
echo ""

# -----------------------------------------------------------------------------
# Rule 2: grid-cols-[3-6] must have a responsive prefix nearby
# -----------------------------------------------------------------------------
echo "Rule 2: multi-column grids must have a responsive variant"
rule2_hits=$(grep -nE 'class="[^"]*\bgrid-cols-[3-6]\b[^"]*"' "$TEMPLATE" \
  | grep -vE '(sm|md|lg|xl):grid-cols-' || true)

if [[ -n "$rule2_hits" ]]; then
  echo "  ✗ found fixed multi-column grids without responsive collapse:"
  echo "$rule2_hits" | sed 's/^/    /'
  violations=$((violations + $(echo "$rule2_hits" | wc -l | tr -d ' ')))
else
  echo "  ✓ pass"
fi
echo ""

# -----------------------------------------------------------------------------
# Rule 3: bare `hidden` without a breakpoint prefix or a JS toggle
# -----------------------------------------------------------------------------
# A class="hidden" with no responsive prefix AND no JS-toggle trigger
# signals dead content. We allow bare `hidden` when the same element or
# a nearby one has phx-click or a JS.toggle reference (mobile menus
# toggled by JS.toggle are a valid use case).
echo "Rule 3: bare 'hidden' without breakpoint prefix needs a JS toggle"
# Grab every line with class containing a bare hidden token
rule3_lines=$(grep -nE 'class="[^"]*\bhidden\b[^"]*"' "$TEMPLATE" \
  | grep -vE '(sm|md|lg|xl):(hidden|block|flex|grid|inline)' \
  | grep -vE 'focus:not-sr-only|sr-only' || true)

if [[ -n "$rule3_lines" ]]; then
  # Filter out lines where the element or a sibling within 3 lines has a
  # phx-click / x-data / JS.toggle binding, which legitimizes the bare hidden.
  filtered=""
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    lineno=$(echo "$line" | cut -d: -f1)
    start=$((lineno > 3 ? lineno - 3 : 1))
    end=$((lineno + 3))
    context=$(sed -n "${start},${end}p" "$TEMPLATE")
    if echo "$context" | grep -qE 'phx-click|JS\.toggle|x-data|phx-update'; then
      continue
    fi
    filtered+="${line}"$'\n'
  done <<< "$rule3_lines"

  if [[ -n "$filtered" ]]; then
    echo "  ✗ found bare 'hidden' with no breakpoint and no JS toggle:"
    echo "$filtered" | sed 's/^/    /'
    violations=$((violations + $(echo -n "$filtered" | grep -c '^' || echo 0)))
  else
    echo "  ✓ pass (all bare 'hidden' uses have JS toggles)"
  fi
else
  echo "  ✓ pass"
fi
echo ""

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
echo "================================================================"
if [[ "$violations" -eq 0 ]]; then
  echo "  ✅ responsive lint clean"
  exit 0
else
  echo "  ❌ ${violations} violation(s)"
  echo "================================================================"
  echo ""
  echo "See docs/development/local-secrets-management.md and the"
  echo "FLLM doctrine section of CLAUDE.md for background."
  exit 1
fi
