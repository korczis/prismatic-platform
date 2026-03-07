#!/bin/bash
set -euo pipefail
# =============================================================================
# Promo Template Consistency Validator
# =============================================================================
#
# Validates that all section list templates in sites/promo/templates/ follow
# the mandatory pattern for rendering section.content:
#
# CORRECT:   <div class="prose ...">{{ section.content | safe }}</div>
# INCORRECT: <p ...>{{ section.content | safe }}</p>
#
# Block-level HTML elements (h2, h3, table, ol, ul) inside <p> tags is
# invalid HTML and breaks markdown rendering. This MUST be enforced.
#
# Authority: Regression Prevention (NON-BYPASSABLE)
# =============================================================================

set -euo pipefail

PROMO_DIR="sites/promo/templates"
VIOLATIONS=0
CHECKED=0

if [ ! -d "$PROMO_DIR" ]; then
    echo "Promo templates directory not found: $PROMO_DIR"
    exit 0
fi

# Find all list.html templates (section index templates)
for template in "$PROMO_DIR"/*/list.html; do
    [ -f "$template" ] || continue
    CHECKED=$((CHECKED + 1))

    # Check for <p> tags wrapping section.content (the forbidden pattern)
    if grep -qE '<p[^>]*>.*\{\{[[:space:]]*section\.content' "$template" 2>/dev/null; then
        echo "VIOLATION: $template - section.content wrapped in <p> tag (must use <div class=\"prose ...\">)"
        VIOLATIONS=$((VIOLATIONS + 1))
    fi

    # Also check for section.content without prose class wrapper
    if grep -qE '\{\{[[:space:]]*section\.content[[:space:]]*\|[[:space:]]*safe' "$template" 2>/dev/null; then
        # Has section.content - verify it's inside a prose div
        if ! grep -qE '<div[^>]*class="[^"]*prose[^"]*"[^>]*>' "$template" 2>/dev/null; then
            echo "VIOLATION: $template - section.content rendered without prose wrapper class"
            VIOLATIONS=$((VIOLATIONS + 1))
        fi
    fi
done

if [ "$VIOLATIONS" -gt 0 ]; then
    echo ""
    echo "BLOCKED: $VIOLATIONS template violation(s) found in $CHECKED templates"
    echo "FIX: Replace <p> tags around section.content with <div class=\"prose prose-invert prose-lg ...\">"
    echo "REF: section.content renders full markdown HTML with block-level elements"
    exit 1
fi

if [ "$CHECKED" -gt 0 ]; then
    echo "Promo templates: $CHECKED checked, 0 violations"
fi

exit 0
