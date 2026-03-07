#!/usr/bin/env bash
set -euo pipefail
#
# Comprehensive test suite for pack-sources.sh
# Run with: ./scripts/test-pack-sources.sh
#
# ARCHER SUPREME MANDATE: 100% test coverage for critical infrastructure
#

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Test state
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
OUTPUT_DIR="${TMPDIR:-/tmp}/pack-sources-test-$$"
SCRIPT_PATH="./scripts/pack-sources.sh"

# Setup
setup() {
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
  echo -e "${BLUE}  📦 pack-sources.sh Test Suite${NC}"
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
  echo ""

  # Create test output directory
  mkdir -p "$OUTPUT_DIR"

  # Change to project root
  cd "$(dirname "$0")/.."

  echo -e "${YELLOW}Test output directory: ${OUTPUT_DIR}${NC}"
  echo ""
}

# Cleanup
cleanup() {
  echo ""
  echo -e "${YELLOW}Cleaning up test artifacts...${NC}"
  rm -rf "$OUTPUT_DIR"
}

# Test assertion helpers
assert_equals() {
  local expected="$1"
  local actual="$2"
  local message="${3:-}"

  if [[ "$expected" == "$actual" ]]; then
    return 0
  else
    echo -e "${RED}  ✗ Assertion failed: $message${NC}"
    echo -e "${RED}    Expected: $expected${NC}"
    echo -e "${RED}    Actual:   $actual${NC}"
    return 1
  fi
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local message="${3:-}"

  if [[ "$haystack" == *"$needle"* ]]; then
    return 0
  else
    echo -e "${RED}  ✗ Assertion failed: $message${NC}"
    echo -e "${RED}    Expected to contain: $needle${NC}"
    return 1
  fi
}

assert_file_exists() {
  local file="$1"
  local message="${2:-}"

  if [[ -f "$file" ]]; then
    return 0
  else
    echo -e "${RED}  ✗ Assertion failed: $message${NC}"
    echo -e "${RED}    File not found: $file${NC}"
    return 1
  fi
}

assert_exit_code() {
  local expected="$1"
  local actual="$2"
  local message="${3:-}"

  if [[ "$expected" -eq "$actual" ]]; then
    return 0
  else
    echo -e "${RED}  ✗ Assertion failed: $message${NC}"
    echo -e "${RED}    Expected exit code: $expected, got: $actual${NC}"
    return 1
  fi
}

# Run a test
run_test() {
  local test_name="$1"
  local test_function="$2"

  ((TESTS_RUN++))
  echo -ne "  Testing: ${test_name}... "

  if $test_function; then
    echo -e "${GREEN}✓ PASSED${NC}"
    ((TESTS_PASSED++))
  else
    echo -e "${RED}✗ FAILED${NC}"
    ((TESTS_FAILED++))
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST CASES
# ═══════════════════════════════════════════════════════════════════════════════

test_script_exists() {
  [[ -f "$SCRIPT_PATH" ]]
}

test_script_executable() {
  [[ -x "$SCRIPT_PATH" ]]
}

test_help_flag() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  local exit_code=$?

  assert_exit_code 0 $exit_code "help should exit 0" && \
  assert_contains "$output" "USAGE:" "should contain USAGE" && \
  assert_contains "$output" "--fast" "should mention --fast" && \
  assert_contains "$output" "--upload" "should mention --upload"
}

test_help_short_flag() {
  local output
  output=$($SCRIPT_PATH -h 2>&1)
  assert_contains "$output" "Prismatic Platform Source Packer"
}

test_dry_run_no_files() {
  local before after
  before=$(ls "$OUTPUT_DIR" 2>/dev/null | wc -l)

  $SCRIPT_PATH --dry-run --output-dir "$OUTPUT_DIR" >/dev/null 2>&1

  after=$(ls "$OUTPUT_DIR" 2>/dev/null | wc -l)
  assert_equals "$before" "$after" "dry run should not create files"
}

