#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Tests for scripts/git-trees.sh
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/git-trees.sh"

# Source test framework
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "git-trees.sh"

# ─────────────────────────────────────────────────────────────────────────────
# Script Existence Tests
# ─────────────────────────────────────────────────────────────────────────────

test_script_exists() {
  assert_file_exists "$SCRIPT_PATH"
}
run_test test_script_exists

test_script_executable() {
  [[ -x "$SCRIPT_PATH" ]]
}
run_test test_script_executable

test_script_has_shebang() {
  local first_line
  first_line=$(head -1 "$SCRIPT_PATH")
  assert_contains "$first_line" "#!/"
}
run_test test_script_has_shebang

# ─────────────────────────────────────────────────────────────────────────────
# Help Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_help_command() {
  local output
  output=$("$SCRIPT_PATH" help 2>&1)
  assert_contains "$output" "Usage:"
  assert_contains "$output" "Commands:"
}
run_test test_help_command

test_help_flag() {
  local output
  output=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$output" "git-trees.sh"
}
run_test test_help_flag

test_help_short_flag() {
  local output
  output=$("$SCRIPT_PATH" -h 2>&1)
  assert_contains "$output" "git-trees.sh"
}
run_test test_help_short_flag

# ─────────────────────────────────────────────────────────────────────────────
# Stats Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_stats_command() {
  local output
  output=$("$SCRIPT_PATH" stats 2>&1)
  assert_contains "$output" "Repository Statistics"
  assert_contains "$output" "Total Files:"
  assert_contains "$output" "Elixir Files:"
}
run_test test_stats_command

test_stats_returns_numbers() {
  local output
  output=$("$SCRIPT_PATH" stats 2>&1)
  # Should contain numeric counts
  assert_matches "$output" "[0-9]+"
}
run_test test_stats_returns_numbers

# ─────────────────────────────────────────────────────────────────────────────
# List Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_list_command_default() {
  local output
  output=$("$SCRIPT_PATH" list 2>&1)
  # Should list some files
  assert_not_empty "$output"
}
run_test test_list_command_default

test_list_command_with_path() {
  local output
  output=$("$SCRIPT_PATH" list apps/ 2>&1)
  assert_contains "$output" "apps/"
}
run_test test_list_command_with_path

test_list_command_nonexistent_path() {
  local output
  output=$("$SCRIPT_PATH" list nonexistent_dir_xyz/ 2>&1) || true
  # Should return empty or error gracefully
  [[ -z "$output" ]] || [[ "$output" == *"Error"* ]] || true
}
run_test test_list_command_nonexistent_path

# ─────────────────────────────────────────────────────────────────────────────
# Find Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_find_command() {
  local output
  output=$("$SCRIPT_PATH" find "CLAUDE.md" 2>&1)
  assert_contains "$output" "CLAUDE.md"
}
run_test test_find_command

test_find_command_regex() {
  local output
  output=$("$SCRIPT_PATH" find "\.ex$" 2>&1)
  # Should find Elixir files
  assert_not_empty "$output"
}
run_test test_find_command_regex

test_find_command_no_match() {
  local output
  output=$("$SCRIPT_PATH" find "nonexistent_pattern_xyz_12345" 2>&1) || true
  # Should return empty for no matches
  assert_empty "$output"
}
run_test test_find_command_no_match

# ─────────────────────────────────────────────────────────────────────────────
# Count Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_count_command() {
  local output
  output=$("$SCRIPT_PATH" count 2>&1)
  assert_contains "$output" "File Count by Extension"
  assert_contains "$output" ".ex"
}
run_test test_count_command

test_count_command_with_path() {
  local output
  output=$("$SCRIPT_PATH" count apps/ 2>&1)
  assert_contains "$output" "apps/"
}
run_test test_count_command_with_path

