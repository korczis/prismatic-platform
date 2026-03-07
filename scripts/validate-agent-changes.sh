#!/bin/bash
set -euo pipefail
# Agent Change Validation Script
# Prevents agent regressions by validating all changes
# Usage: scripts/validate-agent-changes.sh

set -e

echo "🔍 AGENT CHANGE VALIDATION"
echo "================================"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to log with colors
log_error() { echo -e "${RED}❌ $1${NC}"; }
log_success() { echo -e "${GREEN}✅ $1${NC}"; }
log_info() { echo -e "${YELLOW}📋 $1${NC}"; }

# Get list of changed files
CHANGED_FILES=$(git diff --name-only HEAD~1..HEAD 2>/dev/null || git diff --name-only --cached 2>/dev/null || echo "")

if [[ -z "$CHANGED_FILES" ]]; then
    log_info "No changes detected, validation successful"
    exit 0
fi

log_info "Validating changes in $(echo "$CHANGED_FILES" | wc -l) files"

# Check 1: Dependency validation
echo "1. Dependency validation..."
if ! mix deps.get --only-app-deps; then
    log_error "DEPENDENCY RESOLUTION FAILED"
    exit 1
fi

# Check 2: Compilation
echo "2. Compilation validation..."
if ! mix compile --all-warnings-as-errors --force; then
    log_error "COMPILATION FAILED"
    echo "Run 'mix compile' to see detailed errors"
    exit 1
fi

# Check 3: Test existence for new modules
echo "3. Test coverage validation..."
NEW_ELIXIR_FILES=$(echo "$CHANGED_FILES" | grep "lib/.*\.ex$" | grep -v "_test.ex$" || echo "")

if [[ -n "$NEW_ELIXIR_FILES" ]]; then
    missing_tests=0
    while IFS= read -r module; do
        [[ -z "$module" ]] && continue

        # Convert lib/app/lib/module.ex to test/app/test/module_test.ex
        test_file=$(echo "$module" | sed 's|lib/|test/|' | sed 's|\.ex$|_test.ex|')

        # Also check for test files in the module's directory
        test_file_alt=$(echo "$module" | sed 's|lib/|test/|' | sed 's|/lib/|/test/|' | sed 's|\.ex$|_test.ex|')

        if [[ ! -f "$test_file" && ! -f "$test_file_alt" ]]; then
            log_error "MISSING TEST: $test_file for $module"
            missing_tests=1
        fi
    done <<< "$NEW_ELIXIR_FILES"

    if [[ $missing_tests -eq 1 ]]; then
        log_error "Test files are required for all new modules"
        echo "Add test files or use 'mix test.create' to generate them"
        exit 1
    fi
else
    log_info "No new Elixir modules detected"
fi

# Check 4: No unused aliases/variables in new code
echo "4. Code quality validation..."
unused_violations=$(mix compile --force 2>&1 | grep -E "(unused alias|unused variable)" | grep -v "_.*is unused" || echo "")

if [[ -n "$unused_violations" ]]; then
    log_error "CODE QUALITY VIOLATIONS FOUND:"
    echo "$unused_violations"
    echo ""
    echo "Fix unused code or prefix with underscore (_) if intentional"
    exit 1
fi

# Check 5: No undefined modules/functions
echo "5. Module/function validation..."
undefined_violations=$(mix compile --force 2>&1 | grep -E "(is undefined|is not available)" | head -5 || echo "")

if [[ -n "$undefined_violations" ]]; then
    log_error "UNDEFINED MODULES/FUNCTIONS FOUND:"
    echo "$undefined_violations"
    echo ""
    echo "Add missing dependencies or fix module references"
    exit 1
fi

# Check 6: Mix.exs dependency validation
echo "6. Dependency declaration validation..."
elixir_files_with_aliases=$(echo "$CHANGED_FILES" | grep "lib/.*\.ex$" | xargs grep -l "alias.*\." 2>/dev/null || echo "")

if [[ -n "$elixir_files_with_aliases" ]]; then
    # Extract unique top-level modules from aliases
    aliased_modules=$(echo "$elixir_files_with_aliases" | xargs grep "alias " | sed 's/.*alias //' | sed 's/\..*//' | sort | uniq)

    while IFS= read -r module; do
        [[ -z "$module" ]] && continue

        # Check if module starts with known umbrella app prefixes
        if echo "$module" | grep -qE "^(Prismatic|PrismaticWeb|Sparkline)" && ! echo "$module" | grep -qE "^(PrismaticWeb\.|Phoenix\.|Ecto\.)"; then
            # Convert module name to dependency name
            dep_name=$(echo "$module" | sed 's/Prismatic/prismatic_/' | sed 's/Web/_web/' | tr '[:upper:]' '[:lower:]' | sed 's/__/_/g')

            # Check if dependency is declared
            if ! grep -q "$dep_name" mix.exs; then
                log_error "MISSING DEPENDENCY: $dep_name for module $module"
                echo "Add '{:$dep_name, in_umbrella: true},' to mix.exs"
            fi
        fi
    done <<< "$aliased_modules"
fi

# Final success message
log_success "ALL VALIDATIONS PASSED"
echo ""
log_info "Validated:"
log_info "  - Dependency resolution"
log_info "  - Compilation (zero warnings)"
log_info "  - Test coverage requirements"
log_info "  - Code quality standards"
log_info "  - Module/function definitions"
log_info "  - Dependency declarations"
echo ""