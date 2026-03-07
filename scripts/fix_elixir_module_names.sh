#!/bin/bash
set -euo pipefail

# European OSINT Sources - Elixir Module Name Fix Script
# Purpose: Fix invalid Elixir module names containing hyphens, special characters
# Classification: Source Code Quality Enhancement

set -Eeuo pipefail

BASE_PATH=".claude/knowledge/06-osint/27k-sources"
BACKUP_DIR=".claude/backups/osint-module-name-fixes-$(date +%Y%m%d_%H%M%S)"
LOG_FILE="tmp/self/reports/elixir-module-name-fixes-$(date +%Y%m%d_%H%M%S).log"

echo "=== Elixir Module Name Fix Script ==="
echo "Timestamp: $(date)"
echo "Base Path: $BASE_PATH"
echo "Backup Dir: $BACKUP_DIR"
echo "Log File: $LOG_FILE"
echo

# Create backup and log directories
mkdir -p "$BACKUP_DIR"
mkdir -p "tmp/self/reports"

# Initialize log
{
  echo "=== Elixir Module Name Fix Log ==="
  echo "Timestamp: $(date)"
  echo "Base Path: $BASE_PATH"
  echo
} > "$LOG_FILE"

# Function to sanitize module names
sanitize_module_name() {
  local original="$1"
  local sanitized="$original"

  # Remove hyphens
  sanitized="${sanitized//-/}"

  # Remove special characters (keep only alphanumeric)
  sanitized=$(echo "$sanitized" | sed 's/[^a-zA-Z0-9]//g')

  # Ensure it starts with uppercase
  sanitized="$(echo "${sanitized:0:1}" | tr '[:lower:]' '[:upper:]')${sanitized:1}"

  echo "$sanitized"
}

# Find all files with Elixir code blocks
echo "🔍 Searching for files with Elixir module definitions..."

file_count=0
fix_count=0

while IFS= read -r -d '' file; do
  # Skip README files
  if [[ "$file" == *"README.md" ]]; then
    continue
  fi

  # Check if file contains defmodule with potentially invalid names
  if grep -q 'defmodule.*-' "$file" 2>/dev/null; then
    ((file_count++))

    echo "📄 Processing: $file"

    # Backup original file
    backup_file="$BACKUP_DIR/${file#$BASE_PATH/}"
    backup_dir=$(dirname "$backup_file")
    mkdir -p "$backup_dir"
    cp "$file" "$backup_file"

    # Extract and fix module names
    temp_file="${file}.tmp"
    cp "$file" "$temp_file"

    # Find all defmodule statements with hyphens or special characters
    while IFS= read -r line; do
      if echo "$line" | grep -q 'defmodule.*-'; then
        # Extract module name
        module_name=$(echo "$line" | sed -n 's/.*defmodule \([^ ]*\) do/\1/p')

        if [ -n "$module_name" ]; then
          # Get the last part after the last dot
          last_part=$(echo "$module_name" | awk -F'.' '{print $NF}')

          # Sanitize the last part
          sanitized_part=$(sanitize_module_name "$last_part")

          # Create new module name
          if [[ "$module_name" == *.* ]]; then
            prefix=$(echo "$module_name" | sed 's/\.[^.]*$//')
            new_module_name="${prefix}.${sanitized_part}"
          else
            new_module_name="$sanitized_part"
          fi

          # Replace in file
          sed -i.bak "s/defmodule $module_name do/defmodule $new_module_name do/g" "$temp_file"

          echo "  ✅ Fixed: $module_name → $new_module_name"
          echo "  File: $file" >> "$LOG_FILE"
          echo "  Original: $module_name" >> "$LOG_FILE"
          echo "  Fixed: $new_module_name" >> "$LOG_FILE"
          echo >> "$LOG_FILE"

          ((fix_count++))
        fi
      fi
    done < <(grep 'defmodule.*-' "$file")

    # Move temp file to original
    mv "$temp_file" "$file"
    rm -f "${temp_file}.bak"
  fi
done < <(find "$BASE_PATH" -type f -name "*.md" -print0)

echo
echo "=== Summary ==="
echo "Files Processed: $file_count"
echo "Modules Fixed: $fix_count"
echo "Backup Location: $BACKUP_DIR"
echo "Log File: $LOG_FILE"
echo

# Verify fixes
echo "🔍 Verifying fixes..."
remaining_issues=$(find "$BASE_PATH" -type f -name "*.md" -exec grep -l 'defmodule.*-' {} \; | wc -l)

if [ "$remaining_issues" -eq 0 ]; then
  echo "✅ All module name issues resolved!"
else
  echo "⚠️  $remaining_issues files still have potential issues (may be false positives)"
fi

echo
echo "✅ Script complete!"

# Summary to log
{
  echo
  echo "=== Summary ==="
  echo "Files Processed: $file_count"
  echo "Modules Fixed: $fix_count"
  echo "Timestamp: $(date)"
} >> "$LOG_FILE"
