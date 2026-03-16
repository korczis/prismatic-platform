#!/bin/bash
set -euo pipefail

# RDME (README Documentation Mandatory Everywhere) Validation Script
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Version: 1.1.0
#
# Validates README.md presence and bidirectional linking across the entire repository.
# Optimized for large repositories (47K+ tracked files).
#
# Usage:
#   scripts/validate-rdme.sh                    # Full validation
#   scripts/validate-rdme.sh --coverage         # Coverage report only
#   scripts/validate-rdme.sh --missing          # List missing READMEs only
#   scripts/validate-rdme.sh --links            # Link validation only
#   scripts/validate-rdme.sh --generate         # Generate template READMEs for missing dirs

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BLUE='\033[0;34m'
NC='\033[0m'

MODE="${1:-full}"

echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}📖 RDME Doctrine Validation${NC}"
echo -e "${CYAN}Authority: ARCHER SUPREME (COSMIC CLEARANCE)${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Excluded directory patterns (grep -E pattern for filtering)
EXCLUDE_REGEX='(_build|deps/|node_modules|\.elixir_ls|\.git/|\.cache|\.venv|\.idea|\.vscode|\.zed|\.kilocode|/tmp/|cover/|\.pack/|\.wave2_pending|\.deploy-checkpoints|\.aide|\.DS_Store)'

# ============================================================
# Collect unique tracked directories efficiently
# ============================================================
echo "🔍 Scanning repository for tracked directories..."

# Use sed to extract directory names, much faster than xargs dirname
TMPFILE=$(mktemp)
git ls-files 2>/dev/null | sed 's|/[^/]*$||' | sort -u | grep -vE "$EXCLUDE_REGEX" | grep -v '^\.' > "$TMPFILE" 2>/dev/null || true

# Also get first-level directories (direct children of root with tracked files)
git ls-files 2>/dev/null | sed 's|/[^/]*$||' | sort -u | grep -vE "$EXCLUDE_REGEX" | grep '^\.' | grep -v '^\.\.' >> "$TMPFILE" 2>/dev/null || true

# Re-sort and deduplicate
sort -u "$TMPFILE" -o "$TMPFILE"

TOTAL_DIRS=0
HAS_README=0
MISSING_README=0
NO_PARENT_LINK=0
NO_CHILD_LINKS=0
EMPTY_READMES=0

MISSING_LIST=""
NO_PARENT_LIST=""
NO_CHILD_LIST=""

# ============================================================
# Check for .rdme-exempt markers
# ============================================================
is_exempt() {
    local path="$1"
    local check_dir="$path"
    while [[ "$check_dir" != "." && "$check_dir" != "/" && -n "$check_dir" ]]; do
        if [[ -f "$check_dir/.rdme-exempt" ]]; then
            return 0
        fi
        check_dir=$(dirname "$check_dir")
    done
    return 1
}