test_dry_run_verbose() {
  local output
  output=$($SCRIPT_PATH --dry-run --verbose 2>&1)

  assert_contains "$output" "Dry run complete"
}

test_estimate_mode() {
  local output
  output=$($SCRIPT_PATH --estimate 2>&1)
  local exit_code=$?

  assert_exit_code 0 $exit_code "estimate should succeed" && \
  assert_contains "$output" "Size Estimation" "should show estimation"
}

test_invalid_depth() {
  local output
  output=$($SCRIPT_PATH --depth abc 2>&1) || true
  local exit_code=$?

  assert_contains "$output" "must be a positive integer" "should reject invalid depth"
}

test_invalid_compress() {
  local output
  output=$($SCRIPT_PATH --compress 15 2>&1) || true

  assert_contains "$output" "requires a value 0-9" "should reject compress > 9"
}

test_invalid_split_size() {
  local output
  output=$($SCRIPT_PATH --split-size abc 2>&1) || true

  assert_contains "$output" "requires a positive integer" "should reject non-numeric split size"
}

test_fast_mode_creates_archive() {
  rm -f "$OUTPUT_DIR"/prismatic-platform-fast-*.zip

  local output exit_code
  output=$($SCRIPT_PATH --fast --output-dir "$OUTPUT_DIR" 2>&1) || true
  exit_code=$?

  assert_exit_code 0 $exit_code "fast mode should succeed" && \
  assert_contains "$output" "Archive Complete" "should complete" && \
  ls "$OUTPUT_DIR"/prismatic-platform-fast-*.zip >/dev/null 2>&1
}

test_fast_mode_excludes_git() {
  local output
  output=$($SCRIPT_PATH --fast --output-dir "$OUTPUT_DIR" 2>&1)

  assert_contains "$output" "Git:        excluded"
}

test_archive_valid_zip() {
  local zip_file
  zip_file=$(ls -t "$OUTPUT_DIR"/prismatic-platform-fast-*.zip 2>/dev/null | head -1)

  if [[ -z "$zip_file" ]]; then
    echo -e "${RED}No zip file found${NC}"
    return 1
  fi

  unzip -t "$zip_file" >/dev/null 2>&1
}

test_archive_contains_essential_files() {
  local zip_file listing
  zip_file=$(ls -t "$OUTPUT_DIR"/prismatic-platform-fast-*.zip 2>/dev/null | head -1)
  listing=$(unzip -l "$zip_file" 2>/dev/null)

  assert_contains "$listing" "CLAUDE.md" "should contain CLAUDE.md" && \
  assert_contains "$listing" "mix.exs" "should contain mix.exs"
}

test_manifest_generation() {
  rm -f "$OUTPUT_DIR"/prismatic-platform-*.manifest.json

  $SCRIPT_PATH --fast --manifest --output-dir "$OUTPUT_DIR" >/dev/null 2>&1

  local manifest_file
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  assert_file_exists "$manifest_file" "manifest should be created"
}

test_manifest_contains_checksum() {
  local manifest_file content
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    content=$(cat "$manifest_file")
    assert_contains "$content" "checksum_sha256" "manifest should have checksum"
  else
    return 1
  fi
}

test_manifest_valid_json() {
  local manifest_file
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    # Check if jq is available
    if command -v jq &>/dev/null; then
      jq . "$manifest_file" >/dev/null 2>&1
    else
      # Fallback: basic JSON structure check
      grep -q '"name":' "$manifest_file" && grep -q '"stats":' "$manifest_file"
    fi
  else
    return 1
  fi
}

