#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Configuration
PROJECT_ID="74495585"
DRY_RUN="${DRY_RUN:-false}"

# Milestone IDs (from previous creation)
declare -A MILESTONES
MILESTONES["prismatic_web"]="6246833"
MILESTONES["prismatic"]="6246834"
MILESTONES["prismatic_claude"]="6246835"
MILESTONES["prismatic_ir_pvm"]="6246836"
MILESTONES["prismatic_osint_sources"]="6246837"
MILESTONES["prismatic_storage"]="6246838"
MILESTONES["prismatic_credo"]="6246839"
MILESTONES["prismatic_core"]="6246840"
MILESTONES["prismatic_tracking"]="6246841"
MILESTONES["prismatic_bifurcation"]="6246842"
MILESTONES["prismatic_mcp"]="6246843"
MILESTONES["prismatic_agents"]="6246844"
MILESTONES["prismatic_osint_core"]="6246845"
MILESTONES["prismatic_cer"]="6246846"
MILESTONES["prismatic_browser"]="6246847"
MILESTONES["prismatic_detection_engine"]="6246848"
MILESTONES["prismatic_dark"]="6246849"
MILESTONES["prismatic_storage_core"]="6246850"
MILESTONES["prismatic_ir_pvm_web"]="6246851"
MILESTONES["prismatic_compliance"]="6246852"

# Labels for issue types
LABELS_PLACEHOLDER="placeholder,implementation-needed,priority::high"
LABELS_STUB="stub,implementation-needed,priority::high"
LABELS_TODO="technical-debt,todo,priority::medium"
LABELS_MOCK="mock,implementation-needed,priority::high"

create_issue() {
  local title="$1"
  local description="$2"
  local labels="$3"
  local milestone_id="$4"
  local app_name="$5"

  if [ "$DRY_RUN" = "true" ]; then
    echo "[DRY RUN] Would create issue: $title"
    return
  fi

  # Create the issue
  result=$(glab api --method POST "projects/$PROJECT_ID/issues" \
    -f "title=$title" \
    -f "description=$description" \
    -f "labels=$labels,$app_name" \
    -f "milestone_id=$milestone_id" \
    2>/dev/null)

  issue_id=$(echo "$result" | jq -r '.iid // "error"')
  echo "Created issue #$issue_id: $title"
}

process_app() {
  local app_name="$1"
  local app_path="apps/$app_name"
  local milestone_id="${MILESTONES[$app_name]}"

  if [ -z "$milestone_id" ]; then
    echo "Warning: No milestone found for $app_name"
    return
  fi

  echo "=== Processing $app_name (Milestone: $milestone_id) ==="

  # Process placeholders
  while IFS=: read -r file line content; do
    if [ -n "$file" ]; then
      rel_file=$(echo "$file" | sed "s|$app_path/||")
      title="[$app_name] Implement placeholder: $rel_file:$line"
      description="## Missing Implementation

**File**: \`$file\`
**Line**: $line

### Current Code
\`\`\`elixir
$content
\`\`\`

### Required Action
Replace placeholder implementation with production-ready code.

### Acceptance Criteria
- [ ] Real implementation replaces placeholder
- [ ] Full test coverage added
- [ ] Documentation updated
- [ ] No compilation warnings"

      create_issue "$title" "$description" "$LABELS_PLACEHOLDER" "$milestone_id" "$app_name"
    fi
  done < <(grep -rn -E "placeholder|Placeholder" "$app_path/lib" 2>/dev/null | grep -v "placeholder-gray" | grep -v "dark:placeholder" | head -50)

  # Process stubs
  while IFS=: read -r file line content; do
    if [ -n "$file" ]; then
      rel_file=$(echo "$file" | sed "s|$app_path/||")
      # Skip stub files themselves and documentation
      if [[ "$file" != *"/stub.ex" ]] && [[ "$file" != *".md" ]]; then
        title="[$app_name] Replace stub: $rel_file:$line"
        description="## Stub Implementation Needs Replacement

**File**: \`$file\`
**Line**: $line

### Current Code
\`\`\`elixir
$content
\`\`\`

### Required Action
Replace stub with production implementation.

### Acceptance Criteria
- [ ] Production implementation replaces stub
- [ ] Full test coverage added
- [ ] Integration tests pass
- [ ] Documentation updated"

        create_issue "$title" "$description" "$LABELS_STUB" "$milestone_id" "$app_name"
      fi
    fi
  done < <(grep -rn -E "stub|Stub" "$app_path/lib" 2>/dev/null | grep -v "Stub.ex" | grep -v ".md:" | head -30)

  # Process TODOs
  while IFS=: read -r file line content; do
    if [ -n "$file" ]; then
      rel_file=$(echo "$file" | sed "s|$app_path/||")
      # Skip markdown files and UI text containing "TODO"
      if [[ "$file" != *".md" ]] && [[ "$content" != *"title="* ]]; then
        title="[$app_name] Complete TODO: $rel_file:$line"
        description="## TODO Item

**File**: \`$file\`
**Line**: $line

### Current Code
\`\`\`elixir
$content
\`\`\`

### Required Action
Complete the TODO item with proper implementation.

### Acceptance Criteria
- [ ] TODO item completed
- [ ] Tests added for new functionality
- [ ] TODO comment removed
- [ ] Documentation updated if needed"

        create_issue "$title" "$description" "$LABELS_TODO" "$milestone_id" "$app_name"
      fi
    fi
  done < <(grep -rn "TODO\|FIXME" "$app_path/lib" 2>/dev/null | grep -v ".md:" | head -30)

  # Process mocks (only in non-test directories)
  while IFS=: read -r file line content; do
    if [ -n "$file" ]; then
      rel_file=$(echo "$file" | sed "s|$app_path/||")
      # Skip test files and markdown
      if [[ "$file" != *"_test.exs" ]] && [[ "$file" != *".md" ]] && [[ "$file" != *"/test/"* ]]; then
        title="[$app_name] Replace mock: $rel_file:$line"
        description="## Mock Implementation Needs Replacement

**File**: \`$file\`
**Line**: $line

### Current Code
\`\`\`elixir
$content
\`\`\`

### Required Action
Replace mock with real implementation.

### Acceptance Criteria
- [ ] Real implementation replaces mock
- [ ] Full test coverage added
- [ ] Integration tests pass
- [ ] Documentation updated"

        create_issue "$title" "$description" "$LABELS_MOCK" "$milestone_id" "$app_name"
      fi
    fi
  done < <(grep -rn -E "mock|Mock" "$app_path/lib" 2>/dev/null | grep -v ".md:" | grep -v "mocked" | head -30)
}

# Main execution
echo "Starting granular issue creation..."
echo "Project ID: $PROJECT_ID"
echo "Dry Run: $DRY_RUN"
echo ""

# Process apps in priority order
for app in prismatic_web prismatic prismatic_claude prismatic_ir_pvm prismatic_osint_sources prismatic_storage prismatic_core prismatic_mcp prismatic_agents; do
  if [ -d "apps/$app" ]; then
    process_app "$app"
    echo ""
  fi
done

echo "Issue creation complete!"
