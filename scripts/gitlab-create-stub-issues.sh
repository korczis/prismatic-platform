#!/bin/bash
set -euo pipefail
#
# GitLab Stub Issue Creation Script
# Reads approved categories from YAML and creates GitLab issues
#
# Usage: ./scripts/gitlab-create-stub-issues.sh [--dry-run] [--category NAME]
#
# Prerequisites:
#   - glab CLI authenticated
#   - yq installed (brew install yq)
#

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
YAML_FILE="$PROJECT_ROOT/.claude/issues/stub-categories-batch.yaml"
MILESTONE_ID="17"
DRY_RUN=false
CATEGORY_FILTER=""
DELAY_MS=100

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --category)
            CATEGORY_FILTER="$2"
            shift 2
            ;;
        --delay)
            DELAY_MS="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--dry-run] [--category NAME] [--delay MS]"
            exit 1
            ;;
    esac
done

# Check prerequisites
if ! command -v yq &> /dev/null; then
    echo "Error: yq is required. Install with: brew install yq"
    exit 1
fi

if ! command -v glab &> /dev/null; then
    echo "Error: glab is required. Install with: brew install glab"
    exit 1
fi

if [ ! -f "$YAML_FILE" ]; then
    echo "Error: YAML file not found: $YAML_FILE"
    exit 1
fi

echo "=========================================="
echo "GitLab Stub Issue Creator"
echo "=========================================="
echo "YAML File: $YAML_FILE"
echo "Milestone ID: $MILESTONE_ID"
echo "Dry Run: $DRY_RUN"
echo "Category Filter: ${CATEGORY_FILTER:-all}"
echo "Delay: ${DELAY_MS}ms"
echo "=========================================="
echo ""

# Count categories
TOTAL_CATEGORIES=$(yq '.categories | length' "$YAML_FILE")
APPROVED_COUNT=0
CREATED_COUNT=0

echo "Found $TOTAL_CATEGORIES categories in YAML file"
echo ""

# Process each category
for i in $(seq 0 $((TOTAL_CATEGORIES - 1))); do
    ID=$(yq ".categories[$i].id" "$YAML_FILE")
    APPROVED=$(yq ".categories[$i].approved" "$YAML_FILE")
    TITLE=$(yq ".categories[$i].title" "$YAML_FILE")

    # Apply category filter
    if [ -n "$CATEGORY_FILTER" ] && [ "$ID" != "$CATEGORY_FILTER" ]; then
        continue
    fi

    echo "[$((i + 1))/$TOTAL_CATEGORIES] Category: $ID"
    echo "  Title: $TITLE"
    echo "  Approved: $APPROVED"

    if [ "$APPROVED" != "true" ]; then
        echo "  Status: SKIPPED (not approved)"
        echo ""
        continue
    fi

    APPROVED_COUNT=$((APPROVED_COUNT + 1))

    # Extract labels as comma-separated string
    LABELS=$(yq ".categories[$i].labels | join(\",\")" "$YAML_FILE")

    # Extract description (multiline)
    DESCRIPTION=$(yq ".categories[$i].description" "$YAML_FILE")

    echo "  Labels: $LABELS"

    if [ "$DRY_RUN" = true ]; then
        echo "  Status: WOULD CREATE (dry-run mode)"
        echo ""
        echo "  --- Preview ---"
        echo "  Title: $TITLE"
        echo "  Labels: $LABELS"
        echo "  Milestone: $MILESTONE_ID"
        echo "  Description length: ${#DESCRIPTION} chars"
        echo "  -----------------"
    else
        echo "  Creating issue..."

        # Create issue using glab
        RESULT=$(glab issue create \
            --title "$TITLE" \
            --description "$DESCRIPTION" \
            --label "$LABELS" \
            --milestone "$MILESTONE_ID" \
            --yes 2>&1)

        if [ $? -eq 0 ]; then
            ISSUE_URL=$(echo "$RESULT" | grep -o 'https://[^ ]*' | head -1)
            echo "  Status: CREATED"
            echo "  URL: $ISSUE_URL"
            CREATED_COUNT=$((CREATED_COUNT + 1))
        else
            echo "  Status: FAILED"
            echo "  Error: $RESULT"
        fi

        # Rate limiting delay
        sleep "$(echo "scale=3; $DELAY_MS / 1000" | bc)"
    fi

    echo ""
done

echo "=========================================="
echo "Summary"
echo "=========================================="
echo "Total Categories: $TOTAL_CATEGORIES"
echo "Approved: $APPROVED_COUNT"
if [ "$DRY_RUN" = true ]; then
    echo "Would Create: $APPROVED_COUNT"
else
    echo "Created: $CREATED_COUNT"
fi
echo "=========================================="

if [ "$DRY_RUN" = true ]; then
    echo ""
    echo "This was a dry run. To create issues, run without --dry-run:"
    echo "  $0"
fi