# ============================================================
# Main scan - only check unique parent directories (depth 1-2)
# For performance, we check directories that directly contain files,
# not every nested subdirectory path segment
# ============================================================
while IFS= read -r dir; do
    # Skip empty lines and root
    if [[ -z "$dir" || "$dir" == "." ]]; then
        continue
    fi

    # Skip exempt directories
    if is_exempt "$dir"; then
        continue
    fi

    TOTAL_DIRS=$((TOTAL_DIRS + 1))

    if [[ -f "$dir/README.md" ]]; then
        HAS_README=$((HAS_README + 1))

        # Only do content checks for --links or full mode
        if [[ "$MODE" == "--links" || "$MODE" == "full" ]]; then
            content=$(cat "$dir/README.md" 2>/dev/null || true)

            # Empty check
            if [[ -z "$(echo "$content" | tr -d '[:space:]')" ]]; then
                EMPTY_READMES=$((EMPTY_READMES + 1))
                continue
            fi

            # Parent link check
            if ! echo "$content" | grep -qiE '\.\./README\.md|parent.*direct|up.*direct|back.*to' 2>/dev/null; then
                NO_PARENT_LINK=$((NO_PARENT_LINK + 1))
                if [[ $NO_PARENT_LINK -le 30 ]]; then
                    NO_PARENT_LIST="${NO_PARENT_LIST}\n  ${YELLOW}⚠️  $dir/README.md${NC} - no parent directory link"
                fi
            fi

            # Child link check - only check immediate children with READMEs
            child_with_readme=0
            child_referenced=0
            for child in "$dir"/*/; do
                if [[ -d "$child" && -f "$child/README.md" ]]; then
                    child_with_readme=$((child_with_readme + 1))
                    child_name=$(basename "$child")
                    if echo "$content" | grep -qF "$child_name" 2>/dev/null; then
                        child_referenced=$((child_referenced + 1))
                    fi
                fi
            done
            if [[ $child_with_readme -gt 0 && $child_referenced -lt $child_with_readme ]]; then
                missing_count=$((child_with_readme - child_referenced))
                NO_CHILD_LINKS=$((NO_CHILD_LINKS + 1))
                if [[ $NO_CHILD_LINKS -le 30 ]]; then
                    NO_CHILD_LIST="${NO_CHILD_LIST}\n  ${YELLOW}⚠️  $dir/README.md${NC} - missing $missing_count child dir references"
                fi
            fi
        fi
    else
        MISSING_README=$((MISSING_README + 1))
        if [[ $MISSING_README -le 50 ]]; then
            MISSING_LIST="${MISSING_LIST}\n  ${RED}❌ $dir/${NC}"
        fi
    fi
done < "$TMPFILE"

rm -f "$TMPFILE"

# ============================================================
# Coverage Report
# ============================================================
if [[ "$MODE" == "--coverage" || "$MODE" == "full" ]]; then
    echo ""
    echo -e "${CYAN}📊 README Coverage Report${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    if [[ $TOTAL_DIRS -gt 0 ]]; then
        COVERAGE=$((HAS_README * 100 / TOTAL_DIRS))
    else
        COVERAGE=0
    fi

    echo "  Total tracked directories: $TOTAL_DIRS"
    echo "  Directories with README.md: $HAS_README"
    echo "  Directories missing README.md: $MISSING_README"
    echo "  Empty READMEs: $EMPTY_READMES"
    echo "  Missing parent links: $NO_PARENT_LINK"
    echo "  Missing child links: $NO_CHILD_LINKS"
    echo ""

    if [[ $COVERAGE -ge 90 ]]; then
        echo -e "  Coverage: ${GREEN}${COVERAGE}%${NC} (EXCELLENT)"
    elif [[ $COVERAGE -ge 70 ]]; then
        echo -e "  Coverage: ${YELLOW}${COVERAGE}%${NC} (GOOD)"
    elif [[ $COVERAGE -ge 50 ]]; then
        echo -e "  Coverage: ${YELLOW}${COVERAGE}%${NC} (NEEDS IMPROVEMENT)"
    else
        echo -e "  Coverage: ${RED}${COVERAGE}%${NC} (CRITICAL)"
    fi
fi

# ============================================================
# Missing READMEs
# ============================================================
if [[ "$MODE" == "--missing" || "$MODE" == "full" ]]; then
    if [[ $MISSING_README -gt 0 ]]; then
        echo ""
        echo -e "${RED}📁 Directories Missing README.md ($MISSING_README):${NC}"
        echo -e "$MISSING_LIST"
        if [[ $MISSING_README -gt 50 ]]; then
            echo -e "  ... and $((MISSING_README - 50)) more"
        fi
    fi
fi

# ============================================================
# Link Validation
# ============================================================
if [[ "$MODE" == "--links" || "$MODE" == "full" ]]; then
    if [[ $NO_PARENT_LINK -gt 0 ]]; then
        echo ""
        echo -e "${YELLOW}🔗 READMEs Missing Parent Links ($NO_PARENT_LINK):${NC}"
        echo -e "$NO_PARENT_LIST"
        if [[ $NO_PARENT_LINK -gt 30 ]]; then
            echo -e "  ... and $((NO_PARENT_LINK - 30)) more"
        fi
    fi

    if [[ $NO_CHILD_LINKS -gt 0 ]]; then
        echo ""
        echo -e "${YELLOW}🔗 READMEs Missing Child Directory Links ($NO_CHILD_LINKS):${NC}"
        echo -e "$NO_CHILD_LIST"
        if [[ $NO_CHILD_LINKS -gt 30 ]]; then
            echo -e "  ... and $((NO_CHILD_LINKS - 30)) more"
        fi
    fi
fi

# ============================================================
# Generate Missing READMEs (template mode)
# ============================================================
if [[ "$MODE" == "--generate" ]]; then
    echo ""
    echo -e "${MAGENTA}📝 Generating template READMEs for missing directories...${NC}"

    GENERATED=0

    # Re-scan for missing directories
    GEN_TMPFILE=$(mktemp)
    git ls-files 2>/dev/null | sed 's|/[^/]*$||' | sort -u | grep -vE "$EXCLUDE_REGEX" > "$GEN_TMPFILE" 2>/dev/null || true

    while IFS= read -r dir; do
        if [[ -z "$dir" || "$dir" == "." ]]; then
            continue
        fi
        if is_exempt "$dir"; then
            continue
        fi
        if [[ -f "$dir/README.md" ]]; then
            continue
        fi

        dir_name=$(basename "$dir")
        parent_name=$(dirname "$dir")
        title=$(echo "$dir_name" | sed 's/_/ /g; s/-/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2))}1')

        # Build child links
        children=""
        for child in "$dir"/*/; do
            if [[ -d "$child" && -f "$child/README.md" ]]; then
                child_base=$(basename "$child")
                children="${children}\n- [$child_base](./$child_base/README.md)"
            fi
        done

        # Generate template
        cat > "$dir/README.md" << TEMPLATE
# $title

> TODO: Add description of this directory's purpose.

## Navigation

- **Parent**: [$parent_name](../README.md)
TEMPLATE

        if [[ -n "$children" ]]; then
            echo -e "\n## Child Directories\n$children" >> "$dir/README.md"
        fi

        GENERATED=$((GENERATED + 1))
        echo -e "  ${GREEN}✅ Generated: $dir/README.md${NC}"
    done < "$GEN_TMPFILE"

    rm -f "$GEN_TMPFILE"

    echo ""
    echo -e "${GREEN}Generated $GENERATED template READMEs${NC}"
    echo -e "${YELLOW}NOTE: Generated READMEs contain TODO markers - fill in descriptions.${NC}"
fi

# ============================================================
# Final Summary
# ============================================================
echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
TOTAL_ISSUES=$((MISSING_README + EMPTY_READMES + NO_PARENT_LINK + NO_CHILD_LINKS))
if [[ $TOTAL_ISSUES -eq 0 ]]; then
    echo -e "${GREEN}✅ RDME validation passed - all directories documented with bidirectional links${NC}"
else
    echo -e "${YELLOW}📖 RDME Summary: $TOTAL_ISSUES total findings${NC}"
    echo -e "   Missing READMEs: $MISSING_README | Empty: $EMPTY_READMES | No parent link: $NO_PARENT_LINK | No child links: $NO_CHILD_LINKS"
    echo -e "   Run: ${BLUE}scripts/validate-rdme.sh --generate${NC} to create template READMEs"
fi
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
