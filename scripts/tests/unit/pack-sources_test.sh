#!/usr/bin/env bash
set -Eeuo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Unit tests for scripts/pack-sources.sh (canonical packer, v6)
# ═══════════════════════════════════════════════════════════════════════════════
# Uses scripts/lib/test-framework.sh.
# Focus: argument parsing, validation, JSON output shape, default exclusion
# behaviour, member counts, exclusion telemetry, repository hygiene.
# Heavier integration tests live in scripts/test-pack-sources.sh.
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
LIB_DIR="$PROJECT_ROOT/scripts/lib"
SCRIPT_PATH="$PROJECT_ROOT/scripts/pack-sources.sh"

# shellcheck disable=SC1091
source "$LIB_DIR/test-framework.sh"

cd "$PROJECT_ROOT"

test_suite_init "pack-sources.sh (canonical, v6)"

# ──────────────────────────── existence / structure ────────────────────────

test_script_exists()      { assert_file_exists "$SCRIPT_PATH"; }
run_test test_script_exists

test_script_executable()  { [[ -x "$SCRIPT_PATH" ]]; }
run_test test_script_executable

test_script_has_strict_mode() {
  grep -q 'set -Eeuo pipefail' "$SCRIPT_PATH"
}
run_test test_script_has_strict_mode

test_script_has_shebang() {
  local first
  first=$(head -1 "$SCRIPT_PATH")
  assert_contains "$first" "#!/"
  assert_contains "$first" "bash"
}
run_test test_script_has_shebang

test_script_has_cleanup_trap() {
  grep -q 'trap.*EXIT' "$SCRIPT_PATH"
}
run_test test_script_has_cleanup_trap

test_script_disables_copyfile() {
  grep -q 'COPYFILE_DISABLE=1' "$SCRIPT_PATH"
}
run_test test_script_disables_copyfile

test_no_v3_shim_file() {
  [[ ! -e "$PROJECT_ROOT/scripts/pack-sources-v3.sh" ]] \
    || { echo "scripts/pack-sources-v3.sh still exists"; return 1; }
}
run_test test_no_v3_shim_file

test_no_v5_shim_file() {
  [[ ! -e "$PROJECT_ROOT/scripts/pack-sources-v5.sh" ]] \
    || { echo "scripts/pack-sources-v5.sh still exists"; return 1; }
}
run_test test_no_v5_shim_file

# ──────────────────────────── help / version ───────────────────────────────

test_help_exits_zero() {
  local rc=0
  "$SCRIPT_PATH" --help >/dev/null 2>&1 || rc=$?
  assert_equals 0 "$rc"
}
run_test test_help_exits_zero

test_help_contains_profiles() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  for p in default core claude chatgpt bugfix infra product dd promo analyst full forensic; do
    assert_contains "$out" "--profile $p"
  done
}
run_test test_help_contains_profiles

test_help_contains_snapshot_flags() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  for f in --snapshot --ci --intent --focus --prev-manifest --artifact-bundle --keep-root-outputs; do
    assert_contains "$out" "$f"
  done
}
run_test test_help_contains_snapshot_flags

test_help_contains_include_toggles() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  for f in --include-lockfiles --include-vendor --include-generated --include-static --include-large-data --include-reports; do
    assert_contains "$out" "$f"
  done
}
run_test test_help_contains_include_toggles

test_help_documents_dirty_tree_policy() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$out" "DIRTY TREE"
  assert_contains "$out" "--allow-dirty"
}
run_test test_help_documents_dirty_tree_policy

test_version_works() {
  local out
  out=$("$SCRIPT_PATH" --version 2>&1)
  assert_contains "$out" "pack-sources"
  assert_contains "$out" "6"
}
run_test test_version_works

# ──────────────────────────── argument validation ──────────────────────────

test_unknown_option_fails() {
  local rc=0
  "$SCRIPT_PATH" --invalid-unknown-option 2>/dev/null || rc=$?
  [[ "$rc" -ne 0 ]]
}
run_test test_unknown_option_fails

