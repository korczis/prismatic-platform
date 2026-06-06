#!/bin/bash
set -euo pipefail

# HAWKEYE SCOPE VALIDATION SCRIPT
# Enforces feature freeze during productionization
# Exit codes: 0 = compliant, 1 = violation detected

set -Eeuo pipefail

echo "================================================"
echo "HAWKEYE SCOPE COMPLIANCE CHECK"
echo "================================================"

# Define allowed paths for MVB work
ALLOWED_PATHS=(
  "apps/prismatic_hawkeye/lib/prismatic_hawkeye/application.ex"
  "apps/prismatic_hawkeye/lib/prismatic_hawkeye.ex"
  "apps/prismatic_web/lib/prismatic_web/controllers/auth_controller.ex"
  "apps/prismatic_web/lib/prismatic_web/controllers/auth_html.ex"
  "apps/prismatic_web/lib/prismatic_web/controllers/auth_html/*.heex"
  "apps/prismatic/lib/hawkeye/accounts.ex"
  "apps/prismatic/lib/hawkeye/accounts/*.ex"
  "apps/prismatic/lib/prismatic/mailer.ex"
  "apps/prismatic_web/lib/prismatic_web/controllers/webhooks/dodo_controller.ex"
  "config/*.exs"
  "mix.exs"
  "apps/*/mix.exs"
)

# Define explicitly forbidden paths
FORBIDDEN_PATHS=(
  "apps/prismatic/lib/prismatic/visitor_intelligence/enrichment/*"
  "apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/clients/*"
  "apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/feature_extractor.ex"
  "apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/role_inference.ex"
  "apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/candidate_scorer.ex"
  "*/osint/*"
  "*/fingerprinting/*"
  "*_live.ex"
  "*_live/*"
)

# Check if running in CI or locally
if [ -n "$CI" ]; then
  echo "Running in CI environment"
  # Get list of changed files in merge request
  CHANGED_FILES=$(git diff --name-only origin/main...HEAD)
else
  echo "Running locally"
  # Get list of changed files compared to main
  CHANGED_FILES=$(git diff --name-only main...HEAD 2>/dev/null || git status --porcelain | awk '{print $2}')
fi

if [ -z "$CHANGED_FILES" ]; then
  echo "✅ No files changed - scope compliant"
  exit 0
fi

echo ""
echo "Files changed:"
echo "$CHANGED_FILES"
echo ""

# Check for forbidden modifications
VIOLATIONS=()
for file in $CHANGED_FILES; do
  # Skip documentation and test files
  if [[ $file == *.md ]] || [[ $file == *_test.exs ]] || [[ $file == test/* ]]; then
    continue
  fi

  # Skip Hawkeye scope governance files
  if [[ $file == HAWKEYE_SCOPE* ]] || [[ $file == scripts/hawkeye-scope-check.sh ]]; then
    continue
  fi

  # Check if file matches forbidden patterns
  for pattern in "${FORBIDDEN_PATHS[@]}"; do
    if [[ $file == "$pattern" ]]; then
      VIOLATIONS+=("$file (matches forbidden pattern: $pattern)")
    fi
  done

  # Check for UI/LiveView files
  if [[ $file == *_live.ex ]] || [[ $file == *_live/* ]] || [[ $file == *.heex ]] && [[ $file != *auth_html/* ]]; then
    VIOLATIONS+=("$file (UI/LiveView modification forbidden)")
  fi

  # Check for new migration files
  if [[ $file == */migrations/* ]] && [[ $file == *.exs ]]; then
    # Check if it's a new migration (not in main branch)
    if ! git show origin/main:$file &>/dev/null; then
      VIOLATIONS+=("$file (new database migration forbidden)")
    fi
  fi
done

# Report results
if [ ${#VIOLATIONS[@]} -gt 0 ]; then
  echo "❌ SCOPE VIOLATIONS DETECTED!"
  echo ""
  echo "The following files violate Hawkeye feature freeze:"
  for violation in "${VIOLATIONS[@]}"; do
    echo "  - $violation"
  done
  echo ""
  echo "See HAWKEYE_SCOPE.md for allowed changes."
  echo "Submit a change request if these modifications are critical."
  echo ""
  echo "To request an exception:"
  echo "1. Create a GitLab issue"
  echo "2. Fill out HAWKEYE_CHANGE_REQUEST_TEMPLATE.md"
  echo "3. Get approval from product owner"
  echo ""
  exit 1
else
  echo "✅ All changes are within allowed scope"
  echo ""
  echo "Summary:"
  echo "- Files checked: $(echo "$CHANGED_FILES" | wc -l)"
  echo "- Violations: 0"
  echo "- Status: COMPLIANT"
  echo ""
fi

exit 0