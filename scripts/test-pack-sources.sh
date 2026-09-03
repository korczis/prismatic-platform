#!/usr/bin/env bash
set -Eeuo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Integration test suite for the canonical scripts/pack-sources.sh
# ═══════════════════════════════════════════════════════════════════════════════
#
# Run from repo root:  ./scripts/test-pack-sources.sh
#
# Covers the merged v3+v5 surface plus the v6 improvements:
#   - help / dry-run / dry-run --json
#   - default exclusion of _build/deps/node_modules and minified vendor JS
#   - default exclusion of *_report.json (e.g. sites/promo/scripts/phase1_report.json)
#   - --include-vendor opens vendor inclusion
#   - profile core < profile full (file-count + bytes)
#   - profile forensic enables generated/reports/vendor
#   - --since HEAD~1 produces incremental file list
#   - --app prismatic_web limits selection to that app + root context
#   - --snapshot creates the expected snapshot files
#   - --ci creates an artifact bundle
#   - --verify succeeds on a freshly-generated archive
#   - dirty tree fails by default; --allow-dirty proceeds and marks manifest
#   - manifest member counts match tar listing
#   - excluded_large_candidates is populated
#   - profiles that claim to exclude source (infra, promo) really do
#   - the manifest's reproducibility block matches the archive it describes
#   - two consecutive builds of the same profile are byte-identical
#   - no v3/v5 scripts on disk; no live references in docs/justfile/CI
# ═══════════════════════════════════════════════════════════════════════════════

if [[ -t 1 ]]; then
  RED=$'\033[0;31m' GREEN=$'\033[0;32m' YELLOW=$'\033[1;33m' BLUE=$'\033[0;34m' NC=$'\033[0m'
else
  RED='' GREEN='' YELLOW='' BLUE='' NC=''
fi

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAIL_DETAILS=()

cd "$(dirname "$0")/.."
SCRIPT_PATH="./scripts/pack-sources.sh"

OUTPUT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-test-XXXXXX")"
SNAP_OUTDIR="$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-snap-XXXXXX")"

cleanup() {
  rm -rf "$OUTPUT_DIR" "$SNAP_OUTDIR" 2>/dev/null || true
  rm -rf "${FIXTURE_REPO:-}" "${FIXTURE_OUT:-}" 2>/dev/null || true
  for f in "${CREATED_ARCHIVES[@]:-}"; do
    [[ -n "$f" && -f "$f" ]] && rm -f "$f" "${f}.manifest.json" 2>/dev/null || true
  done
}
trap cleanup EXIT INT TERM

CREATED_ARCHIVES=()

run_test() {
  local name="$1"; shift
  TESTS_RUN=$((TESTS_RUN + 1))
  printf "  %-66s " "$name"
  local out rc
  out="$("$@" 2>&1)" && rc=0 || rc=$?
  if [[ "$rc" -eq 0 ]]; then
    printf "%b\n" "${GREEN}PASS${NC}"
    TESTS_PASSED=$((TESTS_PASSED + 1))
  else
    printf "%b\n" "${RED}FAIL${NC}"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAIL_DETAILS+=("$name | $out")
  fi
}

assert_contains() {
  [[ "$1" == *"$2"* ]] || { echo "expected to contain: $2" >&2; return 1; }
}

assert_not_contains() {
  [[ "$1" != *"$2"* ]] || { echo "expected NOT to contain: $2" >&2; return 1; }
}

# ─── smoke tests ────────────────────────────────────────────────────────────

t_script_exists() {
  [[ -x "$SCRIPT_PATH" ]] || { echo "$SCRIPT_PATH not executable"; return 1; }
}

t_help_works() {
  local out
  out=$("$SCRIPT_PATH" --help 2>&1)
  assert_contains "$out" "USAGE:"
  assert_contains "$out" "--profile"
  assert_contains "$out" "--snapshot"
  assert_contains "$out" "--include-vendor"
  assert_contains "$out" "--include-lockfiles"
  assert_contains "$out" "--ci"
  assert_contains "$out" "--allow-dirty"
}

t_version() {
  local out
  out=$("$SCRIPT_PATH" --version 2>&1)
  assert_contains "$out" "pack-sources"
  assert_contains "$out" "6"
}

t_no_legacy_shims_exist() {
  if [[ -e scripts/pack-sources-v3.sh ]]; then
    echo "scripts/pack-sources-v3.sh still exists; should be deleted"; return 1
  fi
  if [[ -e scripts/pack-sources-v5.sh ]]; then
    echo "scripts/pack-sources-v5.sh still exists; should be deleted"; return 1
  fi
}

# ─── dry-run ────────────────────────────────────────────────────────────────

t_dry_run_basic() {
  local out
  out=$("$SCRIPT_PATH" --dry-run 2>&1)
  assert_contains "$out" "Dry Run"
  assert_contains "$out" "would be included"
  assert_not_contains "$out" "/_build/"
  assert_not_contains "$out" "/deps/"
  assert_not_contains "$out" "/node_modules/"
}

t_dry_run_creates_no_files() {
  local before after
  before=$(ls -1 "$OUTPUT_DIR" 2>/dev/null | wc -l | tr -d ' ')
  "$SCRIPT_PATH" --dry-run --output-dir "$OUTPUT_DIR" >/dev/null 2>&1
  after=$(ls -1 "$OUTPUT_DIR" 2>/dev/null | wc -l | tr -d ' ')
  [[ "$before" == "$after" ]] || { echo "dry-run created files"; return 1; }
}

t_dry_run_json_parses() {
  command -v jq >/dev/null 2>&1 || { echo "jq missing — skipping"; return 0; }
  local json
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  echo "$json" | jq . >/dev/null
  echo "$json" | jq -e '.dry_run == true' >/dev/null
  echo "$json" | jq -e '.file_count > 0' >/dev/null
  echo "$json" | jq -e '.profile == "balanced"' >/dev/null
  echo "$json" | jq -e '.member_count > 0' >/dev/null
  echo "$json" | jq -e '.regular_file_count > 0' >/dev/null
  echo "$json" | jq -e '.exclusion_reason_counts != null' >/dev/null
}

# ─── default exclusion policy ──────────────────────────────────────────────

t_default_excludes_build_deps_node_modules() {
  local list
  list=$("$SCRIPT_PATH" --dry-run --verbose 2>/dev/null || true)
  ! grep -qE '(^|/)(\.\/)?(_build|deps|node_modules)/' <<< "$list"
}

t_default_excludes_min_js() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '[.top_largest_included[].path | select(test("\\.min\\.(js|css)$"))] | length == 0' >/dev/null
}

t_default_excludes_phase_report_json() {
  # The report leakage that prompted the v6 rewrite — must not appear in default
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '[.top_largest_included[].path | select(test("phase[0-9]+_?report.*\\.json$"))] | length == 0' >/dev/null
  # Generic *report*.json catch
  echo "$json" | jq -e '[.top_largest_included[].path | select(test("(^|/)[^/]*report[^/]*\\.json$"))] | length == 0' >/dev/null
}