test_unknown_option_message() {
  local out rc=0
  out=$("$SCRIPT_PATH" --invalid-unknown-option 2>&1) || rc=$?
  [[ "$rc" -ne 0 ]] && assert_contains "$out" "Unknown option"
}
run_test test_unknown_option_message

test_depth_requires_argument() {
  local rc=0
  "$SCRIPT_PATH" --depth 2>/dev/null || rc=$?
  [[ "$rc" -ne 0 ]]
}
run_test test_depth_requires_argument

test_depth_requires_integer() {
  local rc=0
  "$SCRIPT_PATH" --depth "not-a-number" 2>/dev/null || rc=$?
  [[ "$rc" -ne 0 ]]
}
run_test test_depth_requires_integer

test_output_dir_requires_argument() {
  local rc=0
  "$SCRIPT_PATH" --output-dir 2>/dev/null || rc=$?
  [[ "$rc" -ne 0 ]]
}
run_test test_output_dir_requires_argument

test_compress_rejects_too_high() {
  local rc=0
  "$SCRIPT_PATH" --compress 99 2>/dev/null || rc=$?
  [[ "$rc" -ne 0 ]]
}
run_test test_compress_rejects_too_high

test_format_rejects_unknown() {
  local out rc=0
  out=$("$SCRIPT_PATH" --format brotli 2>&1) || rc=$?
  [[ "$rc" -ne 0 ]] && assert_contains "$out" "Unknown format"
}
run_test test_format_rejects_unknown

test_profile_rejects_unknown() {
  local out rc=0
  out=$("$SCRIPT_PATH" --profile nonexistent 2>&1) || rc=$?
  [[ "$rc" -ne 0 ]] && assert_contains "$out" "Unknown profile"
}
run_test test_profile_rejects_unknown

# ──────────────────────────── dry-run behaviour ────────────────────────────

test_dry_run_exits_zero() {
  local rc=0
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1 || rc=$?
  assert_equals 0 "$rc"
}
run_test test_dry_run_exits_zero

test_dry_run_shows_files_section() {
  local out
  out=$("$SCRIPT_PATH" --dry-run 2>&1)
  assert_contains "$out" "would be included"
  assert_contains "$out" "Size estimate"
  assert_contains "$out" "Member counts"
}
run_test test_dry_run_shows_files_section

test_dry_run_no_archive_created() {
  local before after
  before=$(ls -1 prismatic-platform-*.tar.gz prismatic-platform-*.zip 2>/dev/null | wc -l | tr -d ' ')
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1
  after=$(ls -1 prismatic-platform-*.tar.gz prismatic-platform-*.zip 2>/dev/null | wc -l | tr -d ' ')
  assert_equals "$before" "$after"
}
run_test test_dry_run_no_archive_created

# ──────────────────────────── JSON output shape ────────────────────────────

test_dry_run_json_is_valid_json() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --dry-run --json 2>/dev/null | jq . >/dev/null
}
run_test test_dry_run_json_is_valid_json

test_dry_run_json_has_required_fields() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.dry_run == true' >/dev/null
  echo "$json" | jq -e '.file_count > 0' >/dev/null
  echo "$json" | jq -e '.member_count > 0' >/dev/null
  echo "$json" | jq -e '.regular_file_count > 0' >/dev/null
  echo "$json" | jq -e '.uncompressed_bytes > 0' >/dev/null
  echo "$json" | jq -e '.estimated_tokens >= 0' >/dev/null
  echo "$json" | jq -e '.profile' >/dev/null
  echo "$json" | jq -e '.options' >/dev/null
  echo "$json" | jq -e '.git' >/dev/null
  echo "$json" | jq -e '.breakdown_by_extension' >/dev/null
  echo "$json" | jq -e '.breakdown_by_app' >/dev/null
  echo "$json" | jq -e '.top_largest_included' >/dev/null
  echo "$json" | jq -e '.top_excluded_large' >/dev/null
  echo "$json" | jq -e '.exclusion_reason_counts' >/dev/null
}
run_test test_dry_run_json_has_required_fields

# ──────────────────────────── default policy ────────────────────────────────

