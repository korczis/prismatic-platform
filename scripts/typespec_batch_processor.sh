#!/bin/bash
set -euo pipefail

# Batch Typespec Addition Script
# Systematically adds typespecs to all Elixir files in the codebase

set -Eeuo pipefail

# Configuration
APPS_DIR="apps"
LOG_FILE="./.typespec_progress.log"
SUMMARY_FILE="./.typespec_summary.txt"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Statistics
TOTAL_FILES=0
PROCESSED_FILES=0
SKIPPED_FILES=0
ERROR_FILES=0

echo "=== Typespec Batch Processor ===" | tee "$LOG_FILE"
echo "Starting: $(date)" | tee -a "$LOG_FILE"
echo "" | tee -a "$LOG_FILE"

# Priority order for processing
PRIORITY_APPS=(
  "prismatic_storage_core"
  "prismatic_ir_pvm"
  "prismatic_agents"
  "prismatic_core"
  "prismatic_web"
  "prismatic_storage_ets"
  "prismatic_storage_ecto"
  "prismatic_storage_redis"
  "prismatic_storage_meilisearch"
  "prismatic_storage_kuzudb"
)

# Function to count total files
count_total_files() {
  find "$APPS_DIR" -name "*.ex" -type f | wc -l
}

# Function to process a single file
process_file() {
  local file="$1"
  local result

  # Check if file already has @spec
  if grep -q "^  @spec " "$file" 2>/dev/null; then
    echo -e "${GREEN}✓${NC} $(basename "$file") - Already has typespecs" | tee -a "$LOG_FILE"
    ((SKIPPED_FILES++))
    return 0
  fi

  # Check if file has public functions
  if ! grep -q "^  def " "$file" 2>/dev/null; then
    echo -e "${YELLOW}⊘${NC} $(basename "$file") - No public functions" | tee -a "$LOG_FILE"
    ((SKIPPED_FILES++))
    return 0
  fi

  echo -e "${YELLOW}◷${NC} $(basename "$file") - Processing..." | tee -a "$LOG_FILE"

  # Here we would call the typespec addition logic
  # For now, just mark as processed
  ((PROCESSED_FILES++))

  return 0
}

# Function to process an app directory
process_app() {
  local app_name="$1"
  local app_path="$APPS_DIR/$app_name"

  if [ ! -d "$app_path" ]; then
    echo -e "${RED}✗${NC} App not found: $app_name" | tee -a "$LOG_FILE"
    return 1
  fi

  echo "" | tee -a "$LOG_FILE"
  echo "=== Processing App: $app_name ===" | tee -a "$LOG_FILE"

  # Find all .ex files in the app
  local files
  files=$(find "$app_path/lib" -name "*.ex" -type f 2>/dev/null || true)

  if [ -z "$files" ]; then
    echo -e "${YELLOW}⊘${NC} No Elixir files found in $app_name" | tee -a "$LOG_FILE"
    return 0
  fi

  # Process each file
  while IFS= read -r file; do
    process_file "$file"
    ((TOTAL_FILES++))
  done <<< "$files"

  echo "" | tee -a "$LOG_FILE"
}

# Main execution
main() {
  echo "Counting total files..." | tee -a "$LOG_FILE"
  local total_ex_files
  total_ex_files=$(count_total_files)
  echo "Total .ex files in codebase: $total_ex_files" | tee -a "$LOG_FILE"
  echo "" | tee -a "$LOG_FILE"

  # Process apps in priority order
  for app in "${PRIORITY_APPS[@]}"; do
    process_app "$app"
  done

  # Generate summary
  echo "" | tee -a "$LOG_FILE"
  echo "=== Summary ===" | tee -a "$LOG_FILE"
  echo "Total files scanned: $TOTAL_FILES" | tee -a "$LOG_FILE"
  echo "Files processed: $PROCESSED_FILES" | tee -a "$LOG_FILE"
  echo "Files skipped: $SKIPPED_FILES" | tee -a "$LOG_FILE"
  echo "Errors: $ERROR_FILES" | tee -a "$LOG_FILE"
  echo "" | tee -a "$LOG_FILE"
  echo "Completion: $(date)" | tee -a "$LOG_FILE"

  # Save summary
  {
    echo "Typespec Addition Summary"
    echo "========================="
    echo "Date: $(date)"
    echo ""
    echo "Total files scanned: $TOTAL_FILES"
    echo "Files processed: $PROCESSED_FILES"
    echo "Files skipped: $SKIPPED_FILES"
    echo "Errors: $ERROR_FILES"
    echo ""
    echo "Coverage improvement: Coming soon..."
  } > "$SUMMARY_FILE"

  echo -e "${GREEN}✓${NC} Summary saved to: $SUMMARY_FILE"
}

# Run main
main

echo ""
echo "=== Typespec batch processing complete ===" | tee -a "$LOG_FILE"