t_default_excludes_low_signal_options() {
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

t_include_vendor_changes_options() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --include-vendor --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.options.vendor == true' >/dev/null
}

t_include_reports_opens_reports() {
  command -v jq >/dev/null 2>&1 || return 0
  local with_count without_count
  with_count=$("$SCRIPT_PATH" --include-reports --dry-run --json 2>/dev/null | jq '.file_count')
  without_count=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$with_count" -ge "$without_count" ]] || {
    echo "expected --include-reports to add files; with=$with_count without=$without_count"; return 1
  }
}

t_excluded_large_candidates_populated() {
  command -v jq >/dev/null 2>&1 || return 0
  local json count
  json=$("$SCRIPT_PATH" --dry-run --json 2>/dev/null)
  count=$(echo "$json" | jq '.top_excluded_large | length')
  [[ "$count" -gt 0 ]] || {
    echo "expected non-empty top_excluded_large in this repo, got 0"; return 1
  }
}

# ─── profiles ───────────────────────────────────────────────────────────────

t_profile_core_smaller_than_full() {
  command -v jq >/dev/null 2>&1 || return 0
  local core_count full_count
  core_count=$("$SCRIPT_PATH" --profile core --dry-run --json 2>/dev/null | jq '.file_count')
  full_count=$("$SCRIPT_PATH" --profile full --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$core_count" -lt "$full_count" ]] \
    || { echo "core=$core_count full=$full_count (core should be smaller)"; return 1; }
}

t_profile_default_alias_works() {
  command -v jq >/dev/null 2>&1 || return 0
  "$SCRIPT_PATH" --profile default --dry-run --json 2>/dev/null \
    | jq -e '.profile == "default"' >/dev/null
}

t_profile_forensic_includes_generated() {
  command -v jq >/dev/null 2>&1 || return 0
  local json
  json=$("$SCRIPT_PATH" --profile forensic --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.options.generated == true' >/dev/null
  echo "$json" | jq -e '.options.reports == true' >/dev/null
  echo "$json" | jq -e '.options.vendor == true' >/dev/null
}

t_profile_llm_max_is_zip_sweep_superset() {
  command -v jq >/dev/null 2>&1 || return 0
  local json full_count max_count
  json=$("$SCRIPT_PATH" --profile llm-max --dry-run --json 2>/dev/null)
  echo "$json" | jq -e '.format == "zip"' >/dev/null || { echo "llm-max must be zip"; return 1; }
  echo "$json" | jq -e '.options.reports == true and .options.generated == true and .options.lockfiles == true' >/dev/null \
    || { echo "llm-max must enable reports/generated/lockfiles"; return 1; }
  max_count=$(echo "$json" | jq '.file_count')
  full_count=$("$SCRIPT_PATH" --profile full --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$max_count" -gt "$full_count" ]] \
    || { echo "llm-max=$max_count full=$full_count (llm-max sweep should be a superset)"; return 1; }
  # Sweep must never leak binaries, GeoIP DBs, dictionaries or secrets.
  echo "$json" | jq -e '[.breakdown_by_extension | keys[]] | any(. == ".png" or . == ".mmdb" or . == ".pdf" or . == ".jpg") | not' >/dev/null \
    || { echo "llm-max leaked binary extensions"; return 1; }
}

# ─── incremental + app targeting ──────────────────────────────────────────

t_since_head1_incremental() {
  command -v jq >/dev/null 2>&1 || return 0
  local since_count full_count
  since_count=$("$SCRIPT_PATH" --since HEAD~1 --dry-run --json 2>/dev/null | jq '.file_count')
  full_count=$("$SCRIPT_PATH" --profile full --dry-run --json 2>/dev/null | jq '.file_count')
  [[ "$since_count" -lt "$full_count" ]] \
    || { echo "incremental=$since_count full=$full_count"; return 1; }
}

t_app_targeting_limits_selection() {
  command -v jq >/dev/null 2>&1 || return 0
  [[ -d apps/prismatic_web ]] || { echo "skip — apps/prismatic_web missing"; return 0; }
  local json count
  json=$("$SCRIPT_PATH" --app prismatic_web --dry-run --json 2>/dev/null)
  count=$(echo "$json" | jq -r '.breakdown_by_app | to_entries | map(select(.key == "prismatic_web")) | .[0].value // 0')
  [[ "$count" -gt 100 ]] || { echo "expected >100 files under prismatic_web, got $count"; return 1; }
}

# ─── argument validation ───────────────────────────────────────────────────

t_unknown_option_fails() {
  set +e
  "$SCRIPT_PATH" --bogus-option 2>/dev/null
  local rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || return 1
}

t_format_validation() {
  set +e
  local out
  out=$("$SCRIPT_PATH" --format brotli 2>&1)
  local rc=$?
  set -e
  [[ "$rc" -ne 0 ]]
  assert_contains "$out" "Unknown format"
}

t_compress_validation() {
  set +e
  "$SCRIPT_PATH" --compress 0 --dry-run 2>/dev/null
  local rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || return 1
}

t_profile_rejects_unknown() {
  set +e
  local out
  out=$("$SCRIPT_PATH" --profile nonexistent 2>&1)
  local rc=$?
  set -e
  [[ "$rc" -ne 0 ]] && assert_contains "$out" "Unknown profile"
}

# ─── dirty tree handling ───────────────────────────────────────────────────

t_dirty_tree_fails_real_archive() {
  # If the working tree happens to be clean we can't test this — skip.
  if [[ -z "$(git status --porcelain 2>/dev/null)" ]]; then
    echo "skip — working tree is clean"; return 0
  fi
  set +e
  local out
  out=$("$SCRIPT_PATH" --output-dir "$OUTPUT_DIR" --quiet 2>&1)
  local rc=$?
  set -e
  [[ "$rc" -ne 0 ]] || { echo "expected failure on dirty tree without --allow-dirty"; return 1; }
  assert_contains "$out" "dirty"
}

t_dirty_tree_dry_run_succeeds() {
  # --dry-run must NOT fail on dirty tree
  "$SCRIPT_PATH" --dry-run >/dev/null 2>&1 \
    || { echo "dry-run failed on dirty tree (should be allowed)"; return 1; }
}

t_allow_dirty_succeeds_and_marks_manifest() {
  command -v jq >/dev/null 2>&1 || return 0
  if [[ -z "$(git status --porcelain 2>/dev/null)" ]]; then
    echo "skip — working tree is clean"; return 0
  fi
  local rc=0
  "$SCRIPT_PATH" --allow-dirty --profile core --output-dir "$OUTPUT_DIR" --quiet >/dev/null 2>&1 || rc=$?
  [[ "$rc" -eq 0 ]] || { echo "--allow-dirty should succeed; rc=$rc"; return 1; }
  local manifest
  manifest=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz.manifest.json 2>/dev/null | head -1)
  [[ -f "$manifest" ]] || { echo "no manifest"; return 1; }
  jq -e '.git.dirty == true' "$manifest" >/dev/null \
    || { echo "manifest does not record dirty=true"; return 1; }
  jq -e '.git.dirty_changed_count >= 0' "$manifest" >/dev/null
  jq -e '.options.allow_dirty == true' "$manifest" >/dev/null
}

# ─── archive integration tests ─────────────────────────────────────────────

t_real_archive_core() {
  mkdir -p "$OUTPUT_DIR"
  "$SCRIPT_PATH" --profile core --allow-dirty --output-dir "$OUTPUT_DIR" --quiet >/dev/null 2>&1
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -n "$archive" && -f "$archive" ]] || { echo "no archive produced"; return 1; }
  CREATED_ARCHIVES+=("$archive")
  [[ -f "${archive}.manifest.json" ]] || { echo "manifest missing"; return 1; }
}