test_default_excludes_low_signal_options() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.options.lockfiles == false' >/dev/null
  echo "$json" | jq -e '.options.vendor == false' >/dev/null
  echo "$json" | jq -e '.options.generated == false' >/dev/null
  echo "$json" | jq -e '.options.static == false' >/dev/null
  echo "$json" | jq -e '.options.large_data == false' >/dev/null
  echo "$json" | jq -e '.options.reports == false' >/dev/null
}
run_test test_default_excludes_low_signal_options

test_default_excludes_phase_report_json() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --dry-run --json 2>/dev/null \
    | jq -e '[.top_largest_included[].path | select(test("phase[0-9]+_?report.*\\.json$"))] | length == 0' >/dev/null
}
run_test test_default_excludes_phase_report_json

test_include_vendor_flag_propagates() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --include-vendor --dry-run --json 2>/dev/null \
    | jq -e '.options.vendor == true' >/dev/null
}
run_test test_include_vendor_flag_propagates

test_include_lockfiles_flag_propagates() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --include-lockfiles --dry-run --json 2>/dev/null \
    | jq -e '.options.lockfiles == true' >/dev/null
}
run_test test_include_lockfiles_flag_propagates

test_excluded_large_candidates_populated() {
  command -v jq >/dev/null 2>&1 || return 0
  local count
  count=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null | jq '.top_excluded_large | length')
  [[ "$count" -gt 0 ]]
}
run_test test_excluded_large_candidates_populated

# ──────────────────────────── profiles ──────────────────────────────────────

test_profile_core_smaller_than_full() {
  command -v jq >/dev/null 2>&1 || return 0
  local core_count full_count
  core_count=$("$SCRIPT_PATH" --profile core --dry-run --json 2>/dev/null | jq '.file_count')
  full_count=$("$SCRIPT_PATH" --profile full --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$core_count" -lt "$full_count" ]]
}
run_test test_profile_core_smaller_than_full

test_profile_default_alias() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --profile default --dry-run --json 2>/dev/null \
    | jq -e '.profile == "default"' >/dev/null
}
run_test test_profile_default_alias

test_profile_forensic_opens_low_signal_gates() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --profile forensic --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.options.vendor == true' >/dev/null
  echo "$json" | jq -e '.options.generated == true' >/dev/null
  echo "$json" | jq -e '.options.reports == true' >/dev/null
}
run_test test_profile_forensic_opens_low_signal_gates

test_profile_chatgpt_uses_zip() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --profile chatgpt --dry-run --json 2>/dev/null \
    | jq -e '.format == "zip"' >/dev/null
}
run_test test_profile_chatgpt_uses_zip

# ──────────────────────────── incremental + app ────────────────────────────

test_since_head1_smaller_than_full() {
  command -v jq >/dev/null 2>&1 || return 0
  local s f
  s=$("$SCRIPT_PATH" --since HEAD~1 --dry-run --json 2>/dev/null | jq '.file_count')
  f=$("$SCRIPT_PATH" --profile full --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$s" -lt "$f" ]]
}
run_test test_since_head1_smaller_than_full

test_recent_days_accepts_positive_int() {
  local rc=0
  "$SCRIPT_PATH" --recent-days 7 --dry-run >/dev/null 2>&1 || rc=$?
  assert_equals 0 "$rc"
}
run_test test_recent_days_accepts_positive_int

# ──────────────────────────── dirty tree handling ────────────────────────

test_dry_run_succeeds_on_dirty_tree() {
  # --dry-run must succeed even on dirty tree.
  local rc=0
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1 || rc=$?
  assert_equals 0 "$rc"
}
run_test test_dry_run_succeeds_on_dirty_tree

# ──────────────────────────── legacy aliases ────────────────────────────────

test_legacy_upload_flag_is_no_op() {
  local rc=0
  "$SCRIPT_PATH" --upload --dry-run >/dev/null 2>&1 || rc=$?
  assert_equals 0 "$rc"
}
run_test test_legacy_upload_flag_is_no_op

test_legacy_brutal_maps_to_core() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --brutal --dry-run --json 2>/dev/null \
    | jq -e '.profile == "core"' >/dev/null
}
run_test test_legacy_brutal_maps_to_core