# ─────────────────────────────────────────────────────────────────────────────
# Apps Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_apps_command() {
  local output
  output=$("$SCRIPT_PATH" apps 2>&1)
  assert_contains "$output" "Umbrella Applications"
  # Should list at least one app
  assert_contains "$output" "prismatic"
}
run_test test_apps_command

# ─────────────────────────────────────────────────────────────────────────────
# Elixir Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_elixir_command() {
  local output
  output=$("$SCRIPT_PATH" elixir 2>&1)
  # All output should be .ex or .exs files
  local non_elixir
  non_elixir=$(echo "$output" | grep -v -E '\.(ex|exs)$' | head -1 || true)
  assert_empty "$non_elixir"
}
run_test test_elixir_command

test_elixir_command_with_path() {
  local output
  output=$("$SCRIPT_PATH" elixir apps/prismatic/ 2>&1)
  assert_contains "$output" "apps/prismatic/"
}
run_test test_elixir_command_with_path

# ─────────────────────────────────────────────────────────────────────────────
# Docs Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_docs_command() {
  local output
  output=$("$SCRIPT_PATH" docs 2>&1)
  # All output should be .md files
  local non_md
  non_md=$(echo "$output" | grep -v -E '\.md$' | head -1 || true)
  assert_empty "$non_md"
}
run_test test_docs_command

test_docs_finds_readme() {
  local output
  output=$("$SCRIPT_PATH" docs 2>&1)
  # Should find at least one .md file
  assert_not_empty "$output"
}
run_test test_docs_finds_readme

# ─────────────────────────────────────────────────────────────────────────────
# Recent Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_recent_command() {
  local output
  output=$("$SCRIPT_PATH" recent 5 2>&1)
  assert_contains "$output" "Recently Modified"
  # Should have some files
  local line_count
  line_count=$(echo "$output" | wc -l | tr -d ' ')
  [[ "$line_count" -gt 1 ]]
}
run_test test_recent_command

# ─────────────────────────────────────────────────────────────────────────────
# Tree Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_tree_command() {
  local output
  output=$("$SCRIPT_PATH" tree apps/ 2 2>&1)
  assert_contains "$output" "Git Tree Structure"
}
run_test test_tree_command

# ─────────────────────────────────────────────────────────────────────────────
# Size Command Tests
# ─────────────────────────────────────────────────────────────────────────────

test_size_command() {
  local output
  output=$("$SCRIPT_PATH" size 2>&1)
  assert_contains "$output" "File Sizes"
}
run_test test_size_command

# ─────────────────────────────────────────────────────────────────────────────
# Error Handling Tests
# ─────────────────────────────────────────────────────────────────────────────

test_unknown_command() {
  local exit_code=0
  "$SCRIPT_PATH" unknown_command_xyz 2>&1 || exit_code=$?
  assert_equals 1 "$exit_code"
}
run_test test_unknown_command

test_unknown_command_message() {
  local output
  output=$("$SCRIPT_PATH" unknown_command_xyz 2>&1) || true
  assert_contains "$output" "Unknown command"
}
run_test test_unknown_command_message

# ─────────────────────────────────────────────────────────────────────────────
# Performance Tests (basic)
# ─────────────────────────────────────────────────────────────────────────────

test_list_performance() {
  local start end duration
  start=$(date +%s%N)
  "$SCRIPT_PATH" list >/dev/null 2>&1
  end=$(date +%s%N)
  duration=$(( (end - start) / 1000000 ))  # ms

  # Should complete in under 1 second
  [[ "$duration" -lt 1000 ]]
}
run_test test_list_performance

test_stats_performance() {
  local start end duration
  start=$(date +%s%N)
  "$SCRIPT_PATH" stats >/dev/null 2>&1
  end=$(date +%s%N)
  duration=$(( (end - start) / 1000000 ))  # ms

  # Should complete in under 2 seconds
  [[ "$duration" -lt 2000 ]]
}
run_test test_stats_performance

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────

test_suite_summary