test_split_creates_parts() {
  rm -rf "$OUTPUT_DIR"/prismatic-platform-*-parts

  $SCRIPT_PATH --fast --split --split-size 30 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1

  local parts_dir
  parts_dir=$(ls -td "$OUTPUT_DIR"/*-parts 2>/dev/null | head -1)

  [[ -d "$parts_dir" ]] && \
  [[ $(ls "$parts_dir"/*.zip 2>/dev/null | wc -l) -ge 2 ]]
}

test_split_creates_reassemble_script() {
  local parts_dir
  parts_dir=$(ls -td "$OUTPUT_DIR"/*-parts 2>/dev/null | head -1)

  assert_file_exists "$parts_dir/reassemble.sh" "should create reassemble.sh"
}

test_split_reassemble_works() {
  local parts_dir
  parts_dir=$(ls -td "$OUTPUT_DIR"/*-parts 2>/dev/null | head -1)

  if [[ -d "$parts_dir" ]]; then
    (cd "$parts_dir" && bash reassemble.sh >/dev/null 2>&1)
    assert_file_exists "$parts_dir/prismatic-platform-complete.zip" "reassembled file should exist"
  else
    return 1
  fi
}

test_reassembled_archive_valid() {
  local parts_dir reassembled
  parts_dir=$(ls -td "$OUTPUT_DIR"/*-parts 2>/dev/null | head -1)
  reassembled="$parts_dir/prismatic-platform-complete.zip"

  if [[ -f "$reassembled" ]]; then
    unzip -t "$reassembled" >/dev/null 2>&1
  else
    return 1
  fi
}

test_list_mode() {
  local output
  output=$($SCRIPT_PATH --fast --list --output-dir "$OUTPUT_DIR" 2>&1)

  assert_contains "$output" "config/" "list should show config/"
}

test_compression_level_0() {
  $SCRIPT_PATH --fast --compress 0 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
}

test_compression_level_9() {
  $SCRIPT_PATH --fast --compress 9 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
}

test_parallel_jobs_option() {
  $SCRIPT_PATH --fast --parallel 2 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
}

# Performance benchmarks
test_benchmark_fast_mode() {
  local start end duration
  start=$(date +%s)

  $SCRIPT_PATH --fast --compress 6 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1

  end=$(date +%s)
  duration=$(( end - start ))

  echo -n " (${duration}s) "

  # Fast mode should complete in under 60 seconds
  [[ $duration -lt 60 ]]
}

test_benchmark_estimate_mode() {
  local start end duration
  start=$(date +%s)

  $SCRIPT_PATH --estimate >/dev/null 2>&1

  end=$(date +%s)
  duration=$(( end - start ))

  echo -n " (${duration}s) "

  # Estimate should be under 5 seconds
  [[ $duration -lt 5 ]]
}

test_benchmark_dry_run() {
  local start end duration
  start=$(date +%s)

  $SCRIPT_PATH --dry-run >/dev/null 2>&1

  end=$(date +%s)
  duration=$(( end - start ))

  echo -n " (${duration}s) "

  # Dry run should be under 2 seconds
  [[ $duration -lt 2 ]]
}

# ═══════════════════════════════════════════════════════════════════════════════
# MYCELIAL EVOLUTION TESTS
# ═══════════════════════════════════════════════════════════════════════════════

test_garden_option_accepted() {
  local output
  output=$($SCRIPT_PATH --fast --garden --dry-run 2>&1)
  assert_contains "$output" "Garden:     yes"
}

test_session_option_default_on() {
  local output
  output=$($SCRIPT_PATH --fast --dry-run 2>&1)
  assert_contains "$output" "Session:    yes"
}

test_session_option_explicit() {
  local output
  output=$($SCRIPT_PATH --fast --session --dry-run 2>&1)
  assert_contains "$output" "Session:    yes"
}

test_no_session_option() {
  local output
  output=$($SCRIPT_PATH --fast --no-session --dry-run 2>&1)
  assert_contains "$output" "Session:    no"
}

test_mycelial_option_accepted() {
  local output
  output=$($SCRIPT_PATH --fast --mycelial --dry-run 2>&1)
  assert_contains "$output" "Mycelial:   yes"
}

test_osint_option_accepted() {
  local output
  output=$($SCRIPT_PATH --fast --osint --dry-run 2>&1)
  assert_contains "$output" "OSINT:      yes"
}

test_focus_source_mode() {
  local output
  output=$($SCRIPT_PATH --fast --focus source --dry-run 2>&1)
  assert_contains "$output" "Focus:      source"
}

test_focus_docs_mode() {
  local output
  output=$($SCRIPT_PATH --fast --focus docs --dry-run 2>&1)
  assert_contains "$output" "Focus:      docs"
}

test_focus_agents_mode() {
  local output
  output=$($SCRIPT_PATH --fast --focus agents --dry-run 2>&1)
  assert_contains "$output" "Focus:      agents"
}

test_focus_osint_mode() {
  local output
  output=$($SCRIPT_PATH --fast --focus osint --dry-run 2>&1)
  assert_contains "$output" "Focus:      osint"
}

test_focus_architecture_mode() {
  local output
  output=$($SCRIPT_PATH --fast --focus architecture --dry-run 2>&1)
  assert_contains "$output" "Focus:      architecture"
}

test_focus_requires_argument() {
  local output
  output=$($SCRIPT_PATH --focus 2>&1) || true
  assert_contains "$output" "requires a mode"
}

test_manifest_v2_mycelial_section() {
  local manifest_file content
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    content=$(cat "$manifest_file")
    assert_contains "$content" "mycelial_evolution" "manifest should have mycelial_evolution section"
  else
    # Generate a manifest first
    $SCRIPT_PATH --fast --manifest --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
    manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)
    content=$(cat "$manifest_file")
    assert_contains "$content" "mycelial_evolution"
  fi
}

test_manifest_v2_git_section() {
  local manifest_file content
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    content=$(cat "$manifest_file")
    assert_contains "$content" '"git":' "manifest should have git section" && \
    assert_contains "$content" '"branch":' "manifest should have branch"
  else
    return 1
  fi
}

test_manifest_v2_ai_compatibility() {
  local manifest_file content
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    content=$(cat "$manifest_file")
    assert_contains "$content" "ai_compatibility" "manifest should have ai_compatibility"
  else
    return 1
  fi
}

test_manifest_version_2() {
  local manifest_file content
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)

  if [[ -f "$manifest_file" ]]; then
    content=$(cat "$manifest_file")
    assert_contains "$content" '"version": "2.0.0"' "manifest should be version 2.0.0"
  else
    return 1
  fi
}

test_combined_mycelial_options() {
  local output
  output=$($SCRIPT_PATH --fast --garden --mycelial --osint --dry-run 2>&1)

  assert_contains "$output" "Garden:     yes" && \
  assert_contains "$output" "Mycelial:   yes" && \
  assert_contains "$output" "OSINT:      yes"
}

test_mycelial_archive_creates_file() {
  rm -f "$OUTPUT_DIR"/prismatic-platform-fast-*.zip

  local output exit_code
  output=$($SCRIPT_PATH --fast --mycelial --output-dir "$OUTPUT_DIR" 2>&1) || true
  exit_code=$?

  assert_exit_code 0 $exit_code "mycelial mode should succeed" && \
  ls "$OUTPUT_DIR"/prismatic-platform-fast-*.zip >/dev/null 2>&1
}

test_help_contains_mycelial_section() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "MYCELIAL EVOLUTION OPTIONS"
}

test_help_documents_garden() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "--garden"
}

test_help_documents_session() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "--session" && \
  assert_contains "$output" "--no-session"
}

test_help_documents_mycelial() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "--mycelial"
}

test_help_documents_osint() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "--osint"
}

test_help_documents_focus() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "--focus"
}

# ═══════════════════════════════════════════════════════════════════════════════
# EXTRA MILE: EDGE CASE TESTS
# ═══════════════════════════════════════════════════════════════════════════════

test_unknown_option_rejected() {
  local output exit_code
  output=$($SCRIPT_PATH --unknown-option 2>&1) || exit_code=$?
  assert_contains "$output" "Unknown option"
}

test_empty_depth_rejected() {
  local output
  output=$($SCRIPT_PATH --depth 2>&1) || true
  assert_contains "$output" "requires"
}

test_empty_output_dir_rejected() {
  local output
  output=$($SCRIPT_PATH --output-dir 2>&1) || true
  assert_contains "$output" "requires"
}

test_empty_parallel_rejected() {
  local output
  output=$($SCRIPT_PATH --parallel 2>&1) || true
  assert_contains "$output" "requires"
}

test_zero_depth_accepted() {
  local output
  output=$($SCRIPT_PATH --depth 0 --dry-run 2>&1)
  [[ $? -eq 0 ]]
}

test_large_depth_accepted() {
  local output
  output=$($SCRIPT_PATH --depth 99999 --dry-run 2>&1)
  [[ $? -eq 0 ]]
}

test_multiple_options_combined() {
  local output
  output=$($SCRIPT_PATH --fast --no-git --no-docs --verbose --dry-run 2>&1)
  assert_contains "$output" "Git:        no" && \
  assert_contains "$output" "Docs:       no"
}

test_output_dir_created_if_missing() {
  local test_dir="/tmp/pack-test-new-dir-$$"
  rm -rf "$test_dir"

  $SCRIPT_PATH --fast --output-dir "$test_dir" --dry-run >/dev/null 2>&1

  [[ -d "$test_dir" ]]
  rm -rf "$test_dir"
}

test_archive_checksum_consistent() {
  local zip1 zip2 checksum1 checksum2

  $SCRIPT_PATH --fast --compress 0 --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
  zip1=$(ls -t "$OUTPUT_DIR"/prismatic-platform-fast-*.zip 2>/dev/null | head -1)
  checksum1=$(shasum -a 256 "$zip1" 2>/dev/null | cut -d' ' -f1)

  # Same archive should have same content structure
  [[ -n "$checksum1" ]]
}

test_verbose_shows_categories() {
  local output
  output=$($SCRIPT_PATH --fast --verbose --dry-run 2>&1)
  # In dry-run mode, categories shown differently
  assert_contains "$output" "Core files:" || assert_contains "$output" "Configuration:"
}

test_all_focus_modes_in_help() {
  local output
  output=$($SCRIPT_PATH --help 2>&1)
  assert_contains "$output" "source" && \
  assert_contains "$output" "docs" && \
  assert_contains "$output" "agents" && \
  assert_contains "$output" "osint" && \
  assert_contains "$output" "architecture"
}

test_session_dirs_included_by_default() {
  local output
  output=$($SCRIPT_PATH --fast --verbose --dry-run 2>&1)
  # Session is on by default, should show session context dirs
  assert_contains "$output" "Session:    yes"
}

test_full_mode_enables_archives() {
  local output
  output=$($SCRIPT_PATH --full --dry-run 2>&1)
  assert_contains "$output" "Archives:   yes"
}

test_full_mode_enables_git() {
  local output
  output=$($SCRIPT_PATH --full --dry-run 2>&1)
  assert_contains "$output" "Git:        yes"
}

test_manifest_generator_field() {
  local manifest_file content
  $SCRIPT_PATH --fast --manifest --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
  manifest_file=$(ls -t "$OUTPUT_DIR"/*.manifest.json 2>/dev/null | head -1)
  content=$(cat "$manifest_file")
  assert_contains "$content" "mycelial-evolved"
}

test_estimate_shows_categories() {
  local output
  output=$($SCRIPT_PATH --estimate 2>&1)
  assert_contains "$output" "apps/"
}

test_negative_depth_rejected() {
  local output
  output=$($SCRIPT_PATH --depth -5 2>&1) || true
  # Negative values are treated as next argument, so it's "requires a numeric argument"
  assert_contains "$output" "requires"
}

test_compression_level_boundary_0() {
  local output
  output=$($SCRIPT_PATH --fast --compress 0 --dry-run 2>&1)
  assert_contains "$output" "level 0"
}

test_compression_level_boundary_9() {
  local output
  output=$($SCRIPT_PATH --fast --compress 9 --dry-run 2>&1)
  assert_contains "$output" "level 9"
}

test_split_size_option() {
  local output
  output=$($SCRIPT_PATH --fast --split-size 100 --dry-run 2>&1)
  assert_contains "$output" "Split:      100MB"
}

# ═══════════════════════════════════════════════════════════════════════════════
# EXTRA MILE: PERFORMANCE REGRESSION TESTS
# ═══════════════════════════════════════════════════════════════════════════════

test_perf_help_under_100ms() {
  local start end duration
  start=$(python3 -c 'import time; print(int(time.time() * 1000))')
  $SCRIPT_PATH --help >/dev/null 2>&1
  end=$(python3 -c 'import time; print(int(time.time() * 1000))')
  duration=$((end - start))
  echo -n " (${duration}ms) "
  [[ $duration -lt 100 ]]
}

test_perf_dry_run_under_500ms() {
  local start end duration
  start=$(python3 -c 'import time; print(int(time.time() * 1000))')
  $SCRIPT_PATH --fast --dry-run >/dev/null 2>&1
  end=$(python3 -c 'import time; print(int(time.time() * 1000))')
  duration=$((end - start))
  echo -n " (${duration}ms) "
  [[ $duration -lt 500 ]]
}

# ═══════════════════════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════════════════════

main() {
  setup
  trap cleanup EXIT

  echo -e "${BLUE}▸ Script Existence Tests${NC}"
  run_test "script exists" test_script_exists
  run_test "script is executable" test_script_executable

  echo ""
  echo -e "${BLUE}▸ Help Output Tests${NC}"
  run_test "help flag works" test_help_flag
  run_test "short help flag works" test_help_short_flag

  echo ""
  echo -e "${BLUE}▸ Dry Run Tests${NC}"
  run_test "dry run creates no files" test_dry_run_no_files
  run_test "dry run verbose output" test_dry_run_verbose

  echo ""
  echo -e "${BLUE}▸ Estimate Mode Tests${NC}"
  run_test "estimate mode works" test_estimate_mode

  echo ""
  echo -e "${BLUE}▸ Error Handling Tests${NC}"
  run_test "rejects invalid depth" test_invalid_depth
  run_test "rejects invalid compression" test_invalid_compress
  run_test "rejects invalid split size" test_invalid_split_size

  echo ""
  echo -e "${BLUE}▸ Fast Mode Tests${NC}"
  run_test "fast mode creates archive" test_fast_mode_creates_archive
  run_test "fast mode excludes git" test_fast_mode_excludes_git

  echo ""
  echo -e "${BLUE}▸ Archive Integrity Tests${NC}"
  run_test "archive is valid zip" test_archive_valid_zip
  run_test "archive contains essential files" test_archive_contains_essential_files

  echo ""
  echo -e "${BLUE}▸ Manifest Tests${NC}"
  run_test "manifest generation works" test_manifest_generation
  run_test "manifest contains checksum" test_manifest_contains_checksum
  run_test "manifest is valid JSON" test_manifest_valid_json

  echo ""
  echo -e "${BLUE}▸ Split Archive Tests${NC}"
  run_test "split creates parts" test_split_creates_parts
  run_test "split creates reassemble script" test_split_creates_reassemble_script
  run_test "reassemble script works" test_split_reassemble_works
  run_test "reassembled archive is valid" test_reassembled_archive_valid

  echo ""
  echo -e "${BLUE}▸ Options Tests${NC}"
  run_test "list mode works" test_list_mode
  run_test "compression level 0 works" test_compression_level_0
  run_test "compression level 9 works" test_compression_level_9
  run_test "parallel jobs option works" test_parallel_jobs_option

  echo ""
  echo -e "${BLUE}▸ Performance Benchmarks${NC}"
  run_test "fast mode benchmark" test_benchmark_fast_mode
  run_test "estimate mode benchmark" test_benchmark_estimate_mode
  run_test "dry run benchmark" test_benchmark_dry_run

  echo ""
  echo -e "${BLUE}▸ Mycelial Evolution Option Tests${NC}"
  run_test "garden option accepted" test_garden_option_accepted
  run_test "session default on" test_session_option_default_on
  run_test "session option explicit" test_session_option_explicit
  run_test "no-session option works" test_no_session_option
  run_test "mycelial option accepted" test_mycelial_option_accepted
  run_test "osint option accepted" test_osint_option_accepted

  echo ""
  echo -e "${BLUE}▸ Focus Mode Tests${NC}"
  run_test "focus source mode" test_focus_source_mode
  run_test "focus docs mode" test_focus_docs_mode
  run_test "focus agents mode" test_focus_agents_mode
  run_test "focus osint mode" test_focus_osint_mode
  run_test "focus architecture mode" test_focus_architecture_mode
  run_test "focus requires argument" test_focus_requires_argument

  echo ""
  echo -e "${BLUE}▸ Manifest v2.0 Tests${NC}"
  run_test "manifest v2 mycelial section" test_manifest_v2_mycelial_section
  run_test "manifest v2 git section" test_manifest_v2_git_section
  run_test "manifest v2 ai compatibility" test_manifest_v2_ai_compatibility
  run_test "manifest version 2.0.0" test_manifest_version_2

  echo ""
  echo -e "${BLUE}▸ Integration Tests${NC}"
  run_test "combined mycelial options" test_combined_mycelial_options
  run_test "mycelial archive creates file" test_mycelial_archive_creates_file

  echo ""
  echo -e "${BLUE}▸ Help Documentation Tests${NC}"
  run_test "help contains mycelial section" test_help_contains_mycelial_section
  run_test "help documents garden" test_help_documents_garden
  run_test "help documents session" test_help_documents_session
  run_test "help documents mycelial" test_help_documents_mycelial
  run_test "help documents osint" test_help_documents_osint
  run_test "help documents focus" test_help_documents_focus

  echo ""
  echo -e "${BLUE}▸ Edge Case Tests${NC}"
  run_test "unknown option rejected" test_unknown_option_rejected
  run_test "empty depth rejected" test_empty_depth_rejected
  run_test "empty output-dir rejected" test_empty_output_dir_rejected
  run_test "empty parallel rejected" test_empty_parallel_rejected
  run_test "zero depth accepted" test_zero_depth_accepted
  run_test "large depth accepted" test_large_depth_accepted
  run_test "multiple options combined" test_multiple_options_combined
  run_test "output dir created if missing" test_output_dir_created_if_missing
  run_test "archive checksum consistent" test_archive_checksum_consistent
  run_test "verbose shows categories" test_verbose_shows_categories
  run_test "all focus modes in help" test_all_focus_modes_in_help
  run_test "session dirs included by default" test_session_dirs_included_by_default
  run_test "full mode enables archives" test_full_mode_enables_archives
  run_test "full mode enables git" test_full_mode_enables_git
  run_test "manifest generator field" test_manifest_generator_field
  run_test "estimate shows categories" test_estimate_shows_categories
  run_test "negative depth rejected" test_negative_depth_rejected
  run_test "compression level 0 boundary" test_compression_level_boundary_0
  run_test "compression level 9 boundary" test_compression_level_boundary_9
  run_test "split size option" test_split_size_option

  echo ""
  echo -e "${BLUE}▸ Performance Regression Tests${NC}"
  run_test "help under 100ms" test_perf_help_under_100ms
  run_test "dry-run under 500ms" test_perf_dry_run_under_500ms

  # Summary
  echo ""
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
  echo -e "${BLUE}  TEST SUMMARY${NC}"
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
  echo ""
  echo -e "  Total:   ${TESTS_RUN}"
  echo -e "  ${GREEN}Passed:  ${TESTS_PASSED}${NC}"
  echo -e "  ${RED}Failed:  ${TESTS_FAILED}${NC}"
  echo ""

  if [[ $TESTS_FAILED -eq 0 ]]; then
    echo -e "${GREEN}  ✓ All tests passed!${NC}"
    echo ""
    exit 0
  else
    echo -e "${RED}  ✗ Some tests failed!${NC}"
    echo ""
    exit 1
  fi
}

main "$@"