# Regression: append_to_archive() cds into the meta dir before calling zip;
# with a relative archive path the _meta layer used to land in a throwaway
# zip inside TEMP_DIR and the real archive shipped without it.
t_llm_meta_layer_survives_relative_output() {
  command -v unzip >/dev/null 2>&1 || return 0
  local rel_dir="tmp/pack-sources-meta-test-$$"
  mkdir -p "$rel_dir"
  "$SCRIPT_PATH" --profile core --format zip --llm-meta --allow-dirty \
    --output-dir "$rel_dir" --quiet >/dev/null 2>&1
  local archive
  archive=$(ls -1t "$rel_dir"/prismatic-platform-core-*.zip 2>/dev/null | head -1)
  [[ -n "$archive" && -f "$archive" ]] || { rm -rf "$rel_dir"; echo "no zip produced"; return 1; }
  local listing rc=0
  listing=$(unzip -Z1 "$archive")
  grep -qx 'AI_README.md' <<<"$listing" || { echo "root AI_README.md missing"; rc=1; }
  grep -qx '_meta/git/HEAD.txt' <<<"$listing" || { echo "_meta/git/HEAD.txt missing"; rc=1; }
  grep -qx '_meta/repo/apps.tsv' <<<"$listing" || { echo "_meta/repo/apps.tsv missing"; rc=1; }
  rm -rf "$rel_dir"
  return $rc
}

# The sweep net is the widest selection path (tracked + untracked); assert the
# categorize() secret filter actually executes against sweep-appended paths so
# credentials can never reach a shareable LLM upload archive.
# append_to_archive has a separate tar rebuild path; regression-test it too
# (the zip path is covered by t_llm_meta_layer_survives_relative_output).
t_llm_meta_layer_survives_targz() {
  local rel_dir="tmp/pack-sources-meta-tgz-$$"
  mkdir -p "$rel_dir"
  "$SCRIPT_PATH" --profile core --format tar.gz --llm-meta --allow-dirty \
    --output-dir "$rel_dir" --quiet >/dev/null 2>&1
  local archive
  archive=$(ls -1t "$rel_dir"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -n "$archive" && -f "$archive" ]] || { rm -rf "$rel_dir"; echo "no tar.gz produced"; return 1; }
  local listing rc=0
  listing=$(tar -tzf "$archive" 2>/dev/null)
  grep -qx 'AI_README.md' <<<"$listing" || { echo "tar.gz: AI_README.md missing"; rc=1; }
  grep -qx '_meta/git/HEAD.txt' <<<"$listing" || { echo "tar.gz: _meta/git/HEAD.txt missing"; rc=1; }
  rm -rf "$rel_dir"
  return $rc
}

t_sweep_excludes_secret_files() {
  local fix="pack-secret-fixture-$$"
  mkdir -p "$fix"
  printf 'SECRET=1\n' > "$fix/.env.local"
  printf 'fake-key\n'  > "$fix/id_rsa"
  printf '{}\n'        > "$fix/credentials.json"
  printf 'fake-pem\n'  > "$fix/server.pem"
  # non-canonical shapes the curated allowlist would never pull in (sweep risk)
  printf 'token\n'     > "$fix/.npmrc"
  printf 'machine x\n' > "$fix/.netrc"
  printf '{}\n'        > "$fix/my-service-account-prod.json"
  printf 'k=v\n'       > "$fix/prod.tfvars"
  printf '{}\n'        > "$fix/slack_api_key_backup.json"
  # innocently named file whose CONTENT is a secret (content-scan layer)
  printf -- '-----BEGIN RSA PRIVATE KEY-----\nfake\n-----END RSA PRIVATE KEY-----\n' > "$fix/deploy-notes.md"
  printf 'aws_key = AKIAIOSFODNN7EXAMPLE\n' > "$fix/config-sample.toml"
  printf 'jwt = eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.x\n' > "$fix/session-dump.txt"
  printf 'ok\n'        > "$fix/readme-canary.md"
  local listing rc=0
  listing=$("$SCRIPT_PATH" --profile llm-max --dry-run --print-list --quiet 2>/dev/null)
  grep -q "^$fix/readme-canary\.md$" <<<"$listing" \
    || { echo "canary not swept — fixture never reached selection, test is vacuous"; rc=1; }
  for f in .env.local id_rsa credentials.json server.pem .npmrc .netrc my-service-account-prod.json prod.tfvars slack_api_key_backup.json deploy-notes.md config-sample.toml session-dump.txt; do
    grep -q "^$fix/$f$" <<<"$listing" && { echo "secret leaked into sweep listing: $fix/$f"; rc=1; }
  done
  rm -rf "$fix"
  return $rc
}

# ─── hermetic fixture repository ────────────────────────────────────────────
#
# The real tree cannot prove the exclusion rules any more, and that is the
# point: after these fixes nothing that trips verify_archive can be selected
# from it, and planting files in the working repository would race whatever
# else is running there. So build a throwaway git repo, copy the script under
# test into it, and drive the real binary against a tree we control.
#
# ID_RSA/Id_rsa and my.PEM/my.pem collide on a case-insensitive macOS volume,
# so the case variants are covered by the unit suite's classifier table; this
# fixture carries one of each pair.
FIXTURE_REPO="${TMPDIR:-/tmp}/pack-sources-fixture-$$"
FIXTURE_OUT="${TMPDIR:-/tmp}/pack-sources-fixture-out-$$"

FIXTURE_SECRET_NAMES=(
  .env-production .env_local local.env prod.env config/production.env secrets.env
  .ENV ID_RSA my.PEM .envrc.example gcp-credentials.json google_credentials.yaml
  client_secret_1234.json serviceAccount.json terraform.tfvars.json .env.production
)
FIXTURE_TEMPLATE_NAMES=(
  .env.production.template .env.staging.example .env.test.sample .env.dev.dist
)
FIXTURE_NON_ASCII_PATH='docs/čeština-poznámky.md'

fixture_repo_init() {
  [[ -d "$FIXTURE_REPO/.git" ]] && return 0
  local r="$FIXTURE_REPO" n
  mkdir -p "$r/scripts" "$r/config" "$r/apps/demo/lib" "$r/_build" "$r/docs" "$r/.zed" "$FIXTURE_OUT"
  cp "$SCRIPT_PATH" "$r/scripts/pack-sources.sh"
  chmod +x "$r/scripts/pack-sources.sh"
  printf '# Demo\n'               > "$r/README.md"
  printf '# Claude\n'             > "$r/CLAUDE.md"
  printf '# Agents\n'             > "$r/AGENTS.md"
  printf 'defmodule D do\nend\n'  > "$r/mix.exs"
  printf 'import Config\n'        > "$r/config/config.exs"
  printf 'defmodule Demo do\nend\n' > "$r/apps/demo/lib/demo.ex"
  printf 'canary\n'               > "$r/sweep-canary.md"
  printf 'leak\n'                 > "$r/_build/leak.txt"
  # a key under a path categorize() resolves to "build" before it ever reaches
  # the secret rules — --include must still refuse it
  printf 'pem\n'                  > "$r/.zed/deploy.pem"
  for n in "${FIXTURE_SECRET_NAMES[@]}"; do
    mkdir -p "$r/$(dirname "$n")"
    printf 'PLACEHOLDER=1\n' > "$r/$n"
  done
  for n in "${FIXTURE_TEMPLATE_NAMES[@]}"; do
    printf 'API_KEY=replace-me\n' > "$r/$n"
  done
  printf 'ahoj\n' > "$r/$FIXTURE_NON_ASCII_PATH"
  git -C "$r" init -q
  git -C "$r" config user.email pack@test
  git -C "$r" config user.name  pack-test
  git -C "$r" config commit.gpgsign false
  git -C "$r" add -A
  git -C "$r" -c core.hooksPath=/nonexistent commit -q -m "fixture tree"
}

fixture_pack() { ( cd "$FIXTURE_REPO" && ./scripts/pack-sources.sh "$@" ); }

# --print-list output is interleaved with the dry-run report, whose lines are
# all indented; a bare path is therefore an exact whole-line match.
fixture_selection() { fixture_pack --sweep --dry-run --print-list --quiet 2>/dev/null; }

# F3: every path shape measured as escaping the old categorize() must now be
# excluded, and the sweep must actually have reached the fixture.
t_secret_name_shapes_are_excluded() {
  fixture_repo_init
  local list rc=0 n
  list=$(fixture_selection)
  grep -qx 'sweep-canary.md' <<<"$list" \
    || { echo "canary absent — the sweep never reached the fixture, test would be vacuous"; return 1; }
  for n in "${FIXTURE_SECRET_NAMES[@]}" .zed/deploy.pem; do
    grep -qxF "$n" <<<"$list" && { echo "secret-shaped path selected: $n"; rc=1; }
  done
  return $rc
}

# F3 exception: the four template suffixes are configuration surface and ship.
t_env_templates_are_included() {
  fixture_repo_init
  local list rc=0 n
  list=$(fixture_selection)
  for n in "${FIXTURE_TEMPLATE_NAMES[@]}"; do
    grep -qxF "$n" <<<"$list" || { echo "environment template dropped: $n"; rc=1; }
  done
  return $rc
}

# F2: --include is an escape hatch for binaries/bulk data/generated files, not
# a way to resurrect a credential. `--include .` re-adds literally everything.
t_include_cannot_readd_secrets() {
  fixture_repo_init
  local list err rc=0 n
  err=$(fixture_pack --dry-run --print-list --quiet --include '.' 2>&1 >/dev/null)
  list=$(fixture_pack --dry-run --print-list --quiet --include '.' 2>/dev/null)
  grep -q -- '--include refused' <<<"$err" \
    || { echo "no refusal reported on stderr; got: $err"; rc=1; }
  for n in "${FIXTURE_SECRET_NAMES[@]}" .zed/deploy.pem; do
    grep -qxF "$n" <<<"$list" && { echo "--include resurrected secret: $n"; rc=1; }
  done
  grep -qxF '_build/leak.txt' <<<"$list" \
    || { echo "--include no longer re-adds non-secret paths — escape hatch broken"; rc=1; }
  return $rc
}

# F1: verify_archive's verdict is a gate. `--include ^_build/` is a legitimate
# escape-hatch use that produces an archive verification must reject.
t_auto_verify_gate_fails_the_run() {
  fixture_repo_init
  local out rc=0 dir="$FIXTURE_OUT/gate-fail"
  rm -rf "$dir"; mkdir -p "$dir"
  out=$(fixture_pack --include '^_build/' --output-dir "$dir" 2>&1) || rc=$?
  [[ "$rc" -ne 0 ]] || { echo "run exited 0 despite failing verification"; return 1; }
  assert_contains "$out" "Auto-verification FAILED" || return 1
  assert_contains "$out" "Build/dep directory leakage" || return 1
  assert_contains "$out" "_build/leak.txt" || return 1
  ls -1 "$dir"/prismatic-platform-*.tar.gz >/dev/null 2>&1 \
    && { echo "the rejected archive was left on disk"; return 1; }
  return 0
}

# F1: the escape hatch exists, is opt-in, and is recorded in the manifest.
t_auto_verify_escape_hatch_is_opt_in() {
  fixture_repo_init
  local out rc=0 archive dir="$FIXTURE_OUT/gate-allow"
  rm -rf "$dir"; mkdir -p "$dir"
  out=$(fixture_pack --include '^_build/' --allow-verify-failure --output-dir "$dir" 2>&1) || rc=$?
  [[ "$rc" -eq 0 ]] || { echo "--allow-verify-failure should still exit 0; rc=$rc"; return 1; }
  assert_contains "$out" "Auto-verification FAILED" || return 1
  archive=$(ls -1t "$dir"/prismatic-platform-*.tar.gz 2>/dev/null | head -1)
  [[ -n "$archive" ]] || { echo "archive was not kept"; return 1; }
  command -v jq >/dev/null 2>&1 || return 0
  jq -e '.options.allow_verify_failure == true' "${archive}.manifest.json" >/dev/null \
    || { echo "manifest does not record options.allow_verify_failure"; return 1; }
}

# F5: git C-quotes non-ASCII paths unless core.quotePath=false; a quoted path
# is not a path and used to vanish between the sweep and the archive.
t_non_ascii_paths_reach_the_selection() {
  fixture_repo_init
  local list
  list=$(fixture_selection)
  grep -q '^"' <<<"$list" && { echo "C-quoted path present in the selection"; return 1; }
  grep -qxF "$FIXTURE_NON_ASCII_PATH" <<<"$list" \
    || { echo "non-ASCII path missing from the selection: $FIXTURE_NON_ASCII_PATH"; return 1; }
  return 0
}

# F5: the sweep's `not a regular file` branch counts and names what it drops.
t_sweep_reports_dropped_paths() {
  fixture_repo_init
  ln -sfn /nonexistent/pack-sources-target "$FIXTURE_REPO/dangling-link"
  local err rc=0
  err=$(fixture_pack --sweep --dry-run --quiet 2>&1 >/dev/null) || rc=$?
  rm -f "$FIXTURE_REPO/dangling-link"
  [[ "$rc" -eq 0 ]] || { echo "dry-run failed: $err"; return 1; }
  assert_contains "$err" "Sweep dropped 1 path" || return 1
  assert_contains "$err" "dangling-link" || return 1
}

# F5, real tree: 876 tracked files carry non-ASCII bytes in their names. They
# were unreachable — the sweep dropped them, the curated regexes could not match
# a leading quote — and nothing said so.
t_real_repo_non_ascii_paths_are_reachable() {
  local list n
  list=$("$SCRIPT_PATH" --sweep --dry-run --print-list --quiet 2>/dev/null)
  [[ "$(grep -c '^"' <<<"$list" || true)" -eq 0 ]] \
    || { echo "C-quoted paths present in the selection"; return 1; }
  n=$(LC_ALL=C grep -c '[^ -~]' <<<"$list" || true)
  [[ "$n" -ge 100 ]] \
    || { echo "only $n non-ASCII paths selected; the ~876 C-quoted tracked files are still unreachable"; return 1; }
}

# F4: the generated _meta/ layer ships verbatim git history and was appended to
# the archive unscanned. `git status --porcelain` is copied into
# _meta/git/HEAD.txt, so an untracked file whose NAME is token-shaped puts a
# real match into the layer without touching the repository's contents.
t_meta_layer_is_secret_scanned() {
  local fixture="AKIAIOSFODNN7EXAMPLE-pack-sources-meta-fixture.txt"
  local rel_dir="tmp/pack-sources-meta-scan-$$"
  printf 'not a real key; this file exists for its NAME\n' > "$fixture"
  mkdir -p "$rel_dir"
  LLM_META_PATCH_COMMITS=3 "$SCRIPT_PATH" --profile core --format tar.gz --llm-meta \
    --allow-dirty --output-dir "$rel_dir" --quiet >/dev/null 2>&1 || true
  local archive rc=0 head_txt
  archive=$(ls -1t "$rel_dir"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  if [[ -z "$archive" ]]; then
    rm -rf "$rel_dir" "$fixture"; echo "no archive produced"; return 1
  fi
  head_txt=$(tar -xzOf "$archive" _meta/git/HEAD.txt 2>/dev/null || true)
  grep -q 'AKIAIOSFODNN7EXAMPLE' <<<"$head_txt" \
    && { echo "token-shaped string shipped verbatim in _meta/git/HEAD.txt"; rc=1; }
  grep -q 'REDACTED-BY-PACK-SOURCES' <<<"$head_txt" \
    || { echo "no redaction marker in _meta/git/HEAD.txt — the scan did not run, or the fixture never reached it (test would be vacuous)"; rc=1; }
  tar -tzf "$archive" 2>/dev/null | grep -qx '_meta/secret-scan.txt' \
    || { echo "_meta/secret-scan.txt missing from the archive"; rc=1; }
  rm -rf "$rel_dir" "$fixture"
  return $rc
}

t_archive_no_build_deps_leakage() {
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -f "$archive" ]] || { echo "no archive available"; return 1; }
  ! tar -tzf "$archive" 2>/dev/null | grep -E '^_build/|/_build/|^deps/|/deps/|^node_modules/|/node_modules/' >/dev/null
}

t_archive_no_min_js() {
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -f "$archive" ]] || { echo "no archive available"; return 1; }
  ! tar -tzf "$archive" 2>/dev/null | grep -E '\.min\.(js|css)$' >/dev/null
}

t_archive_no_compiled_outputs() {
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -f "$archive" ]] || { echo "no archive available"; return 1; }
  ! tar -tzf "$archive" 2>/dev/null \
    | grep -E '\.(beam|so|dylib|a|o|ez|plt|class|jar|exe|dll|wasm)$' >/dev/null
}

t_archive_no_phase_report() {
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -f "$archive" ]] || { echo "no archive available"; return 1; }
  ! tar -tzf "$archive" 2>/dev/null | grep -E 'phase[0-9]+_report\.json$' >/dev/null
}

t_verify_succeeds_on_real_archive() {
  local archive
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -f "$archive" ]] || { echo "no archive available"; return 1; }
  "$SCRIPT_PATH" --verify "$archive" >/dev/null 2>&1
}

t_manifest_is_valid_json() {
  command -v jq >/dev/null 2>&1 || return 0
  local manifest
  manifest=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz.manifest.json 2>/dev/null | head -1)
  [[ -f "$manifest" ]] || { echo "no manifest available"; return 1; }
  jq . "$manifest" >/dev/null
  jq -e '.archive.checksum_sha256 | length == 64' "$manifest" >/dev/null
  jq -e '.archive.member_count > 0' "$manifest" >/dev/null
  jq -e '.archive.regular_file_count > 0' "$manifest" >/dev/null
  jq -e '.git.commit_full | length > 0' "$manifest" >/dev/null
  jq -e '.options.profile == "core"' "$manifest" >/dev/null
  jq -e '.breakdown.by_app != null' "$manifest" >/dev/null
  jq -e '.breakdown.exclusion_reason_counts != null' "$manifest" >/dev/null
}

t_manifest_member_count_matches_listing() {
  command -v jq >/dev/null 2>&1 || return 0
  local archive manifest tar_count manifest_count
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  manifest="${archive}.manifest.json"
  [[ -f "$archive" && -f "$manifest" ]] || { echo "archive/manifest missing"; return 1; }
  tar_count=$(tar -tzf "$archive" 2>/dev/null | wc -l | tr -d ' ')
  manifest_count=$(jq -r '.archive.member_count' "$manifest")
  local diff=$((tar_count - manifest_count))
  [[ "${diff#-}" -le 2 ]] \
    || { echo "tar=$tar_count manifest=$manifest_count (drift > 2)"; return 1; }
}

t_manifest_excluded_large_candidates_populated() {
  command -v jq >/dev/null 2>&1 || return 0
  local manifest count
  manifest=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz.manifest.json 2>/dev/null | head -1)
  [[ -f "$manifest" ]] || { echo "no manifest"; return 1; }
  count=$(jq '.breakdown.excluded_large_candidates | length' "$manifest")
  [[ "$count" -gt 0 ]] \
    || { echo "expected non-empty excluded_large_candidates in this repo"; return 1; }
}

# ─── snapshot / CI tests ───────────────────────────────────────────────────

t_snapshot_creates_expected_files() {
  "$SCRIPT_PATH" --snapshot --profile core --allow-dirty --output-dir "$SNAP_OUTDIR" \
    --intent "test snapshot" --focus "apps/,scripts/" \
    --quiet >/dev/null 2>&1
  local snap
  snap=$(ls -1td "$SNAP_OUTDIR"/snapshot-* 2>/dev/null | head -1)
  [[ -d "$snap" ]] || { echo "no snapshot dir"; return 1; }
  for f in INTENT.md FOCUS.md AI_README.md SNAPSHOT_REPORT.md UPLOAD_INSTRUCTIONS.md summary.json; do
    [[ -f "$snap/$f" ]] || { echo "missing $f"; return 1; }
  done
  ls "$snap"/prismatic-platform-*.tar.gz >/dev/null 2>&1 \
    || { echo "archive missing in snapshot"; return 1; }
}

t_snapshot_summary_json_parses() {
  command -v jq >/dev/null 2>&1 || return 0
  local snap summary
  snap=$(ls -1td "$SNAP_OUTDIR"/snapshot-* 2>/dev/null | head -1)
  summary="$snap/summary.json"
  [[ -f "$summary" ]] || { echo "no summary.json"; return 1; }
  jq . "$summary" >/dev/null
  jq -e '.archive.sha256 | length == 64' "$summary" >/dev/null
}

t_ci_creates_artifact_bundle() {
  local ci_outdir
  ci_outdir="$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-ci-XXXXXX")"
  "$SCRIPT_PATH" --ci --profile core --output-dir "$ci_outdir" \
    --allow-dirty --quiet >/dev/null 2>&1
  ls "$ci_outdir"/snapshot-*.tar.gz >/dev/null 2>&1 \
    || { echo "no CI artifact bundle"; rm -rf "$ci_outdir"; return 1; }
  rm -rf "$ci_outdir"
}

t_intent_file_uses_provided_text() {
  local snap
  snap=$(ls -1td "$SNAP_OUTDIR"/snapshot-* 2>/dev/null | head -1)
  grep -q "test snapshot" "$snap/INTENT.md"
}

t_focus_file_lists_paths() {
  local snap
  snap=$(ls -1td "$SNAP_OUTDIR"/snapshot-* 2>/dev/null | head -1)
  grep -q "apps/" "$snap/FOCUS.md"
  grep -q "scripts/" "$snap/FOCUS.md"
}

# ─── deprecated flag accepted as no-op ──────────────────────────────────────

t_legacy_upload_flag_accepted_as_noop() {
  set +e
  local out
  out=$("$SCRIPT_PATH" --upload --dry-run --json 2>&1)
  local rc=$?
  set -e
  [[ "$rc" -eq 0 ]] || { echo "--upload should be accepted (deprecation warn); rc=$rc"; return 1; }
  assert_contains "$out" "deprecated"
}

# ─── repository hygiene: no live v3/v5 refs ──────────────────────────────

t_no_live_v3_v5_refs_in_justfile_or_ci() {
  # justfile + CI must NOT invoke v3/v5 — they should hit the canonical script.
  if grep -RnE 'pack-sources-(v3|v5)\.sh' justfile Justfile .gitlab-ci .github 2>/dev/null \
       | grep -v '^Binary' >/dev/null; then
    grep -RnE 'pack-sources-(v3|v5)\.sh' justfile Justfile .gitlab-ci .github 2>/dev/null
    return 1
  fi
}

# ─── profile honesty: profiles that claim to exclude source must do so ─────
#
# `select_all_relevant_files` used to add ^apps/[^/]+/lib/.*\.ex$ with no
# profile gate, so --profile infra ("Scripts, CI, Docker, configs only") and
# --profile promo ("Static-site focus") both shipped the whole codebase.

# Count apps/*/lib source members in a profile's final selection. --print-list
# emits the post-filter selection after a human-readable preamble, so the match
# anchors on the path shape rather than on line position.
_profile_lib_source_count() {
  "$SCRIPT_PATH" --profile "$1" --dry-run --print-list --quiet 2>/dev/null \
    | grep -cE '^apps/[^/]+/lib/.*\.(ex|heex|eex|leex)$' || true
}

t_profile_infra_excludes_application_source() {
  local n
  n=$(_profile_lib_source_count infra)
  [[ "$n" -eq 0 ]] || {
    echo "--profile infra claims 'Scripts, CI, Docker, configs only' but selected $n apps/*/lib source files"
    return 1
  }
}

t_profile_infra_still_carries_infra() {
  local list
  list=$("$SCRIPT_PATH" --profile infra --dry-run --print-list --quiet 2>/dev/null)
  grep -qE '^scripts/.+\.sh$' <<<"$list" || { echo "infra lost scripts/*.sh"; return 1; }
  grep -qE '^config/.+\.exs$' <<<"$list" || { echo "infra lost config/*.exs"; return 1; }
  grep -qxF 'mix.exs'         <<<"$list" || { echo "infra lost root mix.exs"; return 1; }
  grep -qE '^apps/[^/]+/mix\.exs$' <<<"$list" || { echo "infra lost apps/*/mix.exs"; return 1; }
}

t_profile_promo_excludes_application_source() {
  local n
  n=$(_profile_lib_source_count promo)
  [[ "$n" -eq 0 ]] || {
    echo "--profile promo claims a static-site focus but selected $n apps/*/lib source files"
    return 1
  }
}

t_profile_promo_still_carries_the_site() {
  local list
  list=$("$SCRIPT_PATH" --profile promo --dry-run --print-list --quiet 2>/dev/null)
  grep -qE '^sites/promo/' <<<"$list" || { echo "promo lost sites/promo"; return 1; }
}

t_profile_product_keeps_application_source() {
  # --profile product says "Product-facing source + docs": source belongs here,
  # so this is the guard against over-correcting the two profiles above.
  local n
  n=$(_profile_lib_source_count product)
  [[ "$n" -gt 1000 ]] || { echo "--profile product should keep source, got $n apps/*/lib files"; return 1; }
}

# ─── reproducibility: measured, not asserted ───────────────────────────────
#
# The manifest's reproducibility block used to hard-code four of its five
# fields. These tests re-derive the same facts independently from the archive
# and fail if the manifest disagrees, so a literal cannot creep back in.

# Prints "<ownership> <timestamps>" as yes/no, read straight from the tarball.
_tar_normalization_facts() {
  tar -tvzf "$1" --numeric-owner 2>/dev/null | awk '
    {
      if ($2 ~ /^[0-9]+\/[0-9]+$/) { split($2, o, "/"); u = o[1]; g = o[2]; s = $4 " " $5 }
      else                         { u = $3; g = $4; s = $6 " " $7 " " $8 }
      rows++
      if (u + 0 != 0 || g + 0 != 0) bad = 1
      st[s] = 1
    }
    END {
      n = 0; for (k in st) n++
      printf "%s %s\n", (bad ? "no" : "yes"), (n == 1 ? "yes" : "no")
    }'
}

t_manifest_reproducibility_matches_targz_reality() {
  command -v jq >/dev/null 2>&1 || return 0
  local archive manifest
  archive=$(ls -1t "$OUTPUT_DIR"/prismatic-platform-core-*.tar.gz 2>/dev/null | head -1)
  [[ -n "$archive" && -f "$archive" ]] || { echo "no archive available"; return 1; }
  manifest="${archive}.manifest.json"
  [[ -f "$manifest" ]] || { echo "no manifest available"; return 1; }

  local facts want_own want_ts claimed_own claimed_ts
  facts=$(_tar_normalization_facts "$archive")
  want_own=$([[ "${facts%% *}" == "yes" ]] && echo true || echo false)
  want_ts=$([[  "${facts##* }" == "yes" ]] && echo true || echo false)
  claimed_own=$(jq -r '.reproducibility.normalized_ownership' "$manifest")
  claimed_ts=$(jq  -r '.reproducibility.normalized_timestamps' "$manifest")
  [[ "$claimed_own" == "$want_own" ]] \
    || { echo "normalized_ownership: manifest=$claimed_own archive=$want_own"; return 1; }
  [[ "$claimed_ts" == "$want_ts" ]] \
    || { echo "normalized_timestamps: manifest=$claimed_ts archive=$want_ts"; return 1; }

  local want_order claimed_order
  want_order=$(tar -tzf "$archive" 2>/dev/null | sort -c 2>/dev/null && echo true || echo false)
  claimed_order=$(jq -r '.reproducibility.member_order_sorted' "$manifest")
  [[ "$claimed_order" == "$want_order" ]] \
    || { echo "member_order_sorted: manifest=$claimed_order archive=$want_order"; return 1; }

  jq -e '.reproducibility.format == "tar.gz"' "$manifest" >/dev/null \
    || { echo "reproducibility.format should name the archive format"; return 1; }
  jq -e '.reproducibility.deterministic_tar | type == "boolean"' "$manifest" >/dev/null \
    || { echo "deterministic_tar must be a measured boolean for a tar archive"; return 1; }
  jq -e '.reproducibility.copyfile_disabled == true' "$manifest" >/dev/null \
    || { echo "COPYFILE_DISABLE=1 is exported but copyfile_disabled is not true"; return 1; }
}

t_manifest_reproducibility_zip_reports_zip_properties() {
  command -v jq >/dev/null 2>&1 || return 0
  command -v zipinfo >/dev/null 2>&1 || return 0
  local dir archive manifest rc=0
  dir=$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-zip-repro-XXXXXX")
  # A single small app keeps this fast; the manifest code path is the same one
  # the llm-max/chatgpt zip profiles use.
  "$SCRIPT_PATH" --app prismatic_audit --format zip --allow-dirty \
    --output-dir "$dir" --quiet >/dev/null 2>&1
  archive=$(ls -1t "$dir"/prismatic-platform-*.zip 2>/dev/null | head -1)
  if [[ -z "$archive" || ! -f "$archive" ]]; then
    echo "no zip produced"; rm -rf "$dir"; return 1
  fi
  manifest="${archive}.manifest.json"
  if [[ ! -f "$manifest" ]]; then echo "no manifest"; rm -rf "$dir"; return 1; fi

  # A zip is not made by tar: the tar-only field must say so, not report a
  # tar capability that had no bearing on this archive.
  jq -e '.reproducibility.deterministic_tar == "not_applicable"' "$manifest" >/dev/null \
    || { echo "zip manifest still reports a tar property: $(jq -c '.reproducibility.deterministic_tar' "$manifest")"; rc=1; }
  jq -e '.reproducibility.format == "zip"' "$manifest" >/dev/null \
    || { echo "reproducibility.format should be zip"; rc=1; }

  # zip stores each member's filesystem mtime; whatever the truth is, the
  # manifest must report the measured value rather than a literal true.
  local distinct want claimed
  distinct=$(zipinfo -T "$archive" 2>/dev/null | awk '
    (NF >= 8 && $7 ~ /^[0-9]+\.[0-9]+$/ && length($7) == 15) { s[$7] = 1 }
    END { n = 0; for (k in s) n++; print n }')
  want=$([[ "${distinct:-0}" -eq 1 ]] && echo true || echo false)
  claimed=$(jq -r '.reproducibility.normalized_timestamps' "$manifest")
  [[ "$claimed" == "$want" ]] \
    || { echo "zip normalized_timestamps: manifest=$claimed archive=$want (distinct mtimes=$distinct)"; rc=1; }

  rm -rf "$dir"
  return $rc
}

# ─── determinism: the property the manifest is claiming ────────────────────
#
# Two consecutive builds of the same input must produce byte-identical
# archives. The selection is narrowed to a single small app deliberately: a
# whole-repo build takes tens of seconds, and any edit landing in the working
# tree inside that window would fail the test for a reason that has nothing to
# do with determinism. The archive-construction path exercised here
# (deterministic_tar_flags / create_tar_gz / create_zip) is the same one every
# profile uses.
DET_APP="prismatic_audit"

_build_twice_and_compare() {   # $1 = format, $2..= extra flags
  local fmt="$1"; shift
  local d1 d2 a1 a2 h1 h2 rc=0
  d1=$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-det-a-XXXXXX")
  d2=$(mktemp -d "${TMPDIR:-/tmp}/pack-sources-det-b-XXXXXX")
  # --no-manifest skips the manifest and its auto-verify pass: this is about
  # the archive bytes, and the manifest legitimately differs run to run (it
  # records wall-clock "created" and the pack duration).
  "$SCRIPT_PATH" --app "$DET_APP" --format "$fmt" --allow-dirty --no-manifest \
    --output-dir "$d1" --quiet "$@" >/dev/null 2>&1
  "$SCRIPT_PATH" --app "$DET_APP" --format "$fmt" --allow-dirty --no-manifest \
    --output-dir "$d2" --quiet "$@" >/dev/null 2>&1
  a1=$(ls -1t "$d1"/prismatic-platform-*."$fmt" 2>/dev/null | head -1)
  a2=$(ls -1t "$d2"/prismatic-platform-*."$fmt" 2>/dev/null | head -1)
  if [[ -z "$a1" || -z "$a2" || ! -f "$a1" || ! -f "$a2" ]]; then
    echo "one of the two $fmt builds produced no archive"
    rm -rf "$d1" "$d2"; return 1
  fi
  h1=$(shasum -a 256 "$a1" | awk '{print $1}')
  h2=$(shasum -a 256 "$a2" | awk '{print $1}')
  [[ "$h1" == "$h2" ]] || {
    echo "two consecutive $fmt builds are not byte-identical: $h1 vs $h2"
    rc=1
  }
  rm -rf "$d1" "$d2"
  return $rc
}

t_two_targz_builds_are_byte_identical() {
  _build_twice_and_compare tar.gz
}

t_two_zip_builds_are_byte_identical() {
  # zip is what the llm-max and chatgpt profiles produce.
  _build_twice_and_compare zip
}

# ═══════════════════════════════════════════════════════════════════════════════
# Runner
# ═══════════════════════════════════════════════════════════════════════════════

main() {
  echo ""
  echo "${BLUE}━━ pack-sources.sh canonical test suite ━━${NC}"
  echo ""

  echo "${BLUE}▸ Smoke tests${NC}"
  run_test "script exists and is executable"          t_script_exists
  run_test "--help works"                              t_help_works
  run_test "--version reports v6"                      t_version
  run_test "no v3/v5 shim files on disk"               t_no_legacy_shims_exist

  echo ""
  echo "${BLUE}▸ Dry-run${NC}"
  run_test "--dry-run produces report"                 t_dry_run_basic
  run_test "--dry-run creates no files"                t_dry_run_creates_no_files
  run_test "--dry-run --json parses + has new fields"  t_dry_run_json_parses

  echo ""
  echo "${BLUE}▸ Default exclusion policy${NC}"
  run_test "default excludes _build/deps/node_modules" t_default_excludes_build_deps_node_modules
  run_test "default excludes minified vendor JS"       t_default_excludes_min_js
  run_test "default excludes phase*_report.json"       t_default_excludes_phase_report_json
  run_test "default low-signal toggles all OFF"        t_default_excludes_low_signal_options
  run_test "--include-vendor flips vendor toggle"      t_include_vendor_changes_options
  run_test "--include-reports adds report files"       t_include_reports_opens_reports
  run_test "excluded_large_candidates populated"       t_excluded_large_candidates_populated

  echo ""
  echo "${BLUE}▸ Profiles${NC}"
  run_test "--profile core < --profile full"           t_profile_core_smaller_than_full
  run_test "--profile default works"                   t_profile_default_alias_works
  run_test "--profile forensic enables vendor/gen/rep" t_profile_forensic_includes_generated
  run_test "--profile llm-max is zip sweep superset" t_profile_llm_max_is_zip_sweep_superset
  run_test "--llm-meta layer survives relative output" t_llm_meta_layer_survives_relative_output
  run_test "sweep excludes secret files"               t_sweep_excludes_secret_files
  run_test "--llm-meta layer survives tar.gz format"   t_llm_meta_layer_survives_targz
  run_test "--profile infra excludes apps/*/lib source" t_profile_infra_excludes_application_source
  run_test "--profile infra keeps scripts/CI/configs"  t_profile_infra_still_carries_infra
  run_test "--profile promo excludes apps/*/lib source" t_profile_promo_excludes_application_source
  run_test "--profile promo keeps sites/promo"         t_profile_promo_still_carries_the_site
  run_test "--profile product keeps source"            t_profile_product_keeps_application_source

  echo ""
  echo "${BLUE}▸ Secret exclusion (hermetic fixture repo)${NC}"
  run_test "secret name shapes are excluded"           t_secret_name_shapes_are_excluded
  run_test ".env.*.{template,example,sample,dist} ship" t_env_templates_are_included
  run_test "--include cannot re-add a secret"          t_include_cannot_readd_secrets
  run_test "auto-verification failure fails the run"   t_auto_verify_gate_fails_the_run
  run_test "--allow-verify-failure is opt-in"          t_auto_verify_escape_hatch_is_opt_in
  run_test "non-ASCII paths reach the selection"       t_non_ascii_paths_reach_the_selection
  run_test "sweep counts and names dropped paths"      t_sweep_reports_dropped_paths
  run_test "real tree: non-ASCII paths reachable"      t_real_repo_non_ascii_paths_are_reachable
  run_test "_meta/ layer is content secret-scanned"    t_meta_layer_is_secret_scanned

  echo ""
  echo "${BLUE}▸ Incremental & app targeting${NC}"
  run_test "--since HEAD~1 produces incremental"       t_since_head1_incremental
  run_test "--app prismatic_web limits selection"      t_app_targeting_limits_selection

  echo ""
  echo "${BLUE}▸ Argument validation${NC}"
  run_test "unknown option fails"                      t_unknown_option_fails
  run_test "--format rejects unknown values"           t_format_validation
  run_test "--compress rejects 0"                      t_compress_validation
  run_test "--profile rejects unknown name"            t_profile_rejects_unknown

  echo ""
  echo "${BLUE}▸ Dirty tree handling${NC}"
  run_test "real archive fails on dirty tree (default)" t_dirty_tree_fails_real_archive
  run_test "--dry-run succeeds on dirty tree"          t_dirty_tree_dry_run_succeeds
  run_test "--allow-dirty succeeds + marks manifest"   t_allow_dirty_succeeds_and_marks_manifest

  echo ""
  echo "${BLUE}▸ Real archive (--profile core --allow-dirty)${NC}"
  run_test "produces archive + manifest"               t_real_archive_core
  run_test "archive has no _build/deps/node_modules"   t_archive_no_build_deps_leakage
  run_test "archive has no *.min.js / *.min.css"       t_archive_no_min_js
  run_test "archive has no compiled outputs"           t_archive_no_compiled_outputs
  run_test "archive has no phase*_report.json"         t_archive_no_phase_report
  run_test "--verify passes on fresh archive"          t_verify_succeeds_on_real_archive
  run_test "manifest JSON is valid + complete"         t_manifest_is_valid_json
  run_test "manifest member_count matches tar listing" t_manifest_member_count_matches_listing
  run_test "manifest excluded_large_candidates set"    t_manifest_excluded_large_candidates_populated

  echo ""
  echo "${BLUE}▸ Reproducibility${NC}"
  run_test "manifest repro block matches tar.gz reality" t_manifest_reproducibility_matches_targz_reality
  run_test "zip manifest reports zip properties"       t_manifest_reproducibility_zip_reports_zip_properties
  run_test "two tar.gz builds byte-identical"          t_two_targz_builds_are_byte_identical
  run_test "two zip builds byte-identical"             t_two_zip_builds_are_byte_identical

  echo ""
  echo "${BLUE}▸ Snapshot (--snapshot)${NC}"
  run_test "snapshot creates expected files"           t_snapshot_creates_expected_files
  run_test "snapshot summary.json parses"              t_snapshot_summary_json_parses
  run_test "INTENT.md uses --intent text"              t_intent_file_uses_provided_text
  run_test "FOCUS.md lists --focus paths"              t_focus_file_lists_paths

  echo ""
  echo "${BLUE}▸ CI bundle (--ci)${NC}"
  run_test "--ci creates snapshot-*.tar.gz"            t_ci_creates_artifact_bundle

  echo ""
  echo "${BLUE}▸ Repository hygiene${NC}"
  run_test "legacy --upload accepted as no-op"         t_legacy_upload_flag_accepted_as_noop
  run_test "no live v3/v5 refs in justfile/CI"         t_no_live_v3_v5_refs_in_justfile_or_ci

  echo ""
  echo "${BLUE}━━ Summary ━━${NC}"
  echo "  Total:   $TESTS_RUN"
  echo "  ${GREEN}Passed:${NC}  $TESTS_PASSED"
  echo "  ${RED}Failed:${NC}  $TESTS_FAILED"
  echo ""

  if (( TESTS_FAILED > 0 )); then
    echo "${RED}Failed tests:${NC}"
    for d in "${FAIL_DETAILS[@]}"; do
      printf "  %s\n" "$d"
    done
    exit 1
  fi
}

main "$@"