# ──────────────────────────── exposed structure ────────────────────────────

test_has_generate_manifest_function() {
  grep -q '^generate_manifest()' "$SCRIPT_PATH"
}
run_test test_has_generate_manifest_function

test_has_human_size_function() {
  grep -q '^human_size()' "$SCRIPT_PATH"
}
run_test test_has_human_size_function

test_has_apply_profile_function() {
  grep -q '^apply_profile()' "$SCRIPT_PATH"
}
run_test test_has_apply_profile_function

test_has_compute_excluded_telemetry() {
  grep -q '^compute_excluded_telemetry()' "$SCRIPT_PATH"
}
run_test test_has_compute_excluded_telemetry

test_has_compute_member_breakdown() {
  grep -q '^compute_member_breakdown()' "$SCRIPT_PATH"
}
run_test test_has_compute_member_breakdown

test_defines_v6_version() {
  grep -q 'readonly VERSION="6' "$SCRIPT_PATH"
}
run_test test_defines_v6_version

# ──────────────────────── reproducibility honesty ──────────────────────────

test_has_reproducibility_block_function() {
  grep -q '^reproducibility_block()' "$SCRIPT_PATH"
}
run_test test_has_reproducibility_block_function

# Every field in the manifest's reproducibility object must be computed at run
# time. A hard-coded true/false there is exactly the defect this block had.
test_reproducibility_fields_are_not_hardcoded() {
  local bad
  bad=$(grep -nE '"(deterministic_tar|normalized_ownership|normalized_timestamps|sorted_file_list|member_order_sorted|copyfile_disabled)": *(true|false),?$' \
        "$SCRIPT_PATH" || true)
  if [[ -n "$bad" ]]; then
    echo "hard-coded reproducibility literal(s) in the manifest:"
    echo "$bad"
    return 1
  fi
}
run_test test_reproducibility_fields_are_not_hardcoded

# ──────────────────────── profile source gating ────────────────────────────

test_apps_lib_source_is_profile_gated() {
  # The apps/*/lib selectors must sit inside the INCLUDE_SOURCE guard, not
  # merely somewhere in the same file; ungated, --profile infra ships the
  # entire codebase.
  local block
  block=$(awk '/^  if \$INCLUDE_SOURCE; then$/ { f = 1 } f { print } f && /^  fi$/ { exit }' \
          "$SCRIPT_PATH")
  grep -qF 'apps/[^/]+/lib/' <<<"$block" || {
    echo "apps/*/lib selectors are not inside the INCLUDE_SOURCE guard"
    return 1
  }
}
run_test test_apps_lib_source_is_profile_gated

test_infra_and_promo_profiles_disable_source() {
  # Scan only the body of each profile's case branch (up to its `;;`), so the
  # `--no-source` line further down the argument parser cannot satisfy this.
  local prof block
  for prof in infra promo; do
    block=$(awk -v pat="^    ${prof}\\)$" '
      $0 ~ pat { f = 1; next }
      f && /^      ;;$/ { exit }
      f { print }
    ' "$SCRIPT_PATH")
    grep -qx '      INCLUDE_SOURCE=false' <<<"$block" || {
      echo "--profile $prof does not set INCLUDE_SOURCE=false in its own case branch"
      return 1
    }
  done
}
run_test test_infra_and_promo_profiles_disable_source

# ──────────────────────── secret classification ────────────────────────────
#
# Runs the packer's OWN awk classifier — extracted from the script, not a copy
# of the patterns — over every path shape that was measured escaping it. Pure
# string classification, so case variants that would collide on a
# case-insensitive volume can be covered here as well as on disk.

_extract_categorize_awk() {
  awk '/^awk_categorize_function\(\) \{$/ { f = 1; next }
       f && /^AWK$/ { exit }
       f && /^  cat <<.AWK.$/ { next }
       f { print }' "$SCRIPT_PATH"
}

_classify_paths() {
  local prog
  prog=$(_extract_categorize_awk)
  [[ -n "$prog" ]] || { echo "could not extract awk_categorize_function" >&2; return 1; }
  awk "$prog"'{ printf "%s\t%s\n", $0, (is_secret_path($0) ? "secret" : categorize($0)) }'
}

SECRET_SHAPES=(
  .env-production .env_local local.env prod.env 'config/production.env' secrets.env
  .ENV ID_RSA Id_rsa my.PEM .envrc.example gcp-credentials.json google_credentials.yaml
  client_secret_1234.json serviceAccount.json terraform.tfvars.json
  .env .env.production .envrc id_rsa credentials credentials.json kubeconfig
  '.zed/deploy.pem' 'apps/x/priv/tls/server.KEY'
)
TEMPLATE_SHAPES=(
  .env.template .env.example .env.production.template .env.staging.example
  .env.test.sample .env.dev.dist 'config/.env.local.template'
)
NON_SECRET_SHAPES=(
  README.md mix.exs 'apps/foo/lib/secrets.ex' 'docs/secrets-policy.md'
  'apps/foo/test/credentials_property_test.exs' 'apps/foo/lib/reports/query.ex'
  'assets/js/app.js'
)

test_secret_shapes_classify_as_secret() {
  local out rc=0 p
  out=$(printf '%s\n' "${SECRET_SHAPES[@]}" | _classify_paths) || return 1
  for p in "${SECRET_SHAPES[@]}"; do
    grep -qxF "${p}$(printf '\t')secret" <<<"$out" || {
      echo "not classified as secret: $p -> $(grep -F "$p" <<<"$out" | head -1)"
      rc=1
    }
  done
  return $rc
}
run_test test_secret_shapes_classify_as_secret

# The deliberate exception. These must classify as includable ("" — not merely
# "not secret"), otherwise the bundle ships no configuration surface at all.
test_env_template_shapes_are_includable() {
  local out rc=0 p
  out=$(printf '%s\n' "${TEMPLATE_SHAPES[@]}" | _classify_paths) || return 1
  for p in "${TEMPLATE_SHAPES[@]}"; do
    grep -qxF "${p}$(printf '\t')" <<<"$out" || {
      echo "environment template not includable: $p -> $(grep -F "$p" <<<"$out" | head -1)"
      rc=1
    }
  done
  return $rc
}
run_test test_env_template_shapes_are_includable

# Guard the widened patterns against swallowing source and prose.
test_non_secret_shapes_stay_includable() {
  local out rc=0 p
  out=$(printf '%s\n' "${NON_SECRET_SHAPES[@]}" | _classify_paths) || return 1
  for p in "${NON_SECRET_SHAPES[@]}"; do
    grep -qxF "${p}$(printf '\t')" <<<"$out" || {
      echo "false positive, path should be includable: $p -> $(grep -F "$p" <<<"$out" | head -1)"
      rc=1
    }
  done
  return $rc
}
run_test test_non_secret_shapes_stay_includable

test_help_documents_the_verification_gate() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$out" "--allow-verify-failure"
  assert_contains "$out" "VERIFICATION GATE"
}
run_test test_help_documents_the_verification_gate

# Every git read that emits paths must disable core.quotePath, or the 876
# tracked files with non-ASCII names come back C-quoted and are dropped.
test_git_path_reads_disable_quotepath() {
  local bad
  bad=$( { grep -nE 'git (ls-files|ls-tree)|git log[^|]*--name-only|git diff --name-only' \
            "$SCRIPT_PATH" || true; } | grep -v 'core\.quotePath=false' || true)
  if [[ -n "$bad" ]]; then
    echo "git path read(s) without core.quotePath=false:"
    echo "$bad"
    return 1
  fi
}
run_test test_git_path_reads_disable_quotepath

# ──────────────────────────── perf budget ──────────────────────────────────

test_dry_run_under_8s() {
  local start end
  start=$(date +%s)
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1
  end=$(date +%s)
  [[ $((end - start)) -lt 8 ]]
}
run_test test_dry_run_under_8s

# ──────────────────────────── summary ──────────────────────────────────────

test_suite_summary
