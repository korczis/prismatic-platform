#!/bin/bash
set -euo pipefail

# ARCHER SUPREME Atomic Issues GitLab Sync Script
# Synchronizes all atomic gap analysis issues to GitLab with proper labels and metadata

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
TMP_DIR="$PROJECT_ROOT/tmp"

echo "🏆 ARCHER SUPREME - Atomic Issues GitLab Sync"
echo "============================================="

# Check GitLab configuration
if [[ -z "${GITLAB_TOKEN:-}" ]]; then
    echo "❌ GITLAB_TOKEN environment variable not set"
    echo "Please set GITLAB_TOKEN in .envrc.local"
    exit 1
fi

if [[ -z "${GITLAB_PROJECT_ID:-}" ]]; then
    echo "❌ GITLAB_PROJECT_ID environment variable not set"
    echo "Please set GITLAB_PROJECT_ID in .envrc.local"
    exit 1
fi

# Find all atomic issue JSON files
ATOMIC_ISSUES=($(ls "$TMP_DIR"/atomic_issue_*.json | sort))

if [[ ${#ATOMIC_ISSUES[@]} -eq 0 ]]; then
    echo "❌ No atomic issues found in $TMP_DIR"
    exit 1
fi

echo "📋 Found ${#ATOMIC_ISSUES[@]} atomic issues to sync"
echo ""

# Function to create GitLab issue
create_gitlab_issue() {
    local issue_file="$1"
    local issue_number=$(basename "$issue_file" .json | sed 's/atomic_issue_//')

    echo "🔄 Processing Issue #$issue_number: $(basename "$issue_file")"

    # Extract issue data using jq
    local title=$(jq -r '.title' "$issue_file")
    local description=$(jq -r '.description' "$issue_file")
    local labels=$(jq -r '.labels | join(",")' "$issue_file")
    local due_date=$(jq -r '.due_date // empty' "$issue_file")

    echo "   📝 Title: $title"
    echo "   🏷️  Labels: $labels"
    echo "   📅 Due: ${due_date:-"Not set"}"

    # Create GitLab API payload
    local api_data=$(jq -n \
        --arg title "$title" \
        --arg description "$description" \
        --arg labels "$labels" \
        --arg due_date "${due_date:-null}" \
        '{
            title: $title,
            description: $description,
            labels: $labels,
            due_date: (if $due_date == "null" then null else $due_date end)
        }')

    # Submit to GitLab
    local response=$(curl -s -X POST \
        "https://gitlab.com/api/v4/projects/$GITLAB_PROJECT_ID/issues" \
        -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        -H "Content-Type: application/json" \
        -d "$api_data")

    # Check response
    local issue_id=$(echo "$response" | jq -r '.iid // empty')
    local web_url=$(echo "$response" | jq -r '.web_url // empty')

    if [[ -n "$issue_id" ]]; then
        echo "   ✅ Created GitLab Issue #$issue_id"
        echo "   🔗 URL: $web_url"

        # Log successful creation
        echo "$issue_number,$issue_id,$web_url,$(date -u +"%Y-%m-%d %H:%M:%S")" >> "$TMP_DIR/atomic_issues_sync_log.csv"
    else
        echo "   ❌ Failed to create issue"
        echo "   Response: $response" | head -200
        return 1
    fi

    echo ""
}

# Initialize log file
echo "local_issue,gitlab_issue,web_url,created_at" > "$TMP_DIR/atomic_issues_sync_log.csv"

# Process each atomic issue
SUCCESS_COUNT=0
TOTAL_COUNT=${#ATOMIC_ISSUES[@]}

for issue_file in "${ATOMIC_ISSUES[@]}"; do
    if create_gitlab_issue "$issue_file"; then
        ((SUCCESS_COUNT++))
    else
        echo "⚠️  Continuing with next issue..."
    fi

    # Rate limiting - pause between requests
    sleep 2
done

echo "🏆 ARCHER SUPREME Sync Complete"
echo "=============================="
echo "✅ Successfully created: $SUCCESS_COUNT/$TOTAL_COUNT issues"
echo "📋 Sync log: $TMP_DIR/atomic_issues_sync_log.csv"

if [[ $SUCCESS_COUNT -eq $TOTAL_COUNT ]]; then
    echo "🎉 PERFECT SUCCESS - All atomic issues synced to GitLab!"
else
    echo "⚠️  Partial success - Check log for details"
    exit 1
fi

# Display sync summary
echo ""
echo "📊 Sync Summary:"
echo "==============="
cat "$TMP_DIR/atomic_issues_sync_log.csv" | column -t -s ','

# Update AIAD manifest with sync status
if command -v jq >/dev/null; then
    jq --arg sync_time "$(date -u +"%Y-%m-%d %H:%M:%S")" \
       --arg issue_count "$SUCCESS_COUNT" \
       '.atomic_issues_sync = {synced_at: $sync_time, count: ($issue_count | tonumber)}' \
       .aiad/manifest.toml > .aiad/manifest_updated.toml && \
       mv .aiad/manifest_updated.toml .aiad/manifest.toml
fi

echo ""
echo "🔗 GitLab Project: https://gitlab.com/$GITLAB_PROJECT_ID/-/issues"
echo "✨ ARCHER SUPREME Mission: Atomic Issue Creation - COMPLETE"