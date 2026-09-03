#!/usr/bin/env bash
set -Eeuo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# pack-sources.sh — canonical Prismatic Platform source/context packer (v6)
# ═══════════════════════════════════════════════════════════════════════════════
#
# Single source of truth. Replaces:
#   - scripts/pack-sources-v3.sh (deterministic packer, v4 logic)
#   - scripts/pack-sources-v5.sh (DX/CI snapshot wrapper)
#
# Goals:
#   - Default = "balanced LLM source snapshot" — real code/tests/configs/docs,
#     no _build/deps/node_modules, no minified vendor JS, no generated reports.
#   - Audit-grade JSON manifest: member-type counts, breakdowns, exclusion
#     telemetry (top 50 excluded candidates >64KB with reason categorization),
#     duplicate detection, dirty-tree metadata.
#   - Snapshot mode (--snapshot / --ci) writes INTENT/FOCUS/AI_README/REPORT/
#     UPLOAD_INSTRUCTIONS/summary.json + optional CI artifact bundle.
#   - Deterministic: sorted file list, normalized tar metadata (when GNU tar),
#     stable owners, pinned mtime, COPYFILE_DISABLE=1.
#   - Real archive creation FAILS on dirty tree unless --allow-dirty.
#
# Quick start:
#   ./scripts/pack-sources.sh                    # balanced LLM snapshot
#   ./scripts/pack-sources.sh --profile core     # smallest reviewable
#   ./scripts/pack-sources.sh --dry-run --json   # machine-readable preview
#   ./scripts/pack-sources.sh --snapshot         # snapshot folder
#   ./scripts/pack-sources.sh --ci --since main  # CI artifact bundle
#   ./scripts/pack-sources.sh --verify ARCHIVE   # post-creation audit
#
# ═══════════════════════════════════════════════════════════════════════════════

readonly VERSION="6.0.0"
readonly SCRIPT_NAME="pack-sources"

export COPYFILE_DISABLE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

NPROC=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)
PARALLEL_JOBS=$((NPROC > 8 ? 8 : NPROC))

# ─────────────────────────────────────────────────────────────────────────────
# DEFAULTS — "balanced LLM source snapshot"
# ─────────────────────────────────────────────────────────────────────────────

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
OUTPUT_DIR="."
OUTPUT_DIR_EXPLICIT=false
FORMAT="tar.gz"
COMPRESSION_LEVEL=6
INCLUDE_GIT=false
GIT_DEPTH=100
VERBOSE=false
DRY_RUN=false
PRINT_LIST=false
QUIET=false
LIST_ARCHIVE=false
GENERATE_MANIFEST=true
PROFILE=""
JSON_OUTPUT=false
ESTIMATE_ONLY=false
VERIFY_ARCHIVE=""
DIFF_MANIFEST=""

# Incremental
SINCE_REF=""
CHANGED_MODE=false
RECENT_DAYS=0
TARGET_APP=""

# Content toggles (defaults: balanced LLM snapshot)
INCLUDE_TESTS=true
INCLUDE_DOCS=true
INCLUDE_AIAD=true
INCLUDE_CLAUDE_CONTEXT=true
INCLUDE_SESSION=false
INCLUDE_INFRA=true
# Application source: apps/*/lib/**.{ex,heex,eex,leex}, priv Elixir/EEx
# templates, and app front-end JS/CSS. Profiles whose stated purpose is not
# "source" (infra, promo) switch this off; every other profile keeps it on.
INCLUDE_SOURCE=true

# Low-signal toggles (default OFF — keeps archives lean)
INCLUDE_LOCKFILES=false
INCLUDE_VENDOR=false
INCLUDE_GENERATED=false
INCLUDE_STATIC=false
INCLUDE_LARGE_DATA=false
INCLUDE_REPORTS=false

# Sweep mode: instead of the curated allowlist, take EVERY text file git knows
# about (tracked + untracked-but-not-ignored), then subtract binaries, bulk
# data, submodules and secrets. Used by the llm-max profile.
SWEEP_MODE=false

# Size guards
MAX_FILE_MB=10
MAX_ARCHIVE_MB=512
WARN_LARGE_FILES=1
EXCLUDED_THRESHOLD_BYTES=${EXCLUDED_THRESHOLD_BYTES:-65536}

EXTRA_INCLUDE_PATTERNS=()
EXTRA_EXCLUDE_PATTERNS=()

# Where the archiver's stderr goes. `zip -@` exits 0 on a missing member and
# `gtar -T` exits 2 into a `|| true`, so discarding this stream is how a file
# could fall out of an archive without anybody being told. Pointed at a real
# file by main() and reported afterwards.
ARCHIVER_LOG="/dev/null"

# Snapshot / CI / DX
SNAPSHOT_MODE=false
CI_MODE=false
NAME_TAG=""
INTENT_TEXT=""
FOCUS_LIST=""
PREV_MANIFEST=""
ARTIFACT_BUNDLE=true
KEEP_ROOT_OUTPUTS=false
ALLOW_DIRTY=false
NON_INTERACTIVE=false

# Auto-verification is a GATE, not a hint. verify_archive()'s findings are
# printed in full and a failing verdict aborts the run, deleting the archive and
# its manifest so a CI job cannot upload them. --allow-verify-failure keeps a
# failing artifact and is recorded in the manifest as
# options.allow_verify_failure. Off by default, always.
ALLOW_VERIFY_FAILURE=false

# Track which content toggles were explicitly set (so profile cannot clobber them)
declare -A EXPLICIT_TOGGLES=()

# Captured git state (filled by main()).
GIT_STATUS_PORCELAIN=""
GIT_DIRTY_CHANGED=0
GIT_DIRTY_UNTRACKED=0
GIT_DIRTY=false

# ─────────────────────────────────────────────────────────────────────────────
# COLORS / LOGGING
# ─────────────────────────────────────────────────────────────────────────────

if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]]; then
  C_RED=$'\033[0;31m'
  C_GREEN=$'\033[0;32m'
  C_YELLOW=$'\033[1;33m'
  C_BLUE=$'\033[0;34m'
  C_CYAN=$'\033[0;36m'
  C_MAGENTA=$'\033[0;35m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RESET=$'\033[0m'
else
  C_RED='' C_GREEN='' C_YELLOW='' C_BLUE='' C_CYAN=''
  C_MAGENTA='' C_BOLD='' C_DIM='' C_RESET=''
fi

log()      { $QUIET || printf '%b\n' "${C_CYAN}▸${C_RESET} $1"; }
log_ok()   { $QUIET || printf '%b\n' "${C_GREEN}✓${C_RESET} $1"; }
log_warn() { printf '%b\n' "${C_YELLOW}⚠${C_RESET} $1" >&2; }
log_err()  { printf '%b\n' "${C_RED}✗${C_RESET} $1" >&2; }
log_debug(){ $VERBOSE && printf '%b\n' "${C_DIM}  $1${C_RESET}" || true; }

die() { log_err "$1"; exit "${2:-1}"; }

header() {
  $QUIET && return
  printf '\n%b\n\n' "${C_BOLD}${C_BLUE}═══ $1 ═══${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# UTILITIES
# ─────────────────────────────────────────────────────────────────────────────

human_size() {
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then echo "0B"; return; fi
  if   ((bytes >= 1073741824)); then awk -v b="$bytes" 'BEGIN{printf "%.1fGB", b/1073741824}'
  elif ((bytes >= 1048576));    then awk -v b="$bytes" 'BEGIN{printf "%.1fMB", b/1048576}'
  elif ((bytes >= 1024));       then awk -v b="$bytes" 'BEGIN{printf "%.1fKB", b/1024}'
  else echo "${bytes}B"
  fi
}

file_size() {
  stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0
}

sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | cut -d' ' -f1
  else
    echo "unknown"
  fi
}

detect_compressors() {
  PIGZ_AVAILABLE=false
  PZSTD_AVAILABLE=false
  ZSTD_AVAILABLE=false
  GTAR_AVAILABLE=false
  command -v pigz   >/dev/null 2>&1 && PIGZ_AVAILABLE=true || true
  command -v pzstd  >/dev/null 2>&1 && PZSTD_AVAILABLE=true || true
  command -v zstd   >/dev/null 2>&1 && ZSTD_AVAILABLE=true || true
  command -v gtar   >/dev/null 2>&1 && GTAR_AVAILABLE=true || true
}

tar_cmd() {
  if $GTAR_AVAILABLE; then echo "gtar"; else echo "tar"; fi
}

tar_supports_sort() {
  local tcmd
  tcmd=$(tar_cmd)
  "$tcmd" --sort=name -cf /dev/null --files-from=/dev/null 2>/dev/null
}

mark_explicit() { EXPLICIT_TOGGLES["$1"]=1; }

# ─────────────────────────────────────────────────────────────────────────────
# GIT HELPERS
# ─────────────────────────────────────────────────────────────────────────────

GIT_LS_CACHE=""
ensure_git_cache() {
  if [[ -z "$GIT_LS_CACHE" ]]; then
    GIT_LS_CACHE=$(git -c core.quotePath=false ls-tree -r --name-only HEAD 2>/dev/null || true)
  fi
}

get_tracked_files() {
  local pattern="${1:-}"
  ensure_git_cache
  if [[ -n "$pattern" ]]; then
    echo "$GIT_LS_CACHE" | grep -E "$pattern" || true
  else
    echo "$GIT_LS_CACHE"
  fi
}

get_changed_files() {
  git -c core.quotePath=false diff --name-only "$1" HEAD 2>/dev/null || true
}

get_recent_files() {
  git -c core.quotePath=false log --since="$1 days ago" --name-only --pretty=format: HEAD 2>/dev/null \
    | sort -u | grep -v '^$' || true
}

# ─────────────────────────────────────────────────────────────────────────────
# EXCLUSION CATEGORIES — single source of truth for path → reason mapping.
#
# Categories (in priority order):
#   build       — _build, deps, node_modules, .elixir_ls, .lexical, .pack, cover, .git*
#   binary      — *.beam *.so *.dylib *.o *.a *.plt *.ez *.class *.jar *.exe *.dll *.wasm
#   archive     — *.tar.{gz,zst} *.tgz *.zip *.7z *.dmg *.duckdb *.sqlite *.dump
#   junk        — macOS .DS_Store/._ resource forks, erl_crash.dump, repo-junk patterns
#   secret      — is_secret_path(): .env/*.env/.envrc in any separator style,
#                 key material (.pem/.key/.p12/…), credential-, secret-,
#                 service-account- and tfvars-shaped files, id_rsa & friends,
#                 .netrc/.npmrc/.pgpass/…, matched case-insensitively.
#                 Exception: .env[.<name>].{template,example,sample,dist} SHIP.
#   submodule   — garden/, data/reference/  (managed by /garden-* skills)
#   lockfile    — package-lock, yarn.lock, pnpm-lock, Cargo.lock — gated by --include-lockfiles
#   vendor      — /vendor/, plotly, daisyui — gated by --include-vendor
#   minified    — *.min.js, *.min.css, *.min.map — gated by --include-vendor
#   generated   — /_generated/, /generated/, /rendered/, /dist/, /build/, /out/, /_site/,
#                 graph-store.js, md-store.js, .graph.json — gated by --include-generated
#   static      — /priv/static/(assets|cache|uploads)/, sites/*/static/.../_assets,
#                 sites/*/static/cases/*/(rendered|_assets) — gated by --include-static
#   large-data  — /priv/data/*.{json,csv,sql,xml}, /data/*.{json,csv,sql,xml}
#                 — gated by --include-large-data
#   report      — docs/reports/, /reports/, *_report.json, phase*report*, *report*.{md,csv}
#                 — gated by --include-reports.  Catches sites/promo/scripts/phase1_report.json.
#   size_limit  — file > MAX_FILE_MB
# ─────────────────────────────────────────────────────────────────────────────

awk_categorize_function() {
  cat <<'AWK'
# Path-shape secret test. Deliberately separate from categorize() and evaluated
# independently of its category precedence, so `--include` can consult it
# directly: a key sitting under an earlier category (.zed/deploy.pem is "build"
# to categorize) must still be refused.
#
# The path is lowercased first. macOS filesystems are case-insensitive, so
# ID_RSA and id_rsa name the same file and must classify the same; every rule
# below was case-sensitive before, and `.ENV`, `ID_RSA`, `my.PEM` and
# `serviceAccount.json` (Google's own default filename) all walked through.
function is_secret_path(p,    lp) {
  lp = tolower(p)

  # Deliberate exception, checked before every rule below: environment
  # TEMPLATES are configuration surface, not credentials — excluding them left
  # bundles with zero configuration surface. Anchored on the suffix so a real
  # `.env.production` cannot ride in on the exception. Their CONTENT is still
  # scanned by apply_content_secret_scan.
  if (lp ~ /(^|\/)\.env(\.[^\/]*)?\.(template|example|sample|dist)$/) return 0

  # `.env` in every separator style, and any `*.env`. The old rule required
  # `.env` to be followed by `.` or end-of-string, so `.env-production`,
  # `.env_local`, `local.env`, `prod.env`, `config/production.env` and
  # `secrets.env` were all classified as includable.
  if (lp ~ /(^|\/)\.env([._-][^\/]*)?$/) return 1
  if (lp ~ /(^|\/)[^\/]*\.env$/) return 1
  if (lp ~ /(^|\/)\.envrc([._-][^\/]*)?$/) return 1

  # Credential / secret bundles. The old rule matched only the exact basenames
  # `credentials` and `credentials.json`, so `gcp-credentials.json`,
  # `google_credentials.yaml` and `client_secret_1234.json` shipped. Restricted
  # to data/config extensions so source and prose that merely discuss
  # credentials (credentials_property_test.exs, secrets-policy.md) still ship.
  if (lp ~ /(^|\/)credentials?$/) return 1
  if (lp ~ /(^|\/)[^\/]*credentials?([._-][^\/]*)?\.(json|ya?ml|toml|ini|cfg|conf|env|properties|xml|txt)$/) return 1
  if (lp ~ /(^|\/)[^\/]*secrets?([._-][^\/]*)?\.(json|ya?ml|toml|ini|cfg|conf|env|properties|xml|txt)$/) return 1

  # Key material and cluster/cloud configuration.
  if (lp ~ /\.(pem|key|p12|pfx|jks|keystore|kubeconfig)$/) return 1
  if (lp ~ /(^|\/)kubeconfig$/) return 1
  # `.tfvars` was anchored, so `terraform.tfvars.json` — a format Terraform
  # reads natively — escaped.
  if (lp ~ /\.(tfvars|tfstate)(\.json)?$/) return 1
  if (lp ~ /(^|\/)(id_rsa|id_ed25519|id_ecdsa|id_dsa)([._-][^\/]*)?$/) return 1
  if (lp ~ /(^|\/)(\.netrc|\.npmrc|\.pypirc|\.pgpass|\.git-credentials|\.htpasswd|\.boto|\.s3cfg)$/) return 1
  if (lp ~ /(^|\/)(\.aws|\.ssh|\.gnupg|\.kube)\//) return 1
  if (lp ~ /(^|\/)[^\/]*service[-_]?account[^\/]*\.(json|ya?ml|toml)$/) return 1
  if (lp ~ /(^|\/)[^\/]*(api[-_]?key|apikey|access[-_]?token|auth[-_]?token)[^\/]*\.(json|ya?ml|toml|txt|cfg|ini)$/) return 1

  return 0
}

function categorize(p,    inc_lock, inc_vendor, inc_gen, inc_static, inc_ld, inc_reports) {
  inc_lock    = ENVIRON["INCLUDE_LOCKFILES"]
  inc_vendor  = ENVIRON["INCLUDE_VENDOR"]
  inc_gen     = ENVIRON["INCLUDE_GENERATED"]
  inc_static  = ENVIRON["INCLUDE_STATIC"]
  inc_ld      = ENVIRON["INCLUDE_LARGE_DATA"]
  inc_reports = ENVIRON["INCLUDE_REPORTS"]

  if (p ~ /(^|\/)(_build|deps|node_modules|\.git|\.elixir_ls|\.lexical|\.pack|cover|\.lsp|\.idea|\.vscode|\.fleet|\.zed)\//) return "build"

  if (p ~ /\.(beam|so|dylib|o|a|plt|ez|class|jar|war|pyc|pyo|exe|dll|lib|wasm|pdb)$/) return "binary"
  if (p ~ /\.dSYM(\/|$)/) return "binary"

  if (p ~ /\.(tar|tar\.gz|tar\.zst|tgz|tbz|tbz2|zip|7z|rar|dmg|iso)$/) return "archive"
  if (p ~ /\.(duckdb|sqlite|sqlite3|db|dump|bak|swp)$/) return "archive"
  if (p ~ /(^|\/)erl_crash\.dump$/) return "archive"

  if (p ~ /(^|\/)\.DS_Store$/) return "junk"
  if (p ~ /(^|\/)\._/) return "junk"
  if (p ~ /\.AppleDouble(\/|$)/) return "junk"
  if (p ~ /(^|\/)PHASE_B2_/) return "junk"
  if (p ~ /(^|\/)\.cache_fix\.txt$/) return "junk"
  if (p ~ /(^|\/)\.fail_baseline\.txt$/) return "junk"
  if (p ~ /(^|\/)\.aiad-backup/) return "junk"
  if (p ~ /(^|\/)\.aiad\.backup/) return "junk"
  if (p ~ /(^|\/)cascade_violations\.json$/) return "junk"

  if (is_secret_path(p)) return "secret"

  if (p ~ /(^|\/)garden\//) return "submodule"
  if (p ~ /(^|\/)data\/reference\//) return "submodule"

  if (inc_lock != "true") {
    if (p ~ /(^|\/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|composer\.lock|Gemfile\.lock|poetry\.lock|Cargo\.lock)$/) return "lockfile"
  }

  if (inc_vendor != "true") {
    if (p ~ /\.min\.(js|css|map)$/) return "minified"
    if (p ~ /(^|\/)vendor\//) return "vendor"
    if (p ~ /(^|\/)assets\/vendor\//) return "vendor"
    if (p ~ /(^|\/)(plotly|daisyui|d3|chartjs|jquery|bootstrap)[\/\.]/) return "vendor"
  }

  if (inc_gen != "true") {
    if (p ~ /(^|\/)_generated\//) return "generated"
    if (p ~ /(^|\/)generated\//) return "generated"
    if (p ~ /(^|\/)rendered\//) return "generated"
    if (p ~ /\.generated\.(json|md|html|xml|csv)$/) return "generated"
    if (p ~ /(^|\/)(dist|build|out|_site|public\/build)\//) return "generated"
    if (p ~ /(^|\/)(graph|md|node|network)-store\.(js|json)$/) return "generated"
    if (p ~ /(^|\/)\.graph\.json$/) return "generated"
    if (p ~ /(^|\/)graph-?store\.json$/) return "generated"
  }

  if (inc_reports != "true") {
    # Top-level reports trees only — narrow to `docs/reports/` and a top-level
    # `reports/` directory to avoid false positives like
    # `apps/foo/lib/reports/query.ex` (a legit source module named "reports").
    if (p ~ /(^|\/)docs\/reports\//) return "report"
    if (p ~ /^reports\//) return "report"
    # Any "*report*.{json,md,html,csv,tsv}" basename (catches phase1_report.json etc).
    if (p ~ /(^|\/)phase[0-9]+[_-]?report[^\/]*\.(json|md|html|csv|tsv)$/) return "report"
    if (p ~ /(^|\/)[^\/]*report[^\/]*\.(json|md|html|csv|tsv)$/) return "report"
    if (p ~ /(^|\/)summary[_-]?report\.(json|md|html|csv|tsv)$/) return "report"
  }

  if (inc_static != "true") {
    if (p ~ /(^|\/)priv\/static\/(assets|cache|uploads)\//) return "static"
    if (p ~ /(^|\/)static\/build\//) return "static"
    if (p ~ /(^|\/)sites\/[^\/]+\/static\/[^\/]+\/_assets\//) return "static"
    if (p ~ /(^|\/)sites\/[^\/]+\/static\/cases\/[^\/]+\/(rendered|_assets)\//) return "static"
  }

  if (inc_ld != "true") {
    if (p ~ /(^|\/)priv\/data\/.+\.(json|jsonl|csv|tsv|sql|xml)$/) return "large-data"
    if (p ~ /(^|\/)data\/.+\.(json|jsonl|csv|tsv|sql|xml)$/) return "large-data"
    # GeoIP / MaxMind binary databases — large, opaque, never useful in source pack.
    if (p ~ /\.mmdb$/) return "large-data"
    # Binary test fixtures — large media not part of source review.
    if (p ~ /(^|\/)test\/fixtures\/.+\.(jpg|jpeg|png|gif|mp4|mkv|webm|bin|pdf|zip)$/) return "large-data"
  }

  if (inc_gen != "true") {
    # Benchmark output (HTML/JSON/CSV inside benchmark/results/ trees).
    if (p ~ /(^|\/)benchmark(s)?\/results\/.+\.(html|json|csv|tsv)$/) return "generated"
  }

  return ""
}
AWK
}

apply_default_excludes() {
  local list_file="$1"
  local tmp="${list_file}.f"
  INCLUDE_LOCKFILES="$INCLUDE_LOCKFILES" \
  INCLUDE_VENDOR="$INCLUDE_VENDOR" \
  INCLUDE_GENERATED="$INCLUDE_GENERATED" \
  INCLUDE_STATIC="$INCLUDE_STATIC" \
  INCLUDE_LARGE_DATA="$INCLUDE_LARGE_DATA" \
  INCLUDE_REPORTS="$INCLUDE_REPORTS" \
  awk "$(awk_categorize_function)
{ if (categorize(\$0) == \"\") print \$0 }" "$list_file" > "$tmp" || true
  mv "$tmp" "$list_file"
}

# ─────────────────────────────────────────────────────────────────────────────
# PROFILE SYSTEM
# ─────────────────────────────────────────────────────────────────────────────

apply_profile() {
  local profile="$1"
  case "$profile" in
    core)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_LOCKFILES=false
      INCLUDE_VENDOR=false
      INCLUDE_GENERATED=false
      INCLUDE_STATIC=false
      INCLUDE_LARGE_DATA=false
      INCLUDE_REPORTS=false
      INCLUDE_GIT=false
      ;;
    claude)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      ;;
    chatgpt)
      FORMAT="zip"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_VENDOR=false
      INCLUDE_GENERATED=false
      INCLUDE_STATIC=false
      ;;
    bugfix)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=50
      ;;
    infra)
      # "Scripts, CI, Docker, configs only" — application source is not part of
      # that, so an infra bundle must not carry apps/*/lib.
      INCLUDE_SOURCE=false
      INCLUDE_TESTS=false
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      ;;
    product)
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      ;;
    dd)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=500
      INCLUDE_STATIC=true
      ;;
    promo)
      # "Static-site focus: sites/promo + priv/content + templates" — the
      # umbrella's Elixir source is not part of that either.
      INCLUDE_SOURCE=false
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      ;;
    analyst)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      INCLUDE_GENERATED=true
      INCLUDE_REPORTS=true
      ;;
    full)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      INCLUDE_REPORTS=true
      ;;
    llm-max)
      # Largest possible LLM upload (ChatGPT/Claude projects): every text asset
      # that helps a model reason about the platform, zip, hard-capped at 512MB.
      # Binaries, GeoIP DBs, dictionaries, submodules and secrets stay out.
      FORMAT="zip"
      MAX_ARCHIVE_MB=512
      SWEEP_MODE=true
      LLM_META=true
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_LOCKFILES=true
      INCLUDE_GENERATED=true
      INCLUDE_STATIC=true
      INCLUDE_REPORTS=true
      ;;
    forensic)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=1000
      INCLUDE_LOCKFILES=true
      INCLUDE_VENDOR=true
      INCLUDE_GENERATED=true
      INCLUDE_STATIC=true
      INCLUDE_LARGE_DATA=true
      INCLUDE_REPORTS=true
      ;;
    default|balanced|"")
      :
      ;;
    *)
      die "Unknown profile: $profile. Available: default (alias for balanced), balanced, core, claude, chatgpt, bugfix, infra, product, dd, promo, analyst, full, llm-max, forensic"
      ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# FILE LIST GENERATION
# ─────────────────────────────────────────────────────────────────────────────

generate_file_list() {
  local list_file="$1"

  log "Building file list (git-indexed)..."
  : > "$list_file"

  if [[ -n "$SINCE_REF" ]]; then
    log "Incremental: files changed since ${C_BOLD}$SINCE_REF${C_RESET}"
    get_changed_files "$SINCE_REF" >> "$list_file"
    add_core_files "$list_file"
  elif $CHANGED_MODE; then
    log "Incremental: files changed vs HEAD~1"
    get_changed_files "HEAD~1" >> "$list_file"
    add_core_files "$list_file"
  elif ((RECENT_DAYS > 0)); then
    log "Incremental: files changed in last ${C_BOLD}$RECENT_DAYS${C_RESET} days"
    get_recent_files "$RECENT_DAYS" >> "$list_file"
    add_core_files "$list_file"
  elif [[ -n "$TARGET_APP" ]]; then
    log "Targeted: app ${C_BOLD}$TARGET_APP${C_RESET}"
    {
      echo "CLAUDE.md"
      echo "AGENTS.md"
      echo "README.md"
      echo "mix.exs"
      echo "mix.lock"
      echo "config/config.exs"
      echo "config/dev.exs"
      echo "config/prod.exs"
      echo "config/runtime.exs"
      get_tracked_files "^apps/${TARGET_APP}/"
    } >> "$list_file"
  else
    select_all_relevant_files "$list_file"
  fi

  apply_default_excludes "$list_file"
  apply_size_filter "$list_file"
  $SWEEP_MODE && apply_sweep_size_filter "$list_file"
  apply_custom_filters "$list_file"

  sort -u "$list_file" | grep -v '^$' > "${list_file}.sorted" || true
  mv "${list_file}.sorted" "$list_file"

  drop_unrepresentable_paths "$list_file"
  apply_content_secret_scan "$list_file"

  local count
  count=$(wc -l < "$list_file" | tr -d ' ')
  log_ok "Selected $count files"

  critical_paths_check "$list_file"
  compute_member_breakdown "$list_file"
  compute_excluded_telemetry "$list_file"
  compute_large_duplicates "$list_file"
}

add_core_files() {
  local list_file="$1"
  cat >> "$list_file" << 'EOF'
CLAUDE.md
AGENTS.md
README.md
mix.exs
mix.lock
EOF
}

# Sweep: every text file git knows about (tracked + untracked, honouring
# .gitignore). Binary/media/archive extensions, bulk reference data, GeoIP
# databases and submodule trees are dropped here; secrets and the rest of the
# low-signal categories are dropped later by apply_default_excludes.
SWEEP_BINARY_EXT_RE='\.(png|jpe?g|gif|webp|avif|bmp|ico|icns|tiff?|psd|mmdb|pdf|pptx?|docx?|xlsx?|odt|ods|odp|webm|mp4|mkv|mov|avi|mp3|wav|ogg|flac|gz|tgz|bz2|xz|zst|zip|7z|rar|tar|jar|war|hindex|kz|ovf|vmdk|iso|dmg|ttf|otf|woff2?|eot|dets|sqlite3?|db|so|dylib|dll|exe|beam|wasm|pyc|class|o|a|bin|dat|pickle|pkl|npy|npz|parquet|h5|onnx|pt|safetensors)$'
SWEEP_BULK_DIR_RE='^(data/reference/|data/geonames/|garden/|perimeter_standalone/priv/geoip/)'

append_sweep_files() {
  local list_file="$1"
  local gone="${list_file}.unreadable" missing=0 f
  log "Sweep: all git-known text files (tracked + untracked, .gitignore honoured)"
  : > "$gone"
  # A git-listed path that is not a readable regular file (dangling symlink,
  # vanished between listing and packing) used to be skipped further down with
  # no counter — that is how 876 tracked files went missing from every archive
  # without a word. It is counted HERE, where every path is sweep-listed: the
  # curated selection appended afterwards is a wish list (LICENSE.md,
  # SECURITY.md, ...) whose absent entries are not drops. C-quoted names pass
  # through to drop_unrepresentable_paths, which reports them on its own.
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if [[ -f "$f" || "$f" == \"* ]]; then
      printf '%s\n' "$f" >> "$list_file"
    else
      missing=$((missing + 1))
      printf '%s\n' "$f" >> "$gone"
    fi
  done < <(git -c core.quotePath=false ls-files -co --exclude-standard 2>/dev/null \
    | grep -viE "$SWEEP_BINARY_EXT_RE" \
    | grep -vE "$SWEEP_BULK_DIR_RE" \
    | grep -vE '(^|/)(node_modules|_build|deps|\.elixir_ls|test-results|playwright-report|\.cache)/' \
    || true)
  if ((missing > 0)); then
    log_warn "Sweep dropped $missing path(s) that are not readable regular files (dangling symlink or vanished):"
    head -10 "$gone" | sed 's/^/  - /' >&2
    (( missing > 10 )) && log_warn "  ... and $((missing - 10)) more" || true
  fi
  rm -f "$gone"
}

# Sweep-only size guard: apply_size_filter reads sizes from the git tree, which
# knows nothing about untracked files. Use stat so untracked oversize files
# (scratch JSON dumps, logs) cannot sneak into the archive.
apply_sweep_size_filter() {
  local list_file="$1"
  [[ "$MAX_FILE_MB" -le 0 ]] && return 0
  local max_bytes=$((MAX_FILE_MB * 1024 * 1024))
  local tmp="${list_file}.ss"
  : > "$tmp"
  # Sweep-listed paths were vetted (and any drop reported) by append_sweep_files;
  # what is left to skip here silently is the curated wish list — always-include
  # names such as LICENSE.md or SECURITY.md that this tree simply does not have.
  local f
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    [[ -f "$f" ]] || continue
    if (( $(file_size "$f") <= max_bytes )); then
      printf '%s\n' "$f" >> "$tmp"
    else
      printf '%s %s\n' "$(file_size "$f")" "$f" >> "${list_file}.dropped"
    fi
  done < "$list_file"
  mv "$tmp" "$list_file"
}

# git C-quotes any path it cannot print literally. `core.quotePath=false` — now
# passed on every path-listing read above — removes that for non-ASCII bytes,
# but a name containing a control character, a double quote or a backslash is
# quoted regardless. A quoted path is not a path: `zip -@` would look for a file
# whose name literally starts with `"`, exit 0, and discard the warning;
# `gtar -T` exits 2 into a `|| true`. Drop them here instead, loudly.
drop_unrepresentable_paths() {
  local list_file="$1"
  local quoted="${list_file}.unrepresentable" n
  { grep '^"' "$list_file" || true; } > "$quoted"
  n=$(wc -l < "$quoted" | tr -d ' ')
  if ((n > 0)); then
    log_warn "Dropped $n path(s) git could not represent literally (control character, quote or backslash in the name):"
    head -10 "$quoted" | sed 's/^/  - /' >&2
    { grep -v '^"' "$list_file" || true; } > "${list_file}.rep"
    mv "${list_file}.rep" "$list_file"
  fi
  rm -f "$quoted"
}

# Content-based secondary secret scan (defense-in-depth for sweep mode).
# Filename patterns in categorize() cannot catch a credential inside an
# innocently named file, so the final selection is grepped for high-signal
# secret signatures; matching files are dropped and reported. Patterns are
# deliberately precise (key headers, provider token prefixes) to keep false
# positives near zero — documentation that merely names the pattern styles
# does not match.
SECRET_CONTENT_RE='-----BEGIN( RSA| EC| DSA| OPENSSH| PGP)? PRIVATE KEY-----|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{36}|glpat-[A-Za-z0-9_-]{20}|xox[baprs]-[0-9A-Za-z]{10}[0-9A-Za-z-]*|sk-ant-[A-Za-z0-9_-]{20}|AIza[0-9A-Za-z_-]{35}|eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}'

# Redaction counterpart of SECRET_CONTENT_RE, used only on files the precise
# pattern has already flagged. Detection is precise (fixed token lengths, near
# zero false positives); redaction is greedy (`+` instead of `{n}`) so a token
# longer than the detector's window is removed whole instead of leaving its
# tail in the archive.
SECRET_REDACT_RE='-----BEGIN( RSA| EC| DSA| OPENSSH| PGP)? PRIVATE KEY-----|AKIA[0-9A-Z]+|ghp_[A-Za-z0-9]+|glpat-[A-Za-z0-9_-]+|xox[baprs]-[0-9A-Za-z-]+|sk-ant-[A-Za-z0-9_-]+|AIza[0-9A-Za-z_-]+|eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)?'
META_REDACTION_MARK='[REDACTED-BY-PACK-SOURCES]'
apply_content_secret_scan() {
  local list_file="$1"
  local hits="${list_file}.secret-hits"
  # -I skips binaries. Feed NUL-delimited, existence-checked paths so xargs
  # handles every legal filename (spaces, quotes) and never greps a path that
  # vanished between selection and scan; printf guarantees a terminator after
  # the final entry.
  while IFS= read -r _f; do
    [[ -n "$_f" && -f "$_f" ]] && printf '%s\0' "$_f"
  done < "$list_file" | xargs -0 grep -lIE -e "$SECRET_CONTENT_RE" 2>/dev/null > "$hits" || true
  [[ -s "$hits" ]] || { rm -f "$hits"; return 0; }
  log_warn "Content secret scan dropped $(wc -l < "$hits" | tr -d ' ') file(s):"
  sed 's/^/  - /' "$hits" >&2
  grep -vxFf "$hits" "$list_file" > "${list_file}.clean" || true
  mv "${list_file}.clean" "$list_file"
  rm -f "$hits"
}

# Content secret scan for the GENERATED _meta/ layer.
#
# apply_content_secret_scan only ever sees the repository file list.
# generate_llm_meta runs afterwards and ships verbatim git history —
# recent-patches.diff (full diffs of the last N commits), commits-stat.log
# (every commit body), merge-bodies.txt, worktree-diff.patch — and that tree is
# appended to the archive without passing through any scan. A credential
# committed once, or sitting in an uncommitted edit, reached third parties that
# way; a real bundle was measured shipping four token-shaped strings in
# _meta/git/.
#
# Matches are REDACTED IN PLACE rather than dropped: dropping
# recent-patches.diff over a single match would delete the whole layer. A
# private-key header redacts the remainder of its block, because the body lines
# carry the actual key material and match no token pattern of their own. Any
# file that still matches after rewriting is deleted outright — the scan
# verifies its own work instead of trusting the rewrite.
apply_meta_secret_scan() {
  local meta_root="$1"
  local report="$meta_root/_meta/secret-scan.txt"
  local hits="$meta_root/.secret-hits" body="$meta_root/.secret-body"
  mkdir -p "$meta_root/_meta"
  : > "$body"

  local scanned redacted=0 dropped=0 f n tmp
  scanned=$(find "$meta_root" -type f | wc -l | tr -d ' ')
  find "$meta_root" -type f -print0 2>/dev/null \
    | xargs -0 grep -lIE -e "$SECRET_CONTENT_RE" 2>/dev/null > "$hits" || true

  while IFS= read -r f; do
    [[ -n "$f" && -f "$f" ]] || continue
    tmp="${f}.scan.tmp"
    if awk -v RE="$SECRET_REDACT_RE" -v MARK="$META_REDACTION_MARK" '
      {
        pfx = ""; body = $0
        c = substr(body, 1, 1)
        if (c == "+" || c == "-") { pfx = c; body = substr(body, 2) }
        if (in_pem) {
          if (body ~ /-----END/) in_pem = 0
          print pfx MARK; next
        }
        if (body ~ /-----BEGIN( RSA| EC| DSA| OPENSSH| PGP)? PRIVATE KEY-----/) {
          in_pem = 1; print pfx MARK " private key block"; next
        }
        if (body ~ RE) { gsub(RE, MARK, body); print pfx body; next }
        print $0
      }
    ' "$f" > "$tmp" 2>/dev/null; then
      mv "$tmp" "$f"
    else
      rm -f "$tmp"
    fi
    if grep -qIE -e "$SECRET_CONTENT_RE" "$f" 2>/dev/null; then
      rm -f "$f"
      dropped=$((dropped + 1))
      printf 'DROPPED   %s (still matched after redaction)\n' "${f#"$meta_root"/}" >> "$body"
    else
      n=$(grep -cF "$META_REDACTION_MARK" "$f" 2>/dev/null || true)
      redacted=$((redacted + 1))
      printf 'REDACTED  %s (%s line(s))\n' "${f#"$meta_root"/}" "${n:-0}" >> "$body"
    fi
  done < "$hits"

  {
    echo "# Content secret scan of the generated _meta/ layer (pack-sources v${VERSION})"
    echo "# files scanned : $scanned"
    echo "# files redacted: $redacted"
    echo "# files dropped : $dropped"
    echo "#"
    echo "# Git history shipped here (diffs, commit bodies, the worktree diff) is"
    echo "# scanned for private-key headers and provider token shapes before the layer"
    echo "# is appended to the archive. Redacted spans read: ${META_REDACTION_MARK}"
    echo "# A file that still matched after rewriting was removed entirely."
    cat "$body"
  } > "$report"
  rm -f "$hits" "$body"

  if ((redacted > 0 || dropped > 0)); then
    log_warn "_meta secret scan: redacted $redacted file(s), dropped $dropped (detail in _meta/secret-scan.txt)"
  else
    log_ok "_meta secret scan: clean ($scanned files)"
  fi
}

select_all_relevant_files() {
  local list_file="$1"

  if $SWEEP_MODE; then
    append_sweep_files "$list_file"
  fi

  cat >> "$list_file" << 'EOF'
CLAUDE.md
AGENTS.md
README.md
LICENSE
LICENSE.md
SECURITY.md
CHANGELOG.md
mix.exs
mix.lock
.credo.exs
.formatter.exs
.dialyzer_ignore.exs
.tool-versions
.gitignore
justfile
Justfile
Makefile
fly.toml
Dockerfile
.dockerignore
docker-compose.yml
docker-compose.yaml
EOF

  # Umbrella wiring, per-app context and configuration — "configs" under every
  # profile's stated purpose, including infra.
  {
    get_tracked_files '^apps/[^/]+/mix\.exs$'
    get_tracked_files '^apps/[^/]+/CLAUDE\.md$'
    get_tracked_files '^apps/[^/]+/AGENTS\.md$'
    get_tracked_files '^apps/[^/]+/README\.md$'
    get_tracked_files '^apps/[^/]+/\.formatter\.exs$'
    get_tracked_files '^apps/[^/]+/\.credo\.exs$'
    get_tracked_files '^config/.*\.exs$'
  } >> "$list_file"

  # Application source. This used to be ungated, so --profile infra ("Scripts,
  # CI, Docker, configs only") and --profile promo ("Static-site focus") both
  # shipped the entire codebase — a disclosure risk, not a cosmetic one.
  if $INCLUDE_SOURCE; then
    {
      get_tracked_files '^apps/[^/]+/lib/.*\.ex$'
      get_tracked_files '^apps/[^/]+/lib/.*\.heex$'
      get_tracked_files '^apps/[^/]+/lib/.*\.eex$'
      get_tracked_files '^apps/[^/]+/lib/.*\.leex$'
    } >> "$list_file"
  fi

  if $INCLUDE_TESTS; then
    {
      get_tracked_files '^apps/[^/]+/test/.*\.exs$'
      get_tracked_files '^test/.*\.(ex|exs)$'
      get_tracked_files '^apps/[^/]+/test/.*\.ex$'
    } >> "$list_file"
  fi

  # Migrations and priv data/config always; the Elixir/EEx material under priv
  # is source and follows INCLUDE_SOURCE.
  {
    get_tracked_files '^apps/[^/]+/priv/repo/migrations/.*\.exs$'
    if $INCLUDE_SOURCE; then
      get_tracked_files '^apps/[^/]+/priv/.*\.(exs|ex|eex|heex|sql|toml)$'
    else
      get_tracked_files '^apps/[^/]+/priv/.*\.(sql|toml)$'
    fi
  } >> "$list_file"

  # Front-end: hand-written JS/CSS is source; the build config next to it is
  # configuration and stays in even for the source-free profiles.
  {
    if $INCLUDE_SOURCE; then
      get_tracked_files '^apps/[^/]+/assets/js/.*\.(js|ts|tsx|jsx)$'
      get_tracked_files '^apps/[^/]+/assets/css/.*\.(css|scss)$'
    fi
    get_tracked_files '^apps/[^/]+/assets/.*\.config\.(js|ts|cjs|mjs)$'
    get_tracked_files '^apps/[^/]+/assets/package\.json$'
    get_tracked_files '^apps/[^/]+/assets/tailwind\.config\.(js|cjs|mjs)$'
  } >> "$list_file"

  {
    get_tracked_files '^sites/[^/]+/templates/.*\.(html|xml)$'
    get_tracked_files '^sites/[^/]+/.*\.(toml|json|yml|yaml)$'
    get_tracked_files '^sites/[^/]+/scripts/.*\.(sh|py|js)$'
    get_tracked_files '^sites/[^/]+/(Dockerfile|justfile|Makefile|README\.md|CLAUDE\.md|AGENTS\.md)$'
    if $INCLUDE_STATIC; then
      get_tracked_files '^sites/[^/]+/content/.*\.(md|html|toml)$'
      get_tracked_files '^sites/[^/]+/static/.*\.(js|css|json|txt|xml|svg|html)$'
    fi
    if $INCLUDE_GENERATED; then
      get_tracked_files '^sites/[^/]+/static/'
    fi
  } >> "$list_file"

  if $INCLUDE_STATIC; then
    {
      get_tracked_files '^apps/[^/]+/priv/content/.*\.md$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.toml$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.html$'
      get_tracked_files '^apps/[^/]+/priv/templates/.*\.(html|heex|eex)$'
    } >> "$list_file"
  fi

  if $INCLUDE_AIAD; then
    {
      get_tracked_files '^\.aiad/(README|SPEC|STRUCTURE|QUICKSTART|GITLAB_INTEGRATION|AI-TOOLING-INDEX)\.md$'
      get_tracked_files '^\.aiad/manifest\.toml$'
      get_tracked_files '^\.aiad/aiad_(llm_backends|runtime_policy)\.json$'
      get_tracked_files '^\.aiad/policies/.*\.md$'
      get_tracked_files '^\.aiad/commands/.*\.md$'
      get_tracked_files '^\.aiad/pipelines/.*\.md$'
    } >> "$list_file"
    case "$PROFILE" in
      analyst|full|llm-max|forensic|claude)
        {
          get_tracked_files '^\.aiad/agents/.*\.(md|yaml|json)$'
          get_tracked_files '^\.aiad/providers/.*\.(md|yaml|json)$'
        } >> "$list_file"
        ;;
    esac
  fi

  if $INCLUDE_CLAUDE_CONTEXT; then
    {
      get_tracked_files '^\.claude/CLAUDE\.md$'
      get_tracked_files '^\.claude/AGENT_REGISTRY\.md$'
      get_tracked_files '^\.claude/COMMAND_REGISTRY\.md$'
      get_tracked_files '^\.claude/KNOWLEDGE_INDEX\.md$'
      get_tracked_files '^\.claude/commands/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/workflows/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/protocols/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/modules/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/skills/.*\.(md|yaml|json)$'
      $INCLUDE_SESSION && get_tracked_files '^\.claude/session-context/'
    } >> "$list_file"
    case "$PROFILE" in
      analyst|full|llm-max|forensic|claude)
        get_tracked_files '^\.claude/agents/.*\.(md|yaml|json)$' >> "$list_file"
        ;;
    esac
  fi

  if $INCLUDE_DOCS; then
    {
      get_tracked_files '^docs/.*\.md$'
      get_tracked_files '^docs/.*\.(yml|yaml|json|toml)$'
      $INCLUDE_CLAUDE_CONTEXT && get_tracked_files '^\.claude/documentation/'
    } >> "$list_file"
  fi

  if $INCLUDE_INFRA; then
    {
      get_tracked_files '^\.github/'
      get_tracked_files '^\.gitlab-ci'
      get_tracked_files '^scripts/.*\.(sh|exs|py)$'
      get_tracked_files '^\.githooks/'
    } >> "$list_file"
  fi

  if $INCLUDE_STATIC; then
    {
      get_tracked_files '^apps/[^/]+/priv/static/.*\.(html|json|svg|xml|txt|css|js)$'
      get_tracked_files '^sites/[^/]+/static/'
    } >> "$list_file"
  fi

  if $INCLUDE_GENERATED || $INCLUDE_REPORTS; then
    {
      get_tracked_files '^docs/reports/'
      get_tracked_files '^reports/'
    } >> "$list_file"
  fi

  if $INCLUDE_LARGE_DATA; then
    {
      get_tracked_files '^apps/[^/]+/priv/.*\.(json|jsonl|csv|tsv|sql|xml)$'
      get_tracked_files '^data/.*\.(json|jsonl|csv|tsv|sql|xml)$'
    } >> "$list_file"
  fi
}

apply_size_filter() {
  local list_file="$1"
  [[ "$MAX_FILE_MB" -le 0 ]] && return 0

  local size_cache="${list_file}.sizes"
  git -c core.quotePath=false ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true

  local max_bytes=$((MAX_FILE_MB * 1024 * 1024))
  local tmp="${list_file}.s"

  awk -v max="$max_bytes" '
    NR==FNR { sizes[$2]=$1; next }
    { s = (($0 in sizes) ? sizes[$0] : 0); if (s <= max) print $0 }
  ' "$size_cache" "$list_file" > "$tmp" || true

  awk -v max="$max_bytes" '
    NR==FNR { sizes[$2]=$1; next }
    { s = (($0 in sizes) ? sizes[$0] : 0); if (s > max) print s, $0 }
  ' "$size_cache" "$list_file" | sort -rn > "${list_file}.dropped" || true

  mv "$tmp" "$list_file"
  rm -f "$size_cache"
}

apply_custom_filters() {
  local list_file="$1"
  local pattern tmp

  for pattern in "${EXTRA_EXCLUDE_PATTERNS[@]}"; do
    [[ -z "$pattern" ]] && continue
    tmp="${list_file}.x"
    grep -vE "$pattern" "$list_file" > "$tmp" 2>/dev/null || true
    mv "$tmp" "$list_file"
  done

  if ((${#EXTRA_INCLUDE_PATTERNS[@]} > 0)); then
    ensure_git_cache
    local add="${list_file}.add"
    : > "$add"
    for pattern in "${EXTRA_INCLUDE_PATTERNS[@]}"; do
      [[ -z "$pattern" ]] && continue
      { printf '%s\n' "$GIT_LS_CACHE" | grep -E "$pattern" || true; } >> "$add"
    done

    # --include re-reads the git cache after every exclusion has run, so it used
    # to override the secret categorizer as well. It stays an escape hatch for
    # binaries, bulk data and generated files; it is NOT a way to put a
    # credential in a shareable archive. Refusals are counted and named.
    local kept="${list_file}.add-kept" refused="${list_file}.add-refused"
    : > "$kept"; : > "$refused"
    awk -v kept="$kept" -v refused="$refused" "$(awk_categorize_function)"'
      { if (is_secret_path($0)) print > refused; else print > kept }
    ' "$add" || true

    if [[ -s "$refused" ]]; then
      local n_refused
      n_refused=$(sort -u "$refused" | wc -l | tr -d ' ')
      log_warn "--include refused $n_refused secret-classified path(s); they stay excluded:"
      sort -u "$refused" | head -20 | sed 's/^/  - /' >&2
      (( n_refused > 20 )) && log_warn "  ... and $((n_refused - 20)) more" || true
    fi

    tmp="${list_file}.i"
    cat "$list_file" "$kept" | sort -u > "$tmp"
    mv "$tmp" "$list_file"
    rm -f "$add" "$kept" "$refused"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# LLM META LAYER (llm-max / --llm-meta)
# Derived, text-only context an external model cannot reconstruct from the
# file tree alone: git history & churn, authorship, tags/branches, recent
# patches, repo statistics, inventories, plus a root AI_README.md that
# explains how to navigate the archive. Everything is plain text, size-capped.
# ─────────────────────────────────────────────────────────────────────────────

LLM_META=false
LLM_META_LOG_COMMITS=${LLM_META_LOG_COMMITS:-0}          # 0 = full history
LLM_META_PATCH_COMMITS=${LLM_META_PATCH_COMMITS:-400}    # recent non-merge commits with full diff
LLM_META_PATCH_CAP_MB=${LLM_META_PATCH_CAP_MB:-96}       # hard cap for recent-patches.diff
LLM_META_LOG_CAP_MB=${LLM_META_LOG_CAP_MB:-96}           # hard cap for commits-stat.log
LLM_META_PATCH_PER_COMMIT_MB=${LLM_META_PATCH_PER_COMMIT_MB:-2}  # skip single commits larger than this

_meta_cap() { head -c "$(( $1 * 1024 * 1024 ))"; }

generate_llm_meta() {
  local meta_root="$1" file_list="$2"
  local m="$meta_root/_meta"
  mkdir -p "$m/git" "$m/repo"
  log "Generating LLM meta layer (git history, stats, inventories)..."

  local head_sha branch
  head_sha=$(git rev-parse HEAD 2>/dev/null || echo unknown)
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)

  # ── git/ ────────────────────────────────────────────────────────────────
  {
    echo "commit:  $head_sha"
    echo "branch:  $branch"
    echo "date:    $(git log -1 --format=%cI 2>/dev/null)"
    echo "commits: $(git rev-list --count HEAD 2>/dev/null)"
    echo "tags:    $(git tag | wc -l | tr -d ' ')"
    echo "remotes:"; git remote -v 2>/dev/null | sed 's/^/  /'
    echo "dirty:   $GIT_DIRTY (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED)"
    echo; echo "## git status --porcelain"; printf '%s\n' "$GIT_STATUS_PORCELAIN"
    echo; echo "## submodules"; git submodule status 2>/dev/null
  } > "$m/git/HEAD.txt"

  local n_arg=()
  ((LLM_META_LOG_COMMITS > 0)) && n_arg=(-n "$LLM_META_LOG_COMMITS")
  git -c diff.renameLimit=0 log "${n_arg[@]}" --date=iso-strict --stat=120 \
      --format='commit %H%nauthor %an <%ae>%ndate   %ad%nparents %P%nrefs   %D%n%n%w(0,4,4)%B' \
      2>/dev/null | _meta_cap "$LLM_META_LOG_CAP_MB" > "$m/git/commits-stat.log" || true
  git log "${n_arg[@]}" --date=short --format='%h %ad %an %s' 2>/dev/null > "$m/git/commits-oneline.txt" || true
  git log "${n_arg[@]}" --merges --date=short --format='%h %ad %an %s' 2>/dev/null > "$m/git/merges-oneline.txt" || true
  git shortlog -sne HEAD 2>/dev/null > "$m/git/authors.txt" || true
  git for-each-ref --sort=-creatordate \
      --format='%(refname:short)%09%(creatordate:short)%09%(objectname:short)%09%(subject)' refs/tags \
      2>/dev/null > "$m/git/tags.tsv" || true
  git for-each-ref --sort=-committerdate \
      --format='%(refname:short)%09%(committerdate:short)%09%(objectname:short)%09%(subject)' \
      refs/heads refs/remotes 2>/dev/null > "$m/git/branches.tsv" || true

  # churn: how often each file / directory changed across history
  git -c core.quotePath=false log --name-only --format= 2>/dev/null | grep -v '^$' | sort | uniq -c | sort -rn \
    | awk '{printf "%s\t%s\n", $1, $2}' | head -2000 > "$m/git/churn-files.tsv" || true
  awk -F'\t' '{n=split($2,a,"/"); d=(n>=3)? a[1]"/"a[2]"/"a[3] : (n==2? a[1]"/"a[2] : a[1]); c[d]+=$1} END{for(k in c) printf "%d\t%s\n", c[k], k}' \
    "$m/git/churn-files.tsv" | sort -rn | head -400 > "$m/git/churn-dirs.tsv" || true
  git log --date=format:%Y-%m --format=%ad 2>/dev/null | sort | uniq -c \
    | awk '{printf "%s\t%s\n", $2, $1}' > "$m/git/activity-by-month.tsv" || true
  git log --date=format:%Y-%m --format='%ad%x09%an' 2>/dev/null | sort | uniq -c \
    | awk -F'\t' '{split($1,a," "); printf "%s\t%s\t%s\n", a[2], $2, a[1]}' > "$m/git/activity-by-month-author.tsv" || true

  # recent patches: full diffs of the last N non-merge commits, text-only paths.
  # Per-commit budget so one bulk-generation commit cannot eat the whole cap;
  # skipped commits are listed in recent-patches.skipped.tsv with their size.
  local patch_out="$m/git/recent-patches.diff" patch_skip="$m/git/recent-patches.skipped.tsv"
  local patch_budget=$((LLM_META_PATCH_CAP_MB * 1024 * 1024))
  local per_commit=$((LLM_META_PATCH_PER_COMMIT_MB * 1024 * 1024))
  local patch_tmp="$m/git/.patch.tmp" psize=0 sha
  : > "$patch_out"; printf 'sha\tbytes\treason\tsubject\n' > "$patch_skip"
  # Secret-shaped paths are excluded here too: git history can re-surface
  # blobs that were later removed/gitignored, and these diffs ship in the
  # shareable archive (mirrors the categorize() secret patterns).
  local secret_excludes=(':(exclude).env*' ':(exclude)*/.env*' ':(exclude)*.pem' ':(exclude)*.key'
    ':(exclude)*.p12' ':(exclude)*.pfx' ':(exclude)*.jks' ':(exclude)*.keystore'
    ':(exclude)*.kubeconfig' ':(exclude)*.tfvars' ':(exclude)*.tfstate'
    ':(exclude)*credentials*' ':(exclude)*id_rsa*' ':(exclude)*id_ed25519*' ':(exclude)*id_ecdsa*'
    ':(exclude)*.netrc' ':(exclude)*.npmrc' ':(exclude)*.pypirc' ':(exclude)*.pgpass'
    ':(exclude)*.htpasswd' ':(exclude)*service?account*' ':(exclude)*secrets.*')
  local patch_excludes=(':(exclude)*.jsonl' ':(exclude)*.json' ':(exclude)*.lock' ':(exclude)*.svg'
    ':(exclude)*.png' ':(exclude)*.jpg' ':(exclude)*.pdf' ':(exclude)*.mmdb' ':(exclude)data/'
    ':(exclude)garden/' ':(exclude)*.min.js' ':(exclude)*.min.css' ':(exclude)obsidian/'
    "${secret_excludes[@]}")
  while IFS= read -r sha; do
    [[ -z "$sha" ]] && continue
    git -c diff.renameLimit=0 show --date=iso-strict \
        --format='commit %H%nauthor %an%ndate   %ad%n%n    %s%n' "$sha" -- . "${patch_excludes[@]}" \
        > "$patch_tmp" 2>/dev/null || { : > "$patch_tmp"; }
    psize=$(file_size "$patch_tmp")
    if (( psize > per_commit )); then
      printf '%s\t%d\t%s\t%s\n' "${sha:0:12}" "$psize" "over-per-commit-cap" "$(git log -1 --format=%s "$sha")" >> "$patch_skip"
      continue
    fi
    if (( psize > patch_budget )); then
      printf '%s\t%d\t%s\t%s\n' "${sha:0:12}" "$psize" "total-cap-reached" "$(git log -1 --format=%s "$sha")" >> "$patch_skip"
      break
    fi
    cat "$patch_tmp" >> "$patch_out"; patch_budget=$((patch_budget - psize))
  done < <(git rev-list --no-merges -n "$LLM_META_PATCH_COMMITS" HEAD 2>/dev/null)
  rm -f "$patch_tmp"
  # uncommitted work, so the model sees exactly what differs from HEAD
  git diff HEAD --stat=120 2>/dev/null > "$m/git/worktree-diff.stat" || true
  git diff HEAD -- . ':(exclude)*.jsonl' ':(exclude)*.json' "${secret_excludes[@]}" 2>/dev/null | _meta_cap 8 > "$m/git/worktree-diff.patch" || true

  # full merge-commit bodies — MR/PR descriptions are the narrative of the project
  git log --merges --date=iso-strict --format='commit %H%ndate   %ad%nauthor %an%n%n%w(0,4,4)%B%n────' \
      2>/dev/null | _meta_cap 8 > "$m/git/merge-bodies.txt" || true

  # per-file last-touched: one history walk, first occurrence per path wins (newest first)
  git -c core.quotePath=false log --name-only --date=short --format='@%h %ad %s' 2>/dev/null \
    | awk '/^@/ {sha=$1; sub(/^@/,"",sha); date=$2; $1=""; $2=""; sub(/^  /,""); subj=$0; next}
           NF {if (!($0 in seen)) {seen[$0]=1; printf "%s\t%s\t%s\t%s\n", $0, date, sha, subj}}' \
    | sort > "$m/git/file-last-touched.tsv" || true


  # ── code structure (single grep passes over included source) ────────────
  local src_list="$m/repo/.src-list"
  grep -E '\.(ex|exs)$' "$file_list" | while IFS= read -r f; do [[ -f "$f" ]] && printf '%s\0' "$f"; done > "$src_list" || true
  # module → file map
  xargs -0 grep -H -m1 -E '^ *defmodule +[A-Z][A-Za-z0-9_.]*' < "$src_list" 2>/dev/null \
    | sed -E 's/^([^:]+): *defmodule +([A-Za-z0-9_.]+).*/\2\t\1/' | sort > "$m/repo/modules.tsv" || true
  # behaviours / OTP / LiveView surface
  xargs -0 grep -H -E '^ *use +(GenServer|Supervisor|Agent|Task|Phoenix\.LiveView|Phoenix\.LiveComponent|Phoenix\.Channel|GenStage|Broadway|Oban\.Worker)\b|^ *@behaviour +[A-Z]' < "$src_list" 2>/dev/null \
    | sed -E 's/^([^:]+): *(use +|@behaviour +)/\1\t/' | sort -u > "$m/repo/behaviours.tsv" || true
  # Phoenix routes: verb, path, plug from router files
  grep -E '(^|/)router\.ex$' "$file_list" | while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    grep -nE '^ *(get|post|put|patch|delete|live|forward|resources) +"' "$f" 2>/dev/null \
      | sed -E "s|^([0-9]+): *([a-z]+) +\"([^\"]+)\",? *(.*)|$f\t\1\t\2\t\3\t\4|"
  done > "$m/repo/routes.tsv" || true
  # umbrella-internal dependency edges (app → in_umbrella dep)
  for d in apps/*/; do
    local a=${d%/}; a=${a#apps/}
    [[ -f "$d/mix.exs" ]] || continue
    grep -oE '\{:[a-z_0-9]+, *in_umbrella: *true' "$d/mix.exs" 2>/dev/null \
      | sed -E "s/\{:([a-z_0-9]+).*/$a\t\1/"
  done | sort > "$m/repo/umbrella-dep-graph.tsv" || true
  # TODO/FIXME/HACK inventory
  xargs -0 grep -Hn -E '#\s*(TODO|FIXME|HACK|XXX)\b' < "$src_list" 2>/dev/null \
    | head -4000 | sed -E 's/^([^:]+):([0-9]+):\s*/\1\t\2\t/' > "$m/repo/todo-inventory.tsv" || true
  rm -f "$src_list"

  # ── repo/ ───────────────────────────────────────────────────────────────
  cp "$file_list" "$m/repo/archive-file-list.txt"
  awk '{n=split($0,a,"/"); d=(n>=2)? a[1]"/"a[2] : a[1]; c[d]++} END{for(k in c) printf "%d\t%s\n", c[k], k}' \
    "$file_list" | sort -rn > "$m/repo/files-by-dir.tsv"
  # LOC by extension and by app — one wc pass over all included regular files.
  local loc_raw="$m/repo/.loc-raw.tsv"
  grep -v '^$' "$file_list" | while IFS= read -r f; do [[ -f "$f" && ! -L "$f" ]] && printf '%s\0' "$f"; done \
    | xargs -0 wc -l 2>/dev/null | awk '$2 != "total" {printf "%s\t%s\n", $1, $2}' > "$loc_raw" || true
  awk -F'\t' '{ext=$2; sub(/.*\//,"",ext); if(ext ~ /\./){sub(/.*\./,"",ext)} else {ext="(none)"}; f[ext]++; l[ext]+=$1}
    END{for(k in f) printf "%s\t%d\t%d\n", k, f[k], l[k]}' "$loc_raw" \
    | sort -t$'\t' -k3,3nr > "$m/repo/loc-by-extension.tsv" || true
  awk -F'\t' '$2 ~ /^apps\// {split($2,a,"/"); f[a[2]]++; l[a[2]]+=$1}
    END{for(k in f) printf "%s\t%d\t%d\n", k, f[k], l[k]}' "$loc_raw" \
    | sort -t$'\t' -k3,3nr > "$m/repo/loc-by-app.tsv" || true
  rm -f "$loc_raw"

  # umbrella apps inventory: name, version, description from mix.exs, README first heading
  {
    printf 'app\tversion\tdescription\treadme_title\n'
    for d in apps/*/; do
      local a=${d%/}; a=${a#apps/}
      [[ -f "$d/mix.exs" ]] || continue
      local v desc rt
      v=$(grep -m1 -oE 'version: *"[^"]+"' "$d/mix.exs" | cut -d'"' -f2 || true)
      desc=$(grep -m1 -oE 'description: *"[^"]+"' "$d/mix.exs" | cut -d'"' -f2 || true)
      rt=$(grep -m1 '^# ' "$d/README.md" 2>/dev/null | sed 's/^# //' || true)
      printf '%s\t%s\t%s\t%s\n' "$a" "$v" "$desc" "$rt"
    done
  } > "$m/repo/apps.tsv"
  # dependency lockfile → name/version table
  if [[ -f mix.lock ]]; then
    grep -oE '^ *"[a-z_0-9]+": \{:(hex|git), [^,]+, "[^"]+"' mix.lock \
      | sed -E 's/^ *"([a-z_0-9]+)": \{:(hex|git), [^,]+, "([^"]+)".*/\1\t\2\t\3/' \
      | sort > "$m/repo/deps.tsv" || true
  fi
  # entry points: mix tasks, just recipes, routers, supervisors, migrations
  grep -E '(^|/)lib/mix/tasks/.*\.ex$' "$file_list" > "$m/repo/mix-tasks.txt" || true
  command -v just >/dev/null 2>&1 && just --list --unsorted 2>/dev/null > "$m/repo/just-recipes.txt" || true
  grep -E '(^|/)router\.ex$' "$file_list" > "$m/repo/routers.txt" || true
  grep -E '(^|/)application\.ex$' "$file_list" > "$m/repo/otp-applications.txt" || true
  grep -E '(^|/)priv/repo/migrations/' "$file_list" > "$m/repo/migrations.txt" || true
  grep -E '^\.claude/agents/.*\.md$' "$file_list" > "$m/repo/claude-agents.txt" || true
  grep -E '^\.claude/skills/[^/]+/SKILL\.md$' "$file_list" > "$m/repo/claude-skills.txt" || true
  grep -E '^\.aiad/commands/.*\.md$' "$file_list" > "$m/repo/aiad-commands.txt" || true
  grep -E '^docs/adrs/.*\.md$' "$file_list" > "$m/repo/adrs.txt" || true
  grep -E '(^|/)(README|CLAUDE|AGENTS)\.md$' "$file_list" > "$m/repo/readmes.txt" || true
  grep -E '\.(exs)$' "$file_list" | grep -E '(^|/)test/' | wc -l | tr -d ' ' > "$m/repo/test-file-count.txt" || true

  # ── AI_README.md (archive root) ─────────────────────────────────────────
  local n_files n_apps n_agents n_skills n_commits
  n_files=$(wc -l < "$file_list" | tr -d ' ')
  n_apps=$(($(wc -l < "$m/repo/apps.tsv" | tr -d ' ') - 1))
  n_agents=$(wc -l < "$m/repo/claude-agents.txt" 2>/dev/null | tr -d ' ' || echo 0)
  n_skills=$(wc -l < "$m/repo/claude-skills.txt" 2>/dev/null | tr -d ' ' || echo 0)
  n_commits=$(git rev-list --count HEAD 2>/dev/null || echo '?')
  cat > "$meta_root/AI_README.md" <<EOF
# Prismatic Platform — LLM analysis bundle

Generated $(date -u +%Y-%m-%dT%H:%M:%SZ) by \`scripts/pack-sources.sh --profile ${PROFILE:-llm-max}\`
from branch \`$branch\` @ \`${head_sha:0:12}\` ($n_commits commits, dirty=$GIT_DIRTY).

## What this archive is
A text-only snapshot of the whole repository — $n_files files — for analysis by an external
model. Build artifacts, dependencies, binaries, media, GeoIP databases, bulk dictionaries,
submodules and secrets are excluded. Nothing here is executable state; it is source + docs +
tooling + derived metadata.

## Read in this order
1. \`CLAUDE.md\`, \`AGENTS.md\`, \`README.md\` — platform navigation, doctrine, agent ecosystem.
2. \`_meta/git/HEAD.txt\` then \`_meta/git/commits-oneline.txt\` — where the tree is and how it got there.
3. \`_meta/repo/apps.tsv\` — the $n_apps umbrella apps, one line each; \`_meta/repo/loc-by-app.tsv\` for weight.
4. \`docs/\` (ADRs in \`docs/adrs/\`, doctrine in \`.aiad/policies/\`), then \`apps/<app>/README.md\`.
5. \`.claude/session-context/\` — dated operational history (newest first by filename).

## \`_meta/\` — derived context you cannot get from the file tree
| Path | Content |
|------|---------|
| \`git/HEAD.txt\` | commit, branch, remotes, dirty state, submodules |
| \`git/commits-stat.log\` | full commit history with per-file stats (capped ${LLM_META_LOG_CAP_MB} MB) |
| \`git/commits-oneline.txt\`, \`git/merges-oneline.txt\` | one line per commit / per merge |
| \`git/recent-patches.diff\` | full diffs of the last ${LLM_META_PATCH_COMMITS} non-merge commits (text paths only, capped ${LLM_META_PATCH_CAP_MB} MB) |
| \`git/worktree-diff.{stat,patch}\` | uncommitted changes vs HEAD at pack time |
| \`git/authors.txt\` | contributors by commit count |
| \`git/tags.tsv\`, \`git/branches.tsv\` | refs with dates and subjects, newest first |
| \`git/churn-files.tsv\`, \`git/churn-dirs.tsv\` | most frequently changed files / directories (hot spots) |
| \`git/activity-by-month*.tsv\` | commit cadence over time, overall and per author |
| \`git/merge-bodies.txt\` | full merge-commit messages — MR/PR descriptions, the project narrative |
| \`git/file-last-touched.tsv\` | path → last commit date, sha, subject (staleness map) |
| \`secret-scan.txt\` | what the content secret scan redacted or removed from this layer |
| \`repo/archive-file-list.txt\` | every path in this archive |
| \`repo/files-by-dir.tsv\`, \`repo/loc-by-extension.tsv\`, \`repo/loc-by-app.tsv\` | size/shape statistics |
| \`repo/apps.tsv\` | umbrella apps: version, description, README title |
| \`repo/deps.tsv\` | locked Hex/git dependencies with versions |
| \`repo/mix-tasks.txt\`, \`repo/just-recipes.txt\` | automation entry points |
| \`repo/routers.txt\`, \`repo/otp-applications.txt\`, \`repo/migrations.txt\` | Phoenix routers, OTP apps, DB migrations |
| \`repo/modules.tsv\` | Elixir module → defining file |
| \`repo/behaviours.tsv\` | GenServer/Supervisor/LiveView/Broadway/Oban usage + @behaviour per file |
| \`repo/routes.tsv\` | Phoenix routes: file, line, verb, path, plug |
| \`repo/umbrella-dep-graph.tsv\` | umbrella app → in_umbrella dependency edges |
| \`repo/todo-inventory.tsv\` | TODO/FIXME/HACK markers with file:line |
| \`repo/claude-agents.txt\` ($n_agents), \`repo/claude-skills.txt\` ($n_skills), \`repo/aiad-commands.txt\`, \`repo/adrs.txt\`, \`repo/readmes.txt\` | inventories |

## Conventions worth knowing before reading code
- Elixir umbrella: \`apps/<app>/lib\` is source, \`apps/<app>/test\` tests, \`config/\` is shared config.
- Doctrine "pillars" (ZERO, SEAL, NMND, …) are described in \`CLAUDE.md\` and enforced by
  \`.githooks/pre-commit.d/\` + \`mix check.doctrines\`; policies live in \`.aiad/policies/\`.
- \`.claude/session-context/YYYY-MM-DD-*.md\` are session logs; treat claims there as
  historical, not necessarily current — cross-check against \`_meta/git\`.
- Czech proper nouns (IČO, ARES, ISIR, Sbírka listin) are registry names, not untranslated text.

## Not included (by design)
\`_build/ deps/ node_modules/ tmp/ .git/\`, images/fonts/PDF/office/video, \`*.mmdb\`, \`*.beam\`,
\`data/reference/ data/geonames/ garden/\`, real \`.env*\` files, keys,
credential/token file shapes (netrc/npmrc/pgpass/git-credentials/tfvars/service-account/
api-key/…), files > ${MAX_FILE_MB} MB.

Environment TEMPLATES are the deliberate exception and DO ship:
\`.env[.<name>].{template,example,sample,dist}\` — without them the bundle has no
configuration surface at all.

Secret exclusion runs in two layers. Filenames are matched case-insensitively against the
shapes above. Contents are then scanned for private-key headers and provider token shapes:
a matching repository file is dropped from the selection, and a match inside this generated
\`_meta/\` layer is redacted in place, with every redaction listed in
\`_meta/secret-scan.txt\`. Neither layer can see a credential that is neither
conventionally named nor conventionally shaped.
Rebuild: \`just pack-llm-max\` (add \`--allow-dirty\` for WIP).
EOF
  log_ok "LLM meta layer written: $(find "$m" -type f | wc -l | tr -d ' ') files + AI_README.md"
}

# ─────────────────────────────────────────────────────────────────────────────
# CRITICAL-PATH ASSERTION
# ─────────────────────────────────────────────────────────────────────────────

critical_paths_check() {
  local list_file="$1"
  if [[ -n "$SINCE_REF" ]] || $CHANGED_MODE || ((RECENT_DAYS > 0)) || [[ -n "$TARGET_APP" ]]; then
    return 0
  fi

  # The HEEx probe only makes sense when source is in scope; with --no-source
  # (--profile infra / promo) its absence is the intent, not a gap.
  local probes=()
  if $INCLUDE_SOURCE; then
    probes+=(
      "^apps/[^/]+/lib/.*\.heex$|apps/prismatic_web/lib|Phoenix HEEx templates"
    )
  fi
  if $INCLUDE_INFRA; then
    probes+=(
      "^\.github/workflows/|.github/workflows|GitHub Actions workflows"
      "^scripts/.*\.sh$|scripts|Shell scripts"
    )
  fi
  if $INCLUDE_STATIC; then
    probes+=(
      "^sites/promo/content/|sites/promo/content|Zola promo content"
      "^apps/prismatic_web/priv/content/|apps/prismatic_web/priv/content|Promo markdown content"
    )
  fi

  # Every probe can be toggled off, and bash 3.2 treats "${empty[@]}" as an
  # unbound variable under `set -u` — bail out before the loop instead.
  ((${#probes[@]} > 0)) || return 0

  local missing=0 first=true
  for probe in "${probes[@]}"; do
    local pattern="${probe%%|*}" rest="${probe#*|}"
    local dir="${rest%%|*}" label="${rest#*|}"
    [[ -d "$dir" ]] || continue
    # A symlinked probe dir (e.g. sites/promo/content -> apps/prismatic_web/
    # priv/content) has its members listed under the *target* path, so probe
    # the resolved location too instead of reporting a false gap.
    if [[ -L "$dir" ]]; then
      local resolved
      resolved=$(cd "$dir" 2>/dev/null && pwd -P) || resolved=""
      resolved="${resolved#"$(pwd -P)"/}"
      if [[ -n "$resolved" ]] && grep -qE "^${resolved}/" "$list_file" 2>/dev/null; then
        continue
      fi
    fi
    if ! grep -qE "$pattern" "$list_file" 2>/dev/null; then
      if $first; then log_warn "Critical path probe found gaps:"; first=false; fi
      log_warn "  - $label is in tree but NOT in archive"
      missing=$((missing + 1))
    fi
  done

  if ((missing > 0)); then
    log_warn "  $missing critical path(s) missing — archive may be 'green but parked'."
  else
    log_debug "Critical path check: all probes present"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# TELEMETRY: member type counts, excluded candidates, large duplicates
# ─────────────────────────────────────────────────────────────────────────────

GIT_TREE_CACHE=""
ensure_git_tree_cache() {
  if [[ -z "$GIT_TREE_CACHE" ]] && [[ -n "${TEMP_DIR:-}" ]]; then
    GIT_TREE_CACHE="$TEMP_DIR/git-tree.tsv"
    git -c core.quotePath=false ls-tree -r -l HEAD 2>/dev/null \
      | awk -F'\t' '{
          n = split($1, hdr, /[ ]+/)
          mode=hdr[1]; type=hdr[2]; sha=hdr[3]; size=hdr[4]
          path=$2
          printf "%s\t%s\t%s\t%s\t%s\n", mode, type, sha, size, path
        }' > "$GIT_TREE_CACHE" || true
  fi
}

compute_member_breakdown() {
  local list_file="$1"
  ensure_git_tree_cache
  local out="${list_file}.member-counts"
  if [[ ! -s "$GIT_TREE_CACHE" ]]; then
    {
      echo "PACK_REGULAR_FILE_COUNT=0"
      echo "PACK_SYMLINK_COUNT=0"
      echo "PACK_DIRECTORY_COUNT=0"
      echo "PACK_MEMBER_COUNT=0"
    } > "$out"
    return 0
  fi

  awk -F'\t' '
    NR==FNR { mode_of[$5]=$1; next }
    {
      m = ($0 in mode_of) ? mode_of[$0] : ""
      if      (m == "120000") sym++
      else if (m == "040000") dir++
      else                    reg++
    }
    END {
      printf "PACK_REGULAR_FILE_COUNT=%d\n", reg+0
      printf "PACK_SYMLINK_COUNT=%d\n",      sym+0
      printf "PACK_DIRECTORY_COUNT=%d\n",    dir+0
      printf "PACK_MEMBER_COUNT=%d\n",       (reg+0)+(sym+0)+(dir+0)
    }
  ' "$GIT_TREE_CACHE" "$list_file" > "$out"
}

compute_excluded_telemetry() {
  local list_file="$1"
  ensure_git_tree_cache
  local out_excluded="${list_file}.excluded-large.tsv"
  local out_counts="${list_file}.exclusion-counts.tsv"
  : > "$out_excluded"
  : > "$out_counts"
  [[ -s "$GIT_TREE_CACHE" ]] || return 0

  local incl_set="${list_file}.incl-set"
  sort -u "$list_file" > "$incl_set"

  local thresh="$EXCLUDED_THRESHOLD_BYTES"
  INCLUDE_LOCKFILES="$INCLUDE_LOCKFILES" \
  INCLUDE_VENDOR="$INCLUDE_VENDOR" \
  INCLUDE_GENERATED="$INCLUDE_GENERATED" \
  INCLUDE_STATIC="$INCLUDE_STATIC" \
  INCLUDE_LARGE_DATA="$INCLUDE_LARGE_DATA" \
  INCLUDE_REPORTS="$INCLUDE_REPORTS" \
  awk -F'\t' -v thresh="$thresh" "
    $(awk_categorize_function)
    NR==FNR { incl[\$0]=1; next }
    {
      size=\$4+0; path=\$5
      if (path in incl) next
      if (size <= thresh) next
      r = categorize(path)
      if (r == \"\") r = \"other\"
      printf \"%s\t%d\t%s\n\", path, size, r
    }
  " "$incl_set" "$GIT_TREE_CACHE" \
    | sort -t $'\t' -k2,2 -nr > "$out_excluded" || true

  if [[ -s "${list_file}.dropped" ]]; then
    awk '{ printf "%s\t%d\tsize_limit\n", $2, $1 }' "${list_file}.dropped" >> "$out_excluded"
    sort -t $'\t' -k2,2 -nr -o "$out_excluded" "$out_excluded" || true
  fi

  awk -F'\t' '{ c[$3]++ } END { for (k in c) printf "%s\t%d\n", k, c[k] }' \
    "$out_excluded" | sort -t $'\t' -k2,2 -nr > "$out_counts" || true

  rm -f "$incl_set"
}

compute_large_duplicates() {
  local list_file="$1"
  ensure_git_tree_cache
  local out="${list_file}.duplicates.tsv"
  : > "$out"
  [[ -s "$GIT_TREE_CACHE" ]] || return 0

  local thresh="$EXCLUDED_THRESHOLD_BYTES"
  awk -F'\t' -v thresh="$thresh" '
    NR==FNR { incl[$0]=1; next }
    {
      sha=$3; size=$4+0; path=$5
      if (!(path in incl)) next
      if (size <= thresh) next
      if (sha in seen) {
        groups[sha] = (groups[sha] == "" ? path : groups[sha] "\t" path)
        gsize[sha]  = size
      } else {
        seen[sha]   = path
        gsize[sha]  = size
      }
    }
    END {
      for (sha in groups) {
        printf "%s\t%d\t%s\t%s\n", sha, gsize[sha], seen[sha], groups[sha]
      }
    }
  ' "$list_file" "$GIT_TREE_CACHE" > "$out" || true
}

# ─────────────────────────────────────────────────────────────────────────────
# COMPRESSION
# ─────────────────────────────────────────────────────────────────────────────

deterministic_tar_flags() {
  local flags=""
  local tcmd
  tcmd=$(tar_cmd)

  if "$tcmd" --sort=name -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="--sort=name"
  fi
  if "$tcmd" --owner=0 --group=0 -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="$flags --owner=0 --group=0"
  fi
  local git_time
  # %cI = strict ISO 8601 (no internal spaces) — prevents word-splitting when
  # `$flags` is intentionally split inside create_tar_gz/create_tar_zst.
  git_time=$(git log -1 --format=%cI HEAD 2>/dev/null || true)
  if [[ -n "$git_time" ]] && "$tcmd" --mtime="2024-01-01T00:00:00Z" -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="$flags --mtime=$git_time"
  fi
  echo "$flags"
}

create_tar_gz() {
  local file_list="$1" output="$2" tcmd det
  tcmd=$(tar_cmd)
  det=$(deterministic_tar_flags)

  if $PIGZ_AVAILABLE; then
    log "Compressing with pigz ($PARALLEL_JOBS threads, deterministic)..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>>"$ARCHIVER_LOG" || true) | \
      pigz -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" --rsyncable > "$output"
  else
    log "Compressing with gzip..."
    # shellcheck disable=SC2086
    $tcmd $det -czf "$output" -T "$file_list" 2>>"$ARCHIVER_LOG" || true
  fi
}

create_tar_zst() {
  local file_list="$1" output="$2" tcmd det
  tcmd=$(tar_cmd)
  det=$(deterministic_tar_flags)

  if $PZSTD_AVAILABLE; then
    log "Compressing with pzstd ($PARALLEL_JOBS threads, level $COMPRESSION_LEVEL)..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>>"$ARCHIVER_LOG" || true) | \
      pzstd -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" -o "$output"
  elif $ZSTD_AVAILABLE; then
    log "Compressing with zstd..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>>"$ARCHIVER_LOG" || true) | \
      zstd -"$COMPRESSION_LEVEL" -T"$PARALLEL_JOBS" -o "$output"
  else
    die "zstd not available. Install: brew install zstd"
  fi
}

create_zip() {
  local file_list="$1" output="$2"
  log "Creating zip archive (deterministic)..."
  command -v zip >/dev/null 2>&1 || die "zip not available"
  zip -X -r -"$COMPRESSION_LEVEL" "$output" -@ < "$file_list" >/dev/null 2>>"$ARCHIVER_LOG"
}

# Append extra members (relative to $src_dir) to an existing archive of any format.
append_to_archive() {
  local output="$1" src_dir="$2"; shift 2
  # The archive path may be relative to the repo root; every branch below
  # cds into src_dir, so resolve it first or the members land in a fresh
  # archive inside the temp dir (silently, since zip's output is discarded).
  case "$output" in
    /*) ;;
    *)  output="$(pwd)/$output" ;;
  esac
  case "$FORMAT" in
    zip)
      (cd "$src_dir" && zip -X -r -"$COMPRESSION_LEVEL" "$output" "$@" >/dev/null 2>&1)
      ;;
    tar.gz|tar.zst)
      # tar cannot append to compressed streams; rebuild through a temp uncompressed tar.
      local tmp_tar="${output}.tmp.tar"
      case "$FORMAT" in
        tar.gz)  gzip -dc "$output" > "$tmp_tar" ;;
        tar.zst) zstd -dc "$output" > "$tmp_tar" ;;
      esac
      (cd "$src_dir" && tar -rf "$tmp_tar" "$@")
      case "$FORMAT" in
        tar.gz)  gzip -"$COMPRESSION_LEVEL" -c "$tmp_tar" > "$output" ;;
        tar.zst) zstd -q -"$COMPRESSION_LEVEL" -c "$tmp_tar" > "$output" ;;
      esac
      rm -f "$tmp_tar"
      ;;
  esac
}

# The archiver's stderr used to go to /dev/null. Surface it: a member that
# could not be read is exactly the silent content loss this script must not do.
report_archiver_diagnostics() {
  [[ -s "${ARCHIVER_LOG:-}" ]] || return 0
  local n
  n=$(wc -l < "$ARCHIVER_LOG" | tr -d ' ')
  log_warn "Archiver emitted $n diagnostic line(s) while writing the archive:"
  head -10 "$ARCHIVER_LOG" | sed 's/^/  /' >&2
  (( n > 10 )) && log_warn "  ... and $((n - 10)) more" || true
}

create_git_bundle() {
  local output_base="$1"
  local bundle="${output_base}.git-bundle"
  log "Creating git bundle ($GIT_DEPTH commits)..."
  if git bundle create "$bundle" --all --depth="$GIT_DEPTH" 2>/dev/null; then
    log_ok "Git bundle: $(basename "$bundle") ($(human_size "$(file_size "$bundle")"))"
    echo "$bundle"
  else
    log_warn "Git bundle creation failed (non-fatal)"
    echo ""
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# REPRODUCIBILITY MEASUREMENT
#
# Every value in the manifest's "reproducibility" block is established at run
# time — by probing the archiver actually used, by inspecting the file list
# actually packed, or by reading metadata back out of the archive that was just
# written. Nothing in that block is a literal. A property that cannot be
# established is reported as the string "not_verified", never as true.
#
# The measurable properties differ per format, so the block is format-aware.
# `deterministic_tar` describes tar and is reported as "not_applicable" for a
# zip archive; the zip path reports what `zip -X` really does — it omits the
# Unix uid/gid extra field, but zip has no --mtime equivalent, so member
# timestamps are the working tree's rather than a pinned value.
# ─────────────────────────────────────────────────────────────────────────────

# Quote an arbitrary string as a JSON string literal.
json_string() {
  printf '%s' "${1:-}" \
    | awk '{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); printf "\"%s\"", $0 }
           END { if (NR == 0) printf "\"\"" }'
}

# true | false | "not_verified" — JSON literal for a tri-state measurement.
repro_json() {
  case "$1" in
    yes) printf 'true' ;;
    no)  printf 'false' ;;
    *)   printf '"not_verified"' ;;
  esac
}

# Verbose, numeric-owner member listing of a tar archive. Prints nothing when
# no reader is available; callers treat empty output as "not measurable".
tar_verbose_listing() {
  local archive="$1"
  case "$archive" in
    *.tar.gz|*.tgz)
      tar -tvzf "$archive" --numeric-owner 2>/dev/null || true
      ;;
    *.tar.zst)
      command -v zstd >/dev/null 2>&1 || return 0
      # pipefail is on: guard the whole pipeline, not just its last stage.
      { zstd -d -c "$archive" 2>/dev/null | tar -tv --numeric-owner 2>/dev/null; } || true
      ;;
  esac
}

# Read uid/gid and mtime back out of a tar archive. Handles both listing
# dialects found on GNU and BSD userlands:
#   GNU tar : -rw-r--r-- 0/0        10993 2026-08-29 07:34 path
#   BSD tar : -rw-r--r--  0 0    0  10993 Aug 29 07:34     path
# An unrecognised dialect yields "unknown" for both properties instead of a
# guess. Sets REPRO_OWNERSHIP and REPRO_TIMESTAMPS to yes|no|unknown.
measure_tar_normalization() {
  local archive="$1" verdict
  REPRO_OWNERSHIP=unknown
  REPRO_TIMESTAMPS=unknown

  verdict=$(tar_verbose_listing "$archive" | awk '
    {
      if ($2 ~ /^[0-9]+\/[0-9]+$/) {                 # GNU tar --numeric-owner
        split($2, o, "/"); uid = o[1]; gid = o[2]; stamp = $4 " " $5
      } else if ($2 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ && $4 ~ /^[0-9]+$/) {
        uid = $3; gid = $4; stamp = $6 " " $7 " " $8 # BSD tar --numeric-owner
      } else {
        unparsed = 1; next
      }
      rows++
      if (uid + 0 != 0 || gid + 0 != 0) nonzero_owner = 1
      stamps[stamp] = 1
    }
    END {
      if (rows == 0 || unparsed) { print "unknown unknown"; exit }
      n = 0
      for (s in stamps) n++
      printf "%s %s\n", (nonzero_owner ? "no" : "yes"), (n == 1 ? "yes" : "no")
    }
  ') || true

  [[ -n "$verdict" ]] || return 0
  REPRO_OWNERSHIP="${verdict%% *}"
  REPRO_TIMESTAMPS="${verdict##* }"
}

# Same for zip. Ownership: `zip -X` omits the Unix uid/gid extra field, so the
# measurement is "no central-directory entry carries a non-empty extra field".
# Timestamps: zip records each member's filesystem mtime, so the measurement is
# "all members share one timestamp".
measure_zip_normalization() {
  local archive="$1" counts total nonzero rows distinct
  REPRO_OWNERSHIP=unknown
  REPRO_TIMESTAMPS=unknown

  if command -v unzip >/dev/null 2>&1; then
    counts=$({ unzip -Zv "$archive" 2>/dev/null || true; } | awk '
      /length of extra field:/ { total++; if ($(NF - 1) + 0 != 0) nonzero++ }
      END { printf "%d %d\n", total + 0, nonzero + 0 }
    ') || true
    total="${counts%% *}"; nonzero="${counts##* }"
    if [[ "${total:-0}" -gt 0 ]]; then
      if [[ "${nonzero:-0}" -eq 0 ]]; then REPRO_OWNERSHIP=yes; else REPRO_OWNERSHIP=no; fi
    fi
  fi

  if command -v zipinfo >/dev/null 2>&1; then
    counts=$({ zipinfo -T "$archive" 2>/dev/null || true; } | awk '
      # -T renders the member mtime as yyyymmdd.hhmmss in field 7; the member
      # name is last, so filenames containing spaces do not shift it.
      (NF >= 8 && $7 ~ /^[0-9]+\.[0-9]+$/ && length($7) == 15) { rows++; stamps[$7] = 1 }
      END { n = 0; for (s in stamps) n++; printf "%d %d\n", rows + 0, n }
    ') || true
    rows="${counts%% *}"; distinct="${counts##* }"
    if [[ "${rows:-0}" -gt 0 ]]; then
      if [[ "${distinct:-0}" -eq 1 ]]; then REPRO_TIMESTAMPS=yes; else REPRO_TIMESTAMPS=no; fi
    fi
  fi
}

# Emit the body (no braces) of the manifest's "reproducibility" object.
# $3 is the archive member listing generate_manifest already produced.
reproducibility_block() {
  local archive="$1" file_list="$2" actual_listing="${3:-}"
  local det_tar_json flags_json measurement
  local ownership timestamps member_order list_sorted copyfile

  REPRO_OWNERSHIP=unknown
  REPRO_TIMESTAMPS=unknown

  case "$FORMAT" in
    tar.gz|tar.zst)
      det_tar_json=$(tar_supports_sort 2>/dev/null && echo "true" || echo "false")
      flags_json=$(json_string "$(deterministic_tar_flags)")
      measurement="tar-verbose-listing"
      measure_tar_normalization "$archive"
      ;;
    zip)
      # Not produced by tar at all — reporting a tar property here would be
      # meaningless, so the field says so instead of guessing.
      det_tar_json='"not_applicable"'
      flags_json=$(json_string "-X -r -${COMPRESSION_LEVEL} -@")
      measurement="zip-central-directory"
      measure_zip_normalization "$archive"
      ;;
    *)
      det_tar_json='"not_verified"'
      flags_json='""'
      measurement="none"
      ;;
  esac

  ownership=$(repro_json "$REPRO_OWNERSHIP")
  timestamps=$(repro_json "$REPRO_TIMESTAMPS")

  # Member order and file-list order are compared with the ambient collation —
  # the same `sort` that produced the list — so "sorted" means the same thing
  # on both sides. The collation is reported alongside so the claim is
  # self-describing rather than locale-blind.
  if [[ -s "${actual_listing:-/dev/null}" ]]; then
    member_order=$(sort -c "$actual_listing" 2>/dev/null && echo true || echo false)
  else
    member_order='"not_verified"'
  fi

  if [[ -s "$file_list" ]]; then
    list_sorted=$(sort -c "$file_list" 2>/dev/null && echo true || echo false)
  else
    list_sorted='"not_verified"'
  fi

  # Measured from the environment the archiver actually ran in, not asserted.
  if [[ "${COPYFILE_DISABLE:-}" == "1" ]]; then copyfile=true; else copyfile=false; fi

  cat <<JSON
    "format": "$FORMAT",
    "measured_by": "$measurement",
    "collation": $(json_string "${LC_ALL:-${LC_COLLATE:-${LANG:-C}}}"),
    "archiver_normalization_flags": $flags_json,
    "deterministic_tar": $det_tar_json,
    "normalized_ownership": $ownership,
    "normalized_timestamps": $timestamps,
    "member_order_sorted": $member_order,
    "sorted_file_list": $list_sorted,
    "copyfile_disabled": $copyfile
JSON
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST
# ─────────────────────────────────────────────────────────────────────────────

generate_manifest() {
  local archive="$1" file_list="$2" duration="${3:-0}" temp_dir="${4:-.}"
  local manifest="${archive}.manifest.json"

  local size checksum file_count
  size=$(file_size "$archive")
  checksum=$(sha256 "$archive")

  # Count actual archive members. On a dirty tree, file_list may reference
  # paths that no longer exist on disk → tar silently drops them. Source the
  # actual count from the archive so the manifest reflects reality.
  local actual_listing="$temp_dir/archive-listing.txt"
  case "$archive" in
    *.tar.gz|*.tgz)  tar -tzf "$archive" 2>/dev/null > "$actual_listing" || true ;;
    *.tar.zst)       zstd -d -c "$archive" 2>/dev/null | tar -t > "$actual_listing" || true ;;
    *.zip)           unzip -Z1 "$archive" 2>/dev/null > "$actual_listing" || true ;;
  esac

  if [[ -s "$actual_listing" ]]; then
    file_count=$(wc -l < "$actual_listing" | tr -d ' ')
  else
    file_count=$(wc -l < "$file_list" | tr -d ' ')
  fi

  # Member counts (regular/symlink/directory/member) — from git tree, but
  # narrowed to the actual archive listing when available.
  local PACK_REGULAR_FILE_COUNT=0 PACK_SYMLINK_COUNT=0 PACK_DIRECTORY_COUNT=0 PACK_MEMBER_COUNT=0
  if [[ -s "$actual_listing" ]] && [[ -s "${GIT_TREE_CACHE:-/dev/null}" ]]; then
    # Recompute counts from actual archive listing (dirty-tree-correct).
    local member_recount
    member_recount=$(awk -F'\t' '
      NR==FNR { mode_of[$5]=$1; next }
      {
        m = ($0 in mode_of) ? mode_of[$0] : ""
        if      (m == "120000") sym++
        else if (m == "040000") dir++
        else                    reg++
      }
      END {
        printf "PACK_REGULAR_FILE_COUNT=%d\nPACK_SYMLINK_COUNT=%d\nPACK_DIRECTORY_COUNT=%d\nPACK_MEMBER_COUNT=%d\n", reg+0, sym+0, dir+0, (reg+0)+(sym+0)+(dir+0)
      }
    ' "$GIT_TREE_CACHE" "$actual_listing")
    eval "$member_recount"
  elif [[ -f "${file_list}.member-counts" ]]; then
    # shellcheck disable=SC1090
    source "${file_list}.member-counts"
  fi

  local git_branch git_commit git_commit_full git_commit_time
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
  git_commit_full=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
  git_commit_time=$(git log -1 --format=%cI HEAD 2>/dev/null || echo "unknown")

  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -s "$size_cache" ]]; then
    git -c core.quotePath=false ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi

  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache" "$file_list")

  # Extension breakdown (top 20)
  local ext_breakdown
  ext_breakdown=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
    | sort | uniq -c | sort -rn \
    | awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  ext_breakdown=$(printf '%s' "$ext_breakdown" | sed '$ s/,$//')

  # Directory breakdown (top 20)
  local dir_breakdown
  dir_breakdown=$(cut -d/ -f1 "$file_list" | sort | uniq -c | sort -rn \
    | awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  dir_breakdown=$(printf '%s' "$dir_breakdown" | sed '$ s/,$//')

  # App breakdown (handles zero-match without breaking pipefail)
  local app_breakdown
  app_breakdown=$( { grep '^apps/' "$file_list" 2>/dev/null || true; } \
    | cut -d/ -f2 | sort | uniq -c | sort -rn \
    | awk 'NR<=30 {printf "      \"%s\": %d,\n", $2, $1}')
  app_breakdown=$(printf '%s' "$app_breakdown" | sed '$ s/,$//')

  # Top 20 largest INCLUDED files. Escape backslash + double-quote in paths
  # before embedding in JSON (git-tracked paths cannot contain `"`, but
  # backslashes are legal on macOS/Linux checkouts and would corrupt JSON).
  local top_files
  top_files=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
    "$size_cache" "$file_list" | sort -rn \
    | awk 'NR<=20 {
        path=$0; sub(/^[^ ]+ /, "", path)
        gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        printf "      {\"path\": \"%s\", \"size_bytes\": %d},\n", path, $1
      }')
  top_files=$(printf '%s' "$top_files" | sed '$ s/,$//')

  # Top 50 excluded large candidates with reason (same JSON escape).
  local excluded_top="[]"
  if [[ -s "${file_list}.excluded-large.tsv" ]]; then
    excluded_top=$(awk -F'\t' 'NR<=50 {
        path=$1; gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        printf "      {\"path\": \"%s\", \"size_bytes\": %d, \"reason\": \"%s\"},\n", path, $2, $3
      }' "${file_list}.excluded-large.tsv")
    excluded_top="[
$(printf '%s' "$excluded_top" | sed '$ s/,$//')
    ]"
  fi

  # Exclusion reason counts
  local reason_counts="{}"
  if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
    reason_counts=$(awk -F'\t' '{printf "      \"%s\": %d,\n", $1, $2}' "${file_list}.exclusion-counts.tsv")
    reason_counts="{
$(printf '%s' "$reason_counts" | sed '$ s/,$//')
    }"
  fi

  # Large duplicates (JSON-escape each path element).
  local duplicates="[]"
  if [[ -s "${file_list}.duplicates.tsv" ]]; then
    duplicates=$(awk -F'\t' 'NR<=20 {
      sha=$1; size=$2;
      paths=""
      for (i=3; i<=NF; i++) {
        path=$i; gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        if (paths != "") paths=paths","; paths=paths"\""path"\""
      }
      printf "      {\"sha\": \"%s\", \"size_bytes\": %d, \"paths\": [%s]},\n", sha, size, paths
    }' "${file_list}.duplicates.tsv")
    duplicates="[
$(printf '%s' "$duplicates" | sed '$ s/,$//')
    ]"
  fi

  # Incremental info
  local incremental_json="null"
  if   [[ -n "$SINCE_REF" ]]; then incremental_json="{\"mode\": \"since\", \"ref\": \"$SINCE_REF\"}"
  elif $CHANGED_MODE;             then incremental_json="{\"mode\": \"changed\", \"ref\": \"HEAD~1\"}"
  elif ((RECENT_DAYS > 0));       then incremental_json="{\"mode\": \"recent_days\", \"days\": $RECENT_DAYS}"
  elif [[ -n "$TARGET_APP" ]];    then incremental_json="{\"mode\": \"app\", \"app\": \"$TARGET_APP\"}"
  fi

  local profile_json="null"
  [[ -n "$PROFILE" ]] && profile_json="\"$PROFILE\""

  local est_tokens=$((total_bytes / 4))
  local dirty_porcelain_escaped
  dirty_porcelain_escaped=$(printf '%s' "$GIT_STATUS_PORCELAIN" \
    | awk '{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); printf "%s\\n", $0 }')

  local repro_block
  repro_block=$(reproducibility_block "$archive" "$file_list" "$actual_listing")

  local warnings_json="[]"
  if $GIT_DIRTY; then
    warnings_json="[\"working tree dirty at archive time — manifest contains git.dirty_files snapshot\"]"
  fi

  cat > "$manifest" << EOF
{
  "version": "$VERSION",
  "generator": "$SCRIPT_NAME",
  "created": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "platform": "prismatic-platform",
  "archive": {
    "name": "$(basename "$archive")",
    "format": "$FORMAT",
    "size_bytes": $size,
    "size_human": "$(human_size "$size")",
    "file_count": $file_count,
    "regular_file_count": $PACK_REGULAR_FILE_COUNT,
    "symlink_count": $PACK_SYMLINK_COUNT,
    "directory_count": $PACK_DIRECTORY_COUNT,
    "member_count": $PACK_MEMBER_COUNT,
    "checksum_sha256": "$checksum",
    "compression_level": $COMPRESSION_LEVEL,
    "uncompressed_bytes": $total_bytes,
    "uncompressed_human": "$(human_size "$total_bytes")",
    "compression_ratio": "$(awk -v s="$size" -v u="$total_bytes" 'BEGIN{ if (u>0) printf "%.1f%%", (s/u)*100; else print "N/A" }')"
  },
  "git": {
    "branch": "$git_branch",
    "commit_short": "$git_commit",
    "commit_full": "$git_commit_full",
    "commit_time": "$git_commit_time",
    "dirty": $GIT_DIRTY,
    "dirty_changed_count": $GIT_DIRTY_CHANGED,
    "dirty_untracked_count": $GIT_DIRTY_UNTRACKED,
    "dirty_porcelain": "$dirty_porcelain_escaped",
    "bundle_included": $INCLUDE_GIT,
    "bundle_depth": $GIT_DEPTH
  },
  "options": {
    "profile": $profile_json,
    "include_source": $INCLUDE_SOURCE,
    "include_tests": $INCLUDE_TESTS,
    "include_docs": $INCLUDE_DOCS,
    "include_aiad": $INCLUDE_AIAD,
    "include_claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "include_session": $INCLUDE_SESSION,
    "include_infra": $INCLUDE_INFRA,
    "include_lockfiles": $INCLUDE_LOCKFILES,
    "include_vendor": $INCLUDE_VENDOR,
    "include_generated": $INCLUDE_GENERATED,
    "include_static": $INCLUDE_STATIC,
    "include_large_data": $INCLUDE_LARGE_DATA,
    "include_reports": $INCLUDE_REPORTS,
    "max_file_mb": $MAX_FILE_MB,
    "max_archive_mb": $MAX_ARCHIVE_MB,
    "excluded_threshold_bytes": $EXCLUDED_THRESHOLD_BYTES,
    "parallel_jobs": $PARALLEL_JOBS,
    "incremental": $incremental_json,
    "allow_dirty": $ALLOW_DIRTY,
    "allow_verify_failure": $ALLOW_VERIFY_FAILURE
  },
  "breakdown": {
    "by_extension": {
$ext_breakdown
    },
    "by_directory": {
$dir_breakdown
    },
    "by_app": {
$app_breakdown
    },
    "top_largest_files": [
$top_files
    ],
    "excluded_large_candidates": $excluded_top,
    "exclusion_reason_counts": $reason_counts,
    "large_duplicates": $duplicates
  },
  "analysis": {
    "estimated_tokens": $est_tokens,
    "estimated_tokens_human": "~$((est_tokens / 1000))K",
    "pack_duration_seconds": $duration
  },
  "reproducibility": {
$repro_block
  },
  "tools": {
    "pigz": $PIGZ_AVAILABLE,
    "zstd": $ZSTD_AVAILABLE,
    "pzstd": $PZSTD_AVAILABLE,
    "gtar": $GTAR_AVAILABLE,
    "cpu_cores": $NPROC
  },
  "warnings": $warnings_json
}
EOF

  log_ok "Manifest: $(basename "$manifest")"
}

# ─────────────────────────────────────────────────────────────────────────────
# VERIFY
# ─────────────────────────────────────────────────────────────────────────────

verify_archive() {
  local archive="$1" errors=0 warnings=0
  header "Verifying Archive: $(basename "$archive")"

  if [[ ! -f "$archive" ]]; then
    log_err "Archive not found: $archive"; return 1
  fi
  local size
  size=$(file_size "$archive")
  ((size == 0)) && { log_err "Archive is empty (0 bytes)"; return 1; }
  log_ok "Archive exists: $(human_size "$size")"

  local manifest="${archive}.manifest.json"
  local manifest_dirty=false
  local manifest_include_vendor=false
  local manifest_include_lockfiles=false
  local manifest_profile=""
  local manifest_member_count=0

  if [[ -f "$manifest" ]]; then
    local expected actual
    expected=$(grep -o '"checksum_sha256": "[^"]*"' "$manifest" | cut -d'"' -f4)
    actual=$(sha256 "$archive")
    if [[ "$expected" == "$actual" ]]; then
      log_ok "Checksum matches: ${actual:0:16}..."
    else
      log_err "Checksum mismatch! manifest=$expected actual=$actual"
      errors=$((errors + 1))
    fi
    grep -q '"dirty": true' "$manifest" && manifest_dirty=true
    grep -q '"include_vendor": true' "$manifest" && manifest_include_vendor=true
    grep -q '"include_lockfiles": true' "$manifest" && manifest_include_lockfiles=true
    manifest_profile=$(grep -o '"profile": "[^"]*"' "$manifest" | head -1 | cut -d'"' -f4 || true)
    manifest_member_count=$(grep -o '"member_count": [0-9]*' "$manifest" | head -1 | grep -o '[0-9]*' || echo 0)

    if $manifest_dirty; then
      log_warn "Manifest reports dirty=true (archive was made on a dirty working tree)"
      warnings=$((warnings + 1))
    fi
  else
    log_warn "No manifest at: $manifest"
    warnings=$((warnings + 1))
  fi

  # Use a tempfile for the listing to avoid pipefail+SIGPIPE issues on huge
  # archives, and to allow grep -q to use the file directly.
  local listing_file
  listing_file=$(mktemp)
  # shellcheck disable=SC2064
  trap "rm -f '$listing_file'" RETURN
  case "$archive" in
    *.tar.gz|*.tgz)
      tar -tzf "$archive" 2>/dev/null > "$listing_file" \
        || { log_err "tar.gz integrity FAILED"; return 1; }
      log_ok "tar.gz integrity: ok"
      ;;
    *.tar.zst)
      if zstd -d -c "$archive" 2>/dev/null | tar -t >/dev/null 2>&1; then
        zstd -d -c "$archive" 2>/dev/null | tar -t > "$listing_file"
        log_ok "tar.zst integrity: ok"
      else
        log_err "tar.zst integrity FAILED"
        return 1
      fi
      ;;
    *.zip)
      if unzip -t "$archive" >/dev/null 2>&1; then
        unzip -Z1 "$archive" 2>/dev/null > "$listing_file"
        log_ok "zip integrity: ok"
      else
        log_err "zip integrity FAILED"
        return 1
      fi
      ;;
    *)
      log_err "Unknown archive format: $archive"; return 1 ;;
  esac

  # Reuse the packer's own classifier rather than a second, drifting copy of
  # the patterns: whatever categorize() calls a secret is exactly what must not
  # be in the archive, and the `.env.*.{template,example,sample,dist}`
  # exception applies on both sides by construction.
  # One member is_secret_path() flags by NAME and must ship anyway: the
  # generated layer's own redaction ledger, `_meta/secret-scan.txt`. It lists
  # file names, counts and the redaction mark — never a matched value — and it
  # is the artefact that proves the layer was scanned at all.
  local sensitive_file="${listing_file}.sensitive" sensitive n_sensitive
  awk "$(awk_categorize_function)"'
    $0 == "_meta/secret-scan.txt" { next }
    is_secret_path($0) { print }
  ' "$listing_file" > "$sensitive_file" 2>/dev/null || true
  n_sensitive=$(wc -l < "$sensitive_file" | tr -d ' ')
  sensitive=$(head -5 "$sensitive_file")
  rm -f "$sensitive_file"
  if [[ -n "$sensitive" ]]; then
    log_err "Potentially sensitive files in archive ($n_sensitive):"
    printf '%s\n' "$sensitive" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No forbidden/sensitive files detected"
  fi

  local leakage
  leakage=$(grep -E '(^|/)(_build|deps|node_modules)/' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$leakage" ]]; then
    log_err "Build/dep directory leakage:"
    printf '%s\n' "$leakage" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No _build/deps/node_modules leakage"
  fi

  local binouts
  binouts=$(grep -E '\.(beam|so|dylib|a|o|ez|plt|class|jar|wasm|exe|dll)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$binouts" ]]; then
    log_err "Compiled binary outputs in archive:"
    printf '%s\n' "$binouts" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No compiled binary outputs"
  fi

  local archives
  archives=$(grep -E '\.(tar|tar\.gz|tar\.zst|tgz|zip|7z|dmg|duckdb|sqlite|db)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$archives" ]]; then
    log_warn "Archive/database files inside archive:"
    printf '%s\n' "$archives" | sed 's/^/    /'
    warnings=$((warnings + 1))
  fi

  local forks
  forks=$(grep -E '(^|/)\._' "$listing_file" 2>/dev/null | head -3 || true)
  if [[ -n "$forks" ]]; then
    log_warn "macOS resource forks (._) present:"
    printf '%s\n' "$forks" | sed 's/^/    /'
    warnings=$((warnings + 1))
  else
    log_ok "No macOS resource forks"
  fi

  local mins
  mins=$(grep -E '\.min\.(js|css)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$mins" ]] && ! $manifest_include_vendor; then
    if [[ "$manifest_profile" != "forensic" && "$manifest_profile" != "analyst" && "$manifest_profile" != "full" && "$manifest_profile" != "llm-max" ]]; then
      log_warn "Minified vendor assets present (manifest does not allow vendor):"
      printf '%s\n' "$mins" | sed 's/^/    /'
      warnings=$((warnings + 1))
    fi
  else
    log_ok "No unauthorised minified vendor assets"
  fi

  local dupes
  dupes=$(sort "$listing_file" | uniq -d | head -5 || true)
  if [[ -n "$dupes" ]]; then
    log_warn "Duplicate paths in archive:"
    printf '%s\n' "$dupes" | sed 's/^/    /'
    warnings=$((warnings + 1))
  else
    log_ok "No duplicate paths"
  fi

  if [[ "$manifest_profile" != "infra" ]]; then
    local missing=()
    for cf in CLAUDE.md mix.exs README.md; do
      if ! grep -qx "$cf" "$listing_file" 2>/dev/null; then
        missing+=("$cf")
      fi
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
      log_ok "Critical files present: CLAUDE.md mix.exs README.md"
    else
      log_warn "Missing critical files: ${missing[*]}"
      warnings=$((warnings + 1))
    fi
  fi

  if [[ -f "$manifest" ]]; then
    local m_count a_count
    m_count=$(grep -o '"file_count": [0-9]*' "$manifest" | grep -o '[0-9]*' | head -1)
    a_count=$(wc -l < "$listing_file" | tr -d ' ')
    if [[ "$m_count" -gt 0 ]] && [[ "$a_count" -gt 0 ]]; then
      local diff=$((a_count - m_count))
      if [[ ${diff#-} -le 2 ]]; then
        log_ok "Manifest/archive file count consistent ($a_count vs $m_count)"
      else
        log_warn "Manifest/archive count drift: manifest=$m_count archive=$a_count"
        warnings=$((warnings + 1))
      fi
    fi
    if [[ "$manifest_member_count" -gt 0 ]] && [[ "$a_count" -gt 0 ]]; then
      local mdiff=$((a_count - manifest_member_count))
      if [[ ${mdiff#-} -le 2 ]]; then
        log_ok "Manifest member_count consistent with archive listing"
      else
        log_warn "member_count drift: manifest=$manifest_member_count archive=$a_count"
        warnings=$((warnings + 1))
      fi
    fi
  fi

  echo ""
  if   ((errors > 0));   then log_err  "Verification FAILED: $errors error(s), $warnings warning(s)"; return 1
  elif ((warnings > 0)); then log_warn "Verification PASSED with $warnings warning(s)"; return 0
  else                        log_ok   "Verification PASSED: all checks clean"; return 0
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST DIFF
# ─────────────────────────────────────────────────────────────────────────────

diff_against_manifest() {
  local file_list="$1" prev_manifest="$2"

  if [[ ! -f "$prev_manifest" ]]; then
    log_err "Previous manifest not found: $prev_manifest"; return 1
  fi

  header "Manifest Diff"
  log "Comparing current file list against: $(basename "$prev_manifest")"

  local prev_archive_name prev_archive_dir prev_archive
  prev_archive_name=$(grep -o '"name": "[^"]*"' "$prev_manifest" | head -1 | cut -d'"' -f4)
  prev_archive_dir=$(dirname "$prev_manifest")
  prev_archive="${prev_archive_dir}/${prev_archive_name}"

  local prev_files curr_sorted
  prev_files=$(mktemp)
  curr_sorted=$(mktemp)

  if [[ -f "$prev_archive" ]]; then
    case "$prev_archive" in
      *.tar.gz|*.tgz) tar -tf "$prev_archive" 2>/dev/null | sort > "$prev_files" ;;
      *.tar.zst)     zstd -d -c "$prev_archive" 2>/dev/null | tar -t | sort > "$prev_files" ;;
      *.zip)         unzip -Z1 "$prev_archive" 2>/dev/null | sort > "$prev_files" ;;
      *)             log_warn "Unsupported archive format for diff"; rm -f "$prev_files" "$curr_sorted"; return 1 ;;
    esac
  else
    local prev_count curr_count
    prev_count=$(grep -o '"file_count": [0-9]*' "$prev_manifest" | grep -o '[0-9]*' | head -1)
    curr_count=$(wc -l < "$file_list" | tr -d ' ')
    printf "  Previous: %s files\n  Current:  %s files\n  Delta:    %s files\n" \
      "$prev_count" "$curr_count" "$((curr_count - prev_count))"
    rm -f "$prev_files" "$curr_sorted"
    return 0
  fi

  sort "$file_list" > "$curr_sorted"

  local added removed prev_total curr_total
  added=$(comm -13 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  removed=$(comm -23 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  prev_total=$(wc -l < "$prev_files" | tr -d ' ')
  curr_total=$(wc -l < "$curr_sorted" | tr -d ' ')

  printf '%bSummary:%b\n' "$C_BOLD" "$C_RESET"
  printf "  Previous: %s\n  Current:  %s\n  Added:    +%s\n  Removed:  -%s\n" \
    "$prev_total" "$curr_total" "$added" "$removed"

  if ((added > 0)); then
    printf '\n%bAdded (first 20):%b\n' "$C_BOLD" "$C_RESET"
    comm -13 "$prev_files" "$curr_sorted" | head -20 | sed 's/^/  + /'
  fi
  if ((removed > 0)); then
    printf '\n%bRemoved (first 20):%b\n' "$C_BOLD" "$C_RESET"
    comm -23 "$prev_files" "$curr_sorted" | head -20 | sed 's/^/  - /'
  fi

  rm -f "$prev_files" "$curr_sorted"
  log_ok "Diff complete"
}

# ─────────────────────────────────────────────────────────────────────────────
# DRY RUN REPORT
# ─────────────────────────────────────────────────────────────────────────────

dry_run_report() {
  local file_list="$1" temp_dir="$2"
  local total
  total=$(wc -l < "$file_list" | tr -d ' ')

  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -s "$size_cache" ]]; then
    git -c core.quotePath=false ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi

  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache" "$file_list")
  local total_tokens=$((total_bytes / 4))
  local est_compressed=$((total_bytes * 30 / 100))

  # Member counts (sourced if present)
  local PACK_REGULAR_FILE_COUNT=0 PACK_SYMLINK_COUNT=0 PACK_DIRECTORY_COUNT=0 PACK_MEMBER_COUNT=0
  if [[ -f "${file_list}.member-counts" ]]; then
    # shellcheck disable=SC1090
    source "${file_list}.member-counts"
  fi

  if $JSON_OUTPUT; then
    local ext_json app_json top_json excluded_json="[]" reason_counts_json="{}"

    ext_json=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
      | sort | uniq -c | sort -rn \
      | awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    app_json=$( { grep '^apps/' "$file_list" 2>/dev/null || true; } \
      | cut -d/ -f2 | sort | uniq -c | sort -rn \
      | awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    top_json=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache" "$file_list" | sort -rn \
      | awk 'NR<=10 {if(NR>1) printf ","; printf "{\"path\":\"%s\",\"size\":%d}", $2, $1}')

    if [[ -s "${file_list}.excluded-large.tsv" ]]; then
      excluded_json=$(awk -F'\t' 'NR<=10 {if(NR>1) printf ","; printf "{\"path\":\"%s\",\"size\":%d,\"reason\":\"%s\"}", $1, $2, $3}' "${file_list}.excluded-large.tsv")
      excluded_json="[$excluded_json]"
    fi

    if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
      reason_counts_json=$(awk -F'\t' 'BEGIN{first=1} {if(!first) printf ","; printf "\"%s\":%d", $1, $2; first=0}' "${file_list}.exclusion-counts.tsv")
      reason_counts_json="{$reason_counts_json}"
    fi

    cat << EOF
{
  "dry_run": true,
  "file_count": $total,
  "regular_file_count": $PACK_REGULAR_FILE_COUNT,
  "symlink_count": $PACK_SYMLINK_COUNT,
  "directory_count": $PACK_DIRECTORY_COUNT,
  "member_count": $PACK_MEMBER_COUNT,
  "uncompressed_bytes": $total_bytes,
  "uncompressed_human": "$(human_size "$total_bytes")",
  "estimated_compressed_bytes": $est_compressed,
  "estimated_compressed_human": "$(human_size "$est_compressed")",
  "estimated_tokens": $total_tokens,
  "estimated_tokens_human": "~$((total_tokens / 1000))K",
  "format": "$FORMAT",
  "profile": "${PROFILE:-balanced}",
  "git": {
    "dirty": $GIT_DIRTY,
    "dirty_changed_count": $GIT_DIRTY_CHANGED,
    "dirty_untracked_count": $GIT_DIRTY_UNTRACKED
  },
  "options": {
    "source": $INCLUDE_SOURCE,
    "tests": $INCLUDE_TESTS,
    "docs": $INCLUDE_DOCS,
    "aiad": $INCLUDE_AIAD,
    "claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "session": $INCLUDE_SESSION,
    "infra": $INCLUDE_INFRA,
    "lockfiles": $INCLUDE_LOCKFILES,
    "vendor": $INCLUDE_VENDOR,
    "generated": $INCLUDE_GENERATED,
    "static": $INCLUDE_STATIC,
    "large_data": $INCLUDE_LARGE_DATA,
    "reports": $INCLUDE_REPORTS,
    "git": $INCLUDE_GIT,
    "max_file_mb": $MAX_FILE_MB,
    "excluded_threshold_bytes": $EXCLUDED_THRESHOLD_BYTES,
    "allow_dirty": $ALLOW_DIRTY
  },
  "breakdown_by_extension": {$ext_json},
  "breakdown_by_app": {$app_json},
  "top_largest_included": [$top_json],
  "top_excluded_large": $excluded_json,
  "exclusion_reason_counts": $reason_counts_json
}
EOF
  else
    header "Dry Run — Files to Pack ($total files would be included)"

    printf '%bMember counts:%b\n' "$C_BOLD" "$C_RESET"
    printf "  regular_file_count: %d\n  symlink_count:      %d\n  directory_count:    %d\n  member_count:       %d\n\n" \
      "$PACK_REGULAR_FILE_COUNT" "$PACK_SYMLINK_COUNT" "$PACK_DIRECTORY_COUNT" "$PACK_MEMBER_COUNT"

    printf '%bBy extension:%b\n' "$C_BOLD" "$C_RESET"
    awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
      | sort | uniq -c | sort -rn \
      | awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
    echo ""

    local app_count
    app_count=$(awk '/^apps\// {n++} END{print n+0}' "$file_list")
    if ((app_count > 0)); then
      printf '%bBy app:%b (top 10)\n' "$C_BOLD" "$C_RESET"
      grep '^apps/' "$file_list" | cut -d/ -f2 | sort | uniq -c | sort -rn \
        | awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
      echo ""
    fi

    printf '%bSize estimate:%b\n' "$C_BOLD" "$C_RESET"
    printf "  Uncompressed: %s\n  Compressed:   ~%s (est. 30%%)\n  Tokens:       ~%dK\n\n" \
      "$(human_size "$total_bytes")" "$(human_size "$est_compressed")" "$((total_tokens / 1000))"

    printf '%bTop 10 largest INCLUDED files:%b\n' "$C_BOLD" "$C_RESET"
    awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache" "$file_list" | sort -rn | awk 'NR<=10' \
      | while read -r fsize fpath; do
          printf "  %8s  %s\n" "$(human_size "$fsize")" "$fpath"
        done

    if [[ -s "${file_list}.excluded-large.tsv" ]]; then
      echo ""
      printf '%bTop 10 EXCLUDED large files (>%dKB) with reason:%b\n' "$C_BOLD" "$((EXCLUDED_THRESHOLD_BYTES/1024))" "$C_RESET"
      awk -F'\t' 'NR<=10 {printf "  %s [%s] %s\n", $2, $3, $1}' "${file_list}.excluded-large.tsv" \
        | while read -r line; do
            printf "  %s\n" "$line"
          done
    fi

    if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
      echo ""
      printf '%bExclusion reason counts:%b\n' "$C_BOLD" "$C_RESET"
      awk -F'\t' '{printf "  %-12s %d\n", $1, $2}' "${file_list}.exclusion-counts.tsv"
    fi

    echo ""
    printf '%bFirst 50 included files:%b\n' "$C_BOLD" "$C_RESET"
    awk 'NR<=50' "$file_list" | sed 's/^/  /'
    if ((total > 50)); then
      printf '  %s... and %d more%s\n' "$C_DIM" "$((total - 50))" "$C_RESET"
    fi

    local warnings=()
    if grep -qE '\.min\.(js|css)$' "$file_list" 2>/dev/null && ! $INCLUDE_VENDOR; then
      warnings+=("minified vendor assets included unexpectedly")
    fi
    if grep -qE '/(_build|deps|node_modules)/' "$file_list" 2>/dev/null; then
      warnings+=("build/dep directories leaked into selection")
    fi
    if $GIT_DIRTY && ! $ALLOW_DIRTY; then
      warnings+=("working tree dirty — real archive creation will FAIL without --allow-dirty")
    fi
    if ((${#warnings[@]} > 0)); then
      echo ""
      log_warn "Selection sanity warnings:"
      for w in "${warnings[@]}"; do log_warn "  - $w"; done
    fi

    echo ""
    log_ok "Dry run complete ($total files, ~$(human_size "$total_bytes") uncompressed)"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# SNAPSHOT WRITER (DX/CI deliverables)
# ─────────────────────────────────────────────────────────────────────────────

write_snapshot_files() {
  local snap_dir="$1" archive_path="$2" manifest_path="$3"
  local archive_name archive_size archive_sha
  archive_name="$(basename "$archive_path")"
  archive_size=$(file_size "$archive_path")
  archive_sha=$(sha256 "$archive_path")

  local git_branch git_sha
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_sha=$(git rev-parse --short=10 HEAD 2>/dev/null || echo "unknown")

  if [[ -n "$INTENT_TEXT" ]]; then
    cat > "$snap_dir/INTENT.md" <<EOF
# INTENT

$INTENT_TEXT
EOF
  else
    cat > "$snap_dir/INTENT.md" <<'EOF'
# INTENT

Purpose:
- Provide an LLM-friendly snapshot of the Prismatic Platform repository
  for analysis, review, due-diligence, or cross-session continuity.

Current pain (typical):
- Context drift between sessions
- AI inferring state from logs instead of source
- Repeated re-explanation of the same architecture

Desired outcome:
- Stable shared context
- Faster convergence to actionable answers
- Lower frustration

Override this file via `--intent "..."` or by editing it before upload.
EOF
  fi

  local focus_render
  if [[ -n "$FOCUS_LIST" ]]; then
    focus_render=$(printf '%s' "$FOCUS_LIST" | tr ',' '\n' | sed 's/^/- /')
  else
    focus_render=$(cat <<'EOF'
- apps/
- config/
- scripts/
- docs/
- .claude/
- .aiad/
EOF
)
  fi
  cat > "$snap_dir/FOCUS.md" <<EOF
# FOCUS

Primary focus paths:
$focus_render

Secondary:
- test/
- sites/

Ignore unless evidence requires otherwise:
- _build/
- deps/
- node_modules/
- tmp/
- .pack/
EOF

  cat > "$snap_dir/AI_README.md" <<'EOF'
# AI README

This snapshot contains a deterministic source archive plus context guides.

Rules:
- Treat the archive in this snapshot as the source of truth.
- Prefer reading actual source files over inferring behaviour from logs.
- Avoid speculation: if something is not in the snapshot, say so explicitly.
- AI-generated code should be treated as medium-trust until verified.
- Stay within the FOCUS areas unless evidence requires otherwise.
EOF

  cat > "$snap_dir/SNAPSHOT_REPORT.md" <<EOF
# SNAPSHOT_REPORT

## Snapshot
- Timestamp (UTC): $(date -u +"%Y-%m-%dT%H:%M:%SZ")
- Repo: $(basename "$PROJECT_ROOT")
- Branch: $git_branch
- Commit: $git_sha
- Profile: ${PROFILE:-balanced}
- CI mode: $CI_MODE
- Dirty: $GIT_DIRTY (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED)

## Archive
- File: $archive_name
- Size: $(human_size "$archive_size") ($archive_size bytes)
- SHA256: $archive_sha
- Manifest: $(basename "$manifest_path" 2>/dev/null || echo "(none)")

## Logs
- packer log: pack-sources.log

## Next action
Open UPLOAD_INSTRUCTIONS.md for upload steps.
EOF

  {
    echo "# UPLOAD_INSTRUCTIONS"
    echo
    echo "Upload these files to: ChatGPT → Project → Project files (or Claude Project knowledge)."
    echo
    echo "- $archive_name"
    [[ -n "$manifest_path" ]] && echo "- $(basename "$manifest_path")"
    echo "- INTENT.md"
    echo "- FOCUS.md"
    echo "- AI_README.md"
    echo "- SNAPSHOT_REPORT.md"
    [[ -f "$snap_dir/CHANGELOG_SINCE.md" ]] && echo "- CHANGELOG_SINCE.md"
    [[ -f "$snap_dir/MANIFEST_DIFF.md"  ]] && echo "- MANIFEST_DIFF.md"
    echo
    echo "First message to the AI:"
    echo
    echo "> Project files contain a full deterministic snapshot + INTENT and FOCUS."
    echo "> Work strictly from those sources and prefer code over logs."
  } > "$snap_dir/UPLOAD_INSTRUCTIONS.md"

  if [[ -n "$SINCE_REF" ]] && git rev-parse "$SINCE_REF" >/dev/null 2>&1; then
    {
      echo "# CHANGELOG_SINCE"
      echo
      echo "From: $SINCE_REF"
      echo "To:   HEAD ($git_sha)"
      echo
      echo "## Diffstat"
      echo
      git diff --stat "$SINCE_REF"...HEAD
      echo
      echo "## Files changed"
      echo
      git -c core.quotePath=false diff --name-only "$SINCE_REF"...HEAD
    } > "$snap_dir/CHANGELOG_SINCE.md"
  fi

  if [[ -n "$PREV_MANIFEST" ]] && [[ -f "$PREV_MANIFEST" ]] && [[ -f "$manifest_path" ]]; then
    {
      echo "# MANIFEST_DIFF"
      echo
      echo "Prev: $PREV_MANIFEST"
      echo "Curr: $manifest_path"
      echo
      echo "## Unified diff"
      echo
      diff -u "$PREV_MANIFEST" "$manifest_path" || true
    } > "$snap_dir/MANIFEST_DIFF.md"
  fi

  local total_secs="${SNAP_TOTAL_SECS:-0}"
  cat > "$snap_dir/summary.json" <<EOF
{
  "snapshot_dir": "$snap_dir",
  "repo": "$(basename "$PROJECT_ROOT")",
  "branch": "$git_branch",
  "commit": "$git_sha",
  "profile": "${PROFILE:-balanced}",
  "ci_mode": $CI_MODE,
  "dirty": $GIT_DIRTY,
  "archive": {
    "path": "$archive_path",
    "file": "$archive_name",
    "bytes": $archive_size,
    "size_human": "$(human_size "$archive_size")",
    "sha256": "$archive_sha"
  },
  "manifest": {
    "path": "${manifest_path:-}"
  },
  "timing": {
    "total_seconds": $total_secs
  }
}
EOF

  log_ok "Snapshot files in $snap_dir"

  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
      echo "## pack-sources snapshot"
      echo
      echo "- Repo: \`$(basename "$PROJECT_ROOT")\`"
      echo "- Branch: \`$git_branch\`"
      echo "- Commit: \`$git_sha\`"
      echo "- Profile: \`${PROFILE:-balanced}\`"
      echo "- Archive: \`$archive_name\` ($(human_size "$archive_size"))"
      echo "- SHA256: \`$archive_sha\`"
      echo "- Snapshot dir: \`$snap_dir\`"
      echo
      echo "Open \`UPLOAD_INSTRUCTIONS.md\` in the snapshot folder."
    } >> "$GITHUB_STEP_SUMMARY"
  fi
}

create_artifact_bundle() {
  local snap_dir="$1" outdir="$2" label="$3"
  local bundle="${outdir}/snapshot-${label}.tar.gz"
  log "Creating CI artifact bundle..."
  ( cd "$outdir" && tar -czf "snapshot-${label}.tar.gz" "snapshot-${label}" ) \
    || { log_warn "Failed to create artifact bundle"; return 1; }
  log_ok "Bundle: $bundle ($(human_size "$(file_size "$bundle")"))"
  echo "$bundle"
}

# ─────────────────────────────────────────────────────────────────────────────
# HELP
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
pack-sources.sh — canonical Prismatic Platform source packer (v6)

USAGE:
  ./scripts/pack-sources.sh [OPTIONS]

PROFILES:
  --profile default    Balanced LLM source snapshot (alias for balanced).
  --profile core       Smallest reviewable snapshot: source + tests + configs.
  --profile claude     Source + tests + .claude + .aiad + docs.
  --profile chatgpt    ChatGPT-friendly zip, lean.
  --profile bugfix     Source + tests + recent git history.
  --profile infra      Scripts, CI, Docker, configs only.
  --profile product    Product-facing source + docs.
  --profile dd         Due diligence: source + docs + selected static.
  --profile promo      Static-site focus: sites/promo + priv/content + templates.
  --profile analyst    Broad analysis (everything except binaries/build).
  --profile full       Source-full minus build/deps/node_modules/binaries.
  --profile llm-max    Largest LLM-upload zip (<=512MB): full + lockfiles + generated + reports.
  --profile forensic   Almost everything (reports, vendor, static, generated).

CORE OPTIONS:
  --dry-run                Show what would be packed (no archive).
  --dry-run --json         Machine-readable JSON summary.
  --json                   JSON output.
  --estimate               Size/token estimate only.
  --output-dir DIR         Output directory (alias: --outdir).
  --format FMT             tar.gz (default), tar.zst, zip.
  --compress N             Compression level 1-9 (default: 6).
  --parallel N             Parallel compression jobs.
  --manifest               Write JSON manifest (default: on).
  --no-manifest            Skip manifest.
  --verify ARCHIVE         Audit an existing archive.
  --diff-manifest PATH     Compare current selection to a prior manifest.
  -v, --verbose            Verbose output.
  -q, --quiet              Minimal output.
  -h, --help               Show this help.
  --version                Show version.

INCREMENTAL:
  --since REF              Only files changed since REF (commit/branch/tag).
  --changed                Files changed vs HEAD~1.
  --recent-days N          Files changed in last N days.
  --app NAME               Single umbrella app.

GIT BUNDLE:
  --git                    Include separate git bundle.
  --no-git                 No git bundle (default).
  --depth N                Git bundle depth (default: 100).

CONTENT TOGGLES:
  --no-source --no-tests --no-docs --no-aiad --no-claude-context --no-session --no-infra
  --source --tests --docs --aiad --claude-context --session --infra
  (--no-source drops apps/*/lib sources, priv Elixir/EEx templates and app
   front-end JS/CSS; it is the default for --profile infra and --profile promo.)

LOW-SIGNAL TOGGLES (default OFF):
  --include-lockfiles      Include package-lock.json/yarn.lock/etc.
  --include-vendor         Include minified vendor JS/CSS, /vendor/.
  --include-generated      Include generated reports/dist/build.
  --include-static         Include priv/static rendered assets.
  --include-large-data     Include /data/*.{json,csv,sql,xml}.
  --include-reports        Include docs/reports/.

SIZE GUARDS:
  --max-file-mb N          Drop files larger than N MB (default: 10).
  --max-archive-mb N       Warn if archive exceeds N MB (default: 512).
  --warn-large-files N     Show top N largest files (default: 1).

CUSTOM PATTERNS (extended regex, applied after default filters):
  --include PATTERN        Re-add files matching PATTERN.
  --sweep                  Start from ALL git-known text files (tracked + untracked,
                           .gitignore honoured) instead of the curated allowlist.
  --llm-meta / --no-llm-meta
                           Add/skip the _meta/ layer (git history, churn, stats,
                           inventories) + root AI_README.md. On for llm-max.
  --exclude PATTERN        Drop files matching PATTERN.

VERIFICATION GATE:
  Every real archive is verified immediately after creation. If verification
  reports an error — sensitive files, _build/deps/node_modules leakage,
  compiled binaries, checksum or integrity failure — the findings are printed
  and the run FAILS; the archive and its manifest are deleted so they cannot be
  uploaded. Warnings never fail a run.
  --allow-verify-failure   Keep a failing archive and exit 0 anyway. Off by
                           default; recorded in the manifest as
                           options.allow_verify_failure.

SECRET HANDLING:
  Paths classified as secrets (.env in any separator style, *.env, .envrc,
  key material, credential/secret/service-account/tfvars files, dotfiles such
  as .netrc/.npmrc/.pgpass) are excluded and --include cannot re-add them.
  Environment TEMPLATES are the one deliberate exception and DO ship:
  .env[.<name>].{template,example,sample,dist}. Included files are also
  content-scanned for private-key headers and provider token shapes; so is the
  generated _meta/ layer, where matches are redacted in place and logged in
  _meta/secret-scan.txt.

DIRTY TREE:
  By default, real archive creation FAILS on a dirty working tree.
  Use --allow-dirty to override (manifest will record dirty=true with the
  porcelain status snapshot). --dry-run, --estimate, --verify do not check.

SNAPSHOT / CI / DX:
  --snapshot               Write full snapshot folder under .pack/.
  --ci                     CI mode: snapshot + artifact bundle, non-interactive.
  --name TAG               Append TAG to snapshot id.
  --intent TEXT            Custom INTENT.md body.
  --focus LIST             Comma-separated focus paths for FOCUS.md.
  --prev-manifest PATH     Diff against prior manifest, write MANIFEST_DIFF.md.
  --artifact-bundle        Create snapshot-*.tar.gz (default in --ci).
  --no-artifact-bundle     Skip artifact bundle.
  --keep-root-outputs      Don't move archive/manifest into snapshot dir.
  --allow-dirty            Allow dirty working tree.

LEGACY ALIASES (preserved for compatibility):
  --fast / --brutal        Quick lean pack (≈ profile core).
  --full                   Equivalent to --profile full.
  --upload                 DEPRECATED, no-op.
  --garden / --mycelial    DEPRECATED, no-op.
  --osint                  DEPRECATED, no-op.
  --split / --split-size   DEPRECATED, no-op.
  --with-tests/--with-docs/--with-scripts/--with-infra/--with-lean
                           Map to equivalent --include flags.
  --all                    Map to --profile analyst.
  --list                   Show archive contents after creation.
  --print-list             With --dry-run: print the final file selection, one per line.

EXAMPLES:
  ./scripts/pack-sources.sh                              # default
  ./scripts/pack-sources.sh --profile core               # smallest
  ./scripts/pack-sources.sh --dry-run --json | jq .      # preview
  ./scripts/pack-sources.sh --snapshot --name handoff    # snapshot
  ./scripts/pack-sources.sh --ci --since origin/main     # CI bundle
  ./scripts/pack-sources.sh --app prismatic_web          # single app
  ./scripts/pack-sources.sh --verify .pack/snapshot-*/*.tar.gz
EOF
  exit 0
}

# ─────────────────────────────────────────────────────────────────────────────
# ARGUMENT PARSING
# ─────────────────────────────────────────────────────────────────────────────

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        [[ -z "${2:-}" ]] && die "--profile requires argument"
        PROFILE="$2"; shift 2 ;;

      --output-dir|--outdir)
        [[ -z "${2:-}" ]] && die "--output-dir requires path"
        OUTPUT_DIR="$2"; OUTPUT_DIR_EXPLICIT=true; shift 2 ;;
      --format)
        [[ -z "${2:-}" ]] && die "--format requires argument"
        case "$2" in tar.gz|tar.zst|zip) FORMAT="$2" ;; *) die "Unknown format: $2" ;; esac
        mark_explicit FORMAT; shift 2 ;;
      --compress)
        [[ -z "${2:-}" || ! "$2" =~ ^[1-9]$ ]] && die "--compress requires a value 1-9"
        COMPRESSION_LEVEL="$2"; mark_explicit COMPRESSION_LEVEL; shift 2 ;;
      --parallel)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--parallel requires a positive integer"
        PARALLEL_JOBS="$2"; shift 2 ;;

      --dry-run)    DRY_RUN=true; shift ;;
      --print-list) PRINT_LIST=true; shift ;;
      --json)       JSON_OUTPUT=true; shift ;;
      --estimate)   ESTIMATE_ONLY=true; shift ;;
      --manifest)   GENERATE_MANIFEST=true;  shift ;;
      --no-manifest) GENERATE_MANIFEST=false; shift ;;
      --verbose|-v) VERBOSE=true; shift ;;
      --quiet|-q)   QUIET=true;  shift ;;
      --list)       LIST_ARCHIVE=true; shift ;;
      --version)    echo "pack-sources $VERSION"; exit 0 ;;
      -h|--help)    show_help ;;

      --verify)
        [[ -z "${2:-}" ]] && die "--verify requires archive path"
        VERIFY_ARCHIVE="$2"; shift 2 ;;
      --diff-manifest)
        [[ -z "${2:-}" ]] && die "--diff-manifest requires path"
        DIFF_MANIFEST="$2"; shift 2 ;;

      --since)
        [[ -z "${2:-}" ]] && die "--since requires a git ref"
        SINCE_REF="$2"; shift 2 ;;
      --changed)        CHANGED_MODE=true; shift ;;
      --recent-days)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--recent-days requires a number"
        RECENT_DAYS="$2"; shift 2 ;;
      --app)
        [[ -z "${2:-}" ]] && die "--app requires app name"
        TARGET_APP="$2"; shift 2 ;;

      --git)        INCLUDE_GIT=true; mark_explicit INCLUDE_GIT; shift ;;
      --no-git)     INCLUDE_GIT=false; mark_explicit INCLUDE_GIT; shift ;;
      --depth)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--depth requires a positive integer"
        GIT_DEPTH="$2"; mark_explicit GIT_DEPTH; shift 2 ;;

      --tests)               INCLUDE_TESTS=true;  mark_explicit INCLUDE_TESTS;  shift ;;
      --no-tests)            INCLUDE_TESTS=false; mark_explicit INCLUDE_TESTS;  shift ;;
      --docs)                INCLUDE_DOCS=true;   mark_explicit INCLUDE_DOCS;   shift ;;
      --no-docs)             INCLUDE_DOCS=false;  mark_explicit INCLUDE_DOCS;   shift ;;
      --aiad)                INCLUDE_AIAD=true;   mark_explicit INCLUDE_AIAD;   shift ;;
      --no-aiad)             INCLUDE_AIAD=false;  mark_explicit INCLUDE_AIAD;   shift ;;
      --claude-context)      INCLUDE_CLAUDE_CONTEXT=true;  mark_explicit INCLUDE_CLAUDE_CONTEXT; shift ;;
      --no-claude-context)   INCLUDE_CLAUDE_CONTEXT=false; mark_explicit INCLUDE_CLAUDE_CONTEXT; shift ;;
      --session)             INCLUDE_SESSION=true;  mark_explicit INCLUDE_SESSION; shift ;;
      --no-session)          INCLUDE_SESSION=false; mark_explicit INCLUDE_SESSION; shift ;;
      --infra)               INCLUDE_INFRA=true;  mark_explicit INCLUDE_INFRA; shift ;;
      --no-infra)            INCLUDE_INFRA=false; mark_explicit INCLUDE_INFRA; shift ;;
      --source)              INCLUDE_SOURCE=true;  mark_explicit INCLUDE_SOURCE; shift ;;
      --no-source)           INCLUDE_SOURCE=false; mark_explicit INCLUDE_SOURCE; shift ;;

      --include-lockfiles)   INCLUDE_LOCKFILES=true;  mark_explicit INCLUDE_LOCKFILES; shift ;;
      --include-vendor)      INCLUDE_VENDOR=true;     mark_explicit INCLUDE_VENDOR;    shift ;;
      --include-generated)   INCLUDE_GENERATED=true;  mark_explicit INCLUDE_GENERATED; shift ;;
      --include-static)      INCLUDE_STATIC=true;     mark_explicit INCLUDE_STATIC;    shift ;;
      --include-large-data)  INCLUDE_LARGE_DATA=true; mark_explicit INCLUDE_LARGE_DATA; shift ;;
      --include-reports)     INCLUDE_REPORTS=true;    mark_explicit INCLUDE_REPORTS;   shift ;;

      --max-file-mb)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--max-file-mb requires a number"
        MAX_FILE_MB="$2"; shift 2 ;;
      --max-archive-mb)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--max-archive-mb requires a number"
        MAX_ARCHIVE_MB="$2"; shift 2 ;;
      --warn-large-files)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--warn-large-files requires a number"
        WARN_LARGE_FILES="$2"; shift 2 ;;

      --include)
        [[ -z "${2:-}" ]] && die "--include requires a regex pattern"
        EXTRA_INCLUDE_PATTERNS+=("$2"); shift 2 ;;
      --sweep)
        SWEEP_MODE=true; shift ;;
      --llm-meta)
        LLM_META=true; shift ;;
      --no-llm-meta)
        LLM_META=false; shift ;;
      --exclude)
        [[ -z "${2:-}" ]] && die "--exclude requires a regex pattern"
        EXTRA_EXCLUDE_PATTERNS+=("$2"); shift 2 ;;

      --snapshot)             SNAPSHOT_MODE=true; shift ;;
      --ci)                   CI_MODE=true; SNAPSHOT_MODE=true; NON_INTERACTIVE=true; shift ;;
      --name)
        [[ -z "${2:-}" ]] && die "--name requires a tag"
        NAME_TAG="$2"; shift 2 ;;
      --intent)
        [[ -z "${2:-}" ]] && die "--intent requires text"
        INTENT_TEXT="$2"; shift 2 ;;
      --focus)
        [[ -z "${2:-}" ]] && die "--focus requires a value"
        FOCUS_LIST="$2"; shift 2 ;;
      --prev-manifest)
        [[ -z "${2:-}" ]] && die "--prev-manifest requires path"
        PREV_MANIFEST="$2"; shift 2 ;;
      --artifact-bundle)      ARTIFACT_BUNDLE=true;  shift ;;
      --no-artifact-bundle)   ARTIFACT_BUNDLE=false; shift ;;
      --keep-root-outputs)    KEEP_ROOT_OUTPUTS=true; shift ;;
      --allow-dirty)          ALLOW_DIRTY=true; shift ;;
      --allow-verify-failure) ALLOW_VERIFY_FAILURE=true; shift ;;
      --non-interactive)      NON_INTERACTIVE=true; shift ;;
      --debug)                VERBOSE=true; shift ;;

      # Legacy presets
      --fast|--brutal)
        [[ -z "$PROFILE" ]] && PROFILE="core"; shift ;;
      --full)
        [[ -z "$PROFILE" ]] && PROFILE="full"; shift ;;
      --llm)
        shift ;;

      --with-tests)    INCLUDE_TESTS=true;          mark_explicit INCLUDE_TESTS;   shift ;;
      --with-docs)     INCLUDE_DOCS=true;           mark_explicit INCLUDE_DOCS;    shift ;;
      --with-scripts)  INCLUDE_INFRA=true;          mark_explicit INCLUDE_INFRA;   shift ;;
      --with-infra)    INCLUDE_INFRA=true;          mark_explicit INCLUDE_INFRA;   shift ;;
      --with-lean)
        EXTRA_INCLUDE_PATTERNS+=('\.lean$'); shift ;;
      --all)
        [[ -z "$PROFILE" ]] && PROFILE="analyst"; shift ;;

      --upload)
        log_warn "--upload is deprecated. Use scripts/chatgpt-project-sync.sh."
        shift ;;
      --garden|--mycelial|--osint)
        log_warn "$1 is deprecated and ignored (legacy mycelial-evolved flag)."
        shift ;;
      --split)
        log_warn "--split is deprecated and ignored. Use --max-archive-mb instead."
        shift ;;
      --split-size)
        log_warn "--split-size is deprecated and ignored."
        shift 2 ;;
      --quality)
        log_warn "--quality is deprecated; quality data lives in .claude/quality-dna/."
        shift ;;

      *)
        die "Unknown option: $1. Use --help for usage." ;;
    esac
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────────────────────

main() {
  parse_args "$@"
  detect_compressors

  if [[ -n "$VERIFY_ARCHIVE" ]]; then
    verify_archive "$VERIFY_ARCHIVE"
    exit $?
  fi

  $JSON_OUTPUT && QUIET=true

  # Capture git dirty state once.
  GIT_STATUS_PORCELAIN=$(git status --porcelain 2>/dev/null || true)
  if [[ -n "$GIT_STATUS_PORCELAIN" ]]; then
    GIT_DIRTY=true
    GIT_DIRTY_CHANGED=$(printf '%s\n' "$GIT_STATUS_PORCELAIN" | grep -cE '^[ MADRCU]' || true)
    GIT_DIRTY_UNTRACKED=$(printf '%s\n' "$GIT_STATUS_PORCELAIN" | grep -cE '^\?\?' || true)
  fi

  # Apply profile (defaults), explicit flags already overrode in parse loop.
  if [[ -n "$PROFILE" ]]; then
    local _t="$INCLUDE_TESTS" _d="$INCLUDE_DOCS" _a="$INCLUDE_AIAD" _c="$INCLUDE_CLAUDE_CONTEXT"
    local _s="$INCLUDE_SESSION" _i="$INCLUDE_INFRA" _l="$INCLUDE_LOCKFILES" _v="$INCLUDE_VENDOR"
    local _src="$INCLUDE_SOURCE"
    local _g="$INCLUDE_GENERATED" _st="$INCLUDE_STATIC" _ld="$INCLUDE_LARGE_DATA" _r="$INCLUDE_REPORTS"
    local _git="$INCLUDE_GIT" _gd="$GIT_DEPTH" _f="$FORMAT" _cl="$COMPRESSION_LEVEL"

    apply_profile "$PROFILE"

    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_TESTS]:-}"           ]] && INCLUDE_TESTS="$_t"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_DOCS]:-}"            ]] && INCLUDE_DOCS="$_d"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_AIAD]:-}"            ]] && INCLUDE_AIAD="$_a"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_CLAUDE_CONTEXT]:-}"  ]] && INCLUDE_CLAUDE_CONTEXT="$_c"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_SESSION]:-}"         ]] && INCLUDE_SESSION="$_s"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_INFRA]:-}"           ]] && INCLUDE_INFRA="$_i"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_SOURCE]:-}"          ]] && INCLUDE_SOURCE="$_src"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_LOCKFILES]:-}"       ]] && INCLUDE_LOCKFILES="$_l"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_VENDOR]:-}"          ]] && INCLUDE_VENDOR="$_v"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_GENERATED]:-}"       ]] && INCLUDE_GENERATED="$_g"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_STATIC]:-}"          ]] && INCLUDE_STATIC="$_st"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_LARGE_DATA]:-}"      ]] && INCLUDE_LARGE_DATA="$_ld"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_REPORTS]:-}"         ]] && INCLUDE_REPORTS="$_r"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_GIT]:-}"             ]] && INCLUDE_GIT="$_git"
    [[ -n "${EXPLICIT_TOGGLES[GIT_DEPTH]:-}"               ]] && GIT_DEPTH="$_gd"
    [[ -n "${EXPLICIT_TOGGLES[FORMAT]:-}"                  ]] && FORMAT="$_f"
    [[ -n "${EXPLICIT_TOGGLES[COMPRESSION_LEVEL]:-}"       ]] && COMPRESSION_LEVEL="$_cl"
  fi

  if [[ -n "$TARGET_APP" ]] && [[ ! -d "apps/$TARGET_APP" ]]; then
    die "App not found: apps/$TARGET_APP"
  fi
  if [[ -n "$SINCE_REF" ]]; then
    git rev-parse "$SINCE_REF" >/dev/null 2>&1 || die "Invalid git ref: $SINCE_REF"
  fi

  # Snapshot mode → output goes under .pack/snapshot-*/ unless overridden.
  local snap_dir=""
  local snap_label=""
  if $SNAPSHOT_MODE; then
    snap_label="$TIMESTAMP"
    [[ -n "$NAME_TAG" ]] && snap_label="${snap_label}-${NAME_TAG}"
    if ! $OUTPUT_DIR_EXPLICIT; then
      OUTPUT_DIR=".pack"
    fi
    mkdir -p "$OUTPUT_DIR" || die "Cannot create $OUTPUT_DIR"
    snap_dir="${OUTPUT_DIR}/snapshot-${snap_label}"
    mkdir -p "$snap_dir" || die "Cannot create snapshot dir: $snap_dir"
  fi

  # Default fail-on-dirty for REAL archive creation (not dry-run/estimate/verify).
  if ! $DRY_RUN && ! $ESTIMATE_ONLY && [[ -z "$VERIFY_ARCHIVE" ]] \
     && $GIT_DIRTY && ! $ALLOW_DIRTY; then
    die "Working tree is dirty (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED). Commit/stash, or pass --allow-dirty."
  fi

  if $GIT_DIRTY && $ALLOW_DIRTY && ! $DRY_RUN && ! $JSON_OUTPUT; then
    log_warn "Working tree is dirty (--allow-dirty active). Manifest will record dirty=true."
  fi

  if [[ "$OUTPUT_DIR" != "." ]]; then
    mkdir -p "$OUTPUT_DIR" || die "Cannot create output dir: $OUTPUT_DIR"
  fi

  local mode_suffix=""
  [[ -n "$PROFILE"     ]] && mode_suffix="-${PROFILE}"
  [[ -n "$SINCE_REF"   ]] && mode_suffix="${mode_suffix}-incremental"
  $CHANGED_MODE         && mode_suffix="${mode_suffix}-changed"
  ((RECENT_DAYS > 0))   && mode_suffix="${mode_suffix}-recent${RECENT_DAYS}d"
  [[ -n "$TARGET_APP"  ]] && mode_suffix="${mode_suffix}-${TARGET_APP}"

  local archive_dir="$OUTPUT_DIR"
  $SNAPSHOT_MODE && archive_dir="$snap_dir"

  local output_file
  case "$FORMAT" in
    tar.gz)  output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.gz" ;;
    tar.zst) output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.zst" ;;
    zip)     output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.zip" ;;
    *)       die "Unknown format: $FORMAT" ;;
  esac

  if ! $JSON_OUTPUT; then
    local title="PACK-SOURCES v${VERSION}"
    [[ -n "$PROFILE" ]] && title+=" [$PROFILE]"
    $SNAPSHOT_MODE && title+=" [snapshot]"
    $CI_MODE && title+=" [ci]"
    header "$title"
  fi

  if ! $QUIET && ! $JSON_OUTPUT; then
    printf '%bConfiguration:%b\n' "$C_BOLD" "$C_RESET"
    printf '  Output:      %s\n' "$(basename "$output_file")"
    printf '  Format:      %s (level %s)\n' "$FORMAT" "$COMPRESSION_LEVEL"
    printf '  Parallel:    %s threads\n' "$PARALLEL_JOBS"
    [[ -n "$PROFILE" ]] && printf '  Profile:     %s\n' "$PROFILE"
    printf '  Git:         %s\n'    "$($INCLUDE_GIT && echo "bundle ($GIT_DEPTH commits)" || echo "no")"
    printf '  Source:      %s\n'    "$($INCLUDE_SOURCE && echo yes || echo no)"
    printf '  Tests:       %s\n'    "$($INCLUDE_TESTS && echo yes || echo no)"
    printf '  Docs:        %s\n'    "$($INCLUDE_DOCS && echo yes || echo no)"
    printf '  AIAD:        %s\n'    "$($INCLUDE_AIAD && echo yes || echo no)"
    printf '  Claude ctx:  %s\n'    "$($INCLUDE_CLAUDE_CONTEXT && echo yes || echo no)"
    printf '  Session:     %s\n'    "$($INCLUDE_SESSION && echo yes || echo no)"
    printf '  Infra:       %s\n'    "$($INCLUDE_INFRA && echo yes || echo no)"
    printf '  Lockfiles:   %s\n'    "$($INCLUDE_LOCKFILES && echo yes || echo no)"
    printf '  Vendor:      %s\n'    "$($INCLUDE_VENDOR && echo yes || echo no)"
    printf '  Generated:   %s\n'    "$($INCLUDE_GENERATED && echo yes || echo no)"
    printf '  Static:      %s\n'    "$($INCLUDE_STATIC && echo yes || echo no)"
    printf '  Reports:     %s\n'    "$($INCLUDE_REPORTS && echo yes || echo no)"
    printf '  Max file:    %s MB\n' "$MAX_FILE_MB"
    printf '  Dirty:       %s\n'    "$($GIT_DIRTY && echo "yes (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED)" || echo no)"
    [[ -n "$SINCE_REF"   ]] && printf '  Since:       %s\n' "$SINCE_REF"
    $CHANGED_MODE         && printf '  Changed:     vs HEAD~1\n'
    ((RECENT_DAYS > 0))   && printf '  Recent:      %s days\n' "$RECENT_DAYS"
    [[ -n "$TARGET_APP"  ]] && printf '  App:         %s\n' "$TARGET_APP"
    $SNAPSHOT_MODE        && printf '  Snapshot:    %s\n' "$snap_dir"
    echo ""
  fi

  TEMP_DIR=$(mktemp -d)
  trap 'rm -rf "${TEMP_DIR:-/dev/null/nonexistent}"' EXIT INT TERM
  local temp_dir="$TEMP_DIR"
  local file_list="$temp_dir/files.txt"

  local start_time end_time duration
  start_time=$(date +%s)
  generate_file_list "$file_list"

  if [[ -n "$DIFF_MANIFEST" ]]; then
    diff_against_manifest "$file_list" "$DIFF_MANIFEST"
  fi

  if $DRY_RUN; then
    dry_run_report "$file_list" "$temp_dir"
    # --print-list: emit the final (post-filter) selection, one path per line,
    # so tests and callers can assert on exact membership without building.
    $PRINT_LIST && cat "$file_list"
    exit 0
  fi

  if $ESTIMATE_ONLY; then
    if ! $JSON_OUTPUT; then header "Size Estimation"; fi
    local size_cache="$temp_dir/sizes.txt"
    git -c core.quotePath=false ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
    local total_bytes
    total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
      "$size_cache" "$file_list")
    local file_count
    file_count=$(wc -l < "$file_list" | tr -d ' ')
    if $JSON_OUTPUT; then
      printf '{"uncompressed_bytes":%d,"estimated_compressed_bytes":%d,"file_count":%d,"tokens":%d}\n' \
        "$total_bytes" "$((total_bytes*30/100))" "$file_count" "$((total_bytes/4))"
    else
      printf "  Files:        %d\n" "$file_count"
      printf "  Uncompressed: %s\n" "$(human_size "$total_bytes")"
      printf "  Estimated:    %s (30%% est.)\n" "$(human_size $((total_bytes*30/100)))"
      printf "  Tokens:       ~%dK\n" "$((total_bytes/4/1000))"
    fi
    exit 0
  fi

  header "Creating Archive"
  ARCHIVER_LOG="$temp_dir/archiver-stderr.log"
  : > "$ARCHIVER_LOG"
  case "$FORMAT" in
    tar.gz)  create_tar_gz "$file_list" "$output_file" ;;
    tar.zst) create_tar_zst "$file_list" "$output_file" ;;
    zip)     create_zip "$file_list" "$output_file" ;;
  esac
  report_archiver_diagnostics

  if $LLM_META; then
    local meta_root="$temp_dir/llm-meta"
    mkdir -p "$meta_root"
    generate_llm_meta "$meta_root" "$file_list"
    apply_meta_secret_scan "$meta_root"
    append_to_archive "$output_file" "$meta_root" "_meta" "AI_README.md"
  fi

  local bundle_file=""
  if $INCLUDE_GIT; then
    bundle_file=$(create_git_bundle "${output_file%.*}")
  fi

  end_time=$(date +%s)
  duration=$((end_time - start_time))
  local size
  size=$(file_size "$output_file")

  local manifest_path=""
  if $GENERATE_MANIFEST; then
    generate_manifest "$output_file" "$file_list" "$duration" "$temp_dir"
    manifest_path="${output_file}.manifest.json"
  fi

  # Auto-verification is a gate. Discarding verify_archive's stdout AND stderr
  # and downgrading its verdict to a warning that named nothing is how an
  # archive containing a secret shipped with exit 0. Surface the findings and
  # fail closed: the artifact is removed unless the operator explicitly opted
  # out with --allow-verify-failure.
  if $GENERATE_MANIFEST; then
    log "Auto-verifying archive..."
    local verify_log="$temp_dir/auto-verify.log" verify_rc=0
    verify_archive "$output_file" > "$verify_log" 2>&1 || verify_rc=$?
    if ((verify_rc == 0)); then
      log_ok "Auto-verification passed"
      $VERBOSE && cat "$verify_log" || true
    else
      log_err "Auto-verification FAILED — findings follow:"
      cat "$verify_log" >&2
      if $ALLOW_VERIFY_FAILURE; then
        log_warn "--allow-verify-failure is set: keeping $(basename "$output_file") despite the findings above."
        log_warn "The manifest records options.allow_verify_failure=true."
      else
        rm -f "$output_file" "${output_file}.manifest.json"
        die "Auto-verification failed; archive and manifest deleted so they cannot be shipped. Fix the findings above, or re-run with --allow-verify-failure to keep the artifact."
      fi
    fi
  fi

  local bundle_path=""
  if $SNAPSHOT_MODE; then
    SNAP_TOTAL_SECS="$duration"
    write_snapshot_files "$snap_dir" "$output_file" "$manifest_path"
    if $ARTIFACT_BUNDLE && $CI_MODE; then
      bundle_path=$(create_artifact_bundle "$snap_dir" "$OUTPUT_DIR" "$snap_label")
    fi
  fi

  header "Complete"
  printf '%bResult:%b\n' "$C_BOLD" "$C_RESET"
  printf '  Archive:  %s\n' "$(basename "$output_file")"
  printf '  Size:     %s\n' "$(human_size "$size")"
  printf '  Files:    %s\n' "$(wc -l < "$file_list" | tr -d ' ')"
  printf '  Time:     %ss\n' "$duration"
  printf '  SHA256:   %s...\n' "$(sha256 "$output_file" | head -c 16)"
  [[ -n "$bundle_file" ]] && printf '  GitBundle: %s\n' "$(basename "$bundle_file")"
  [[ -n "$bundle_path" ]] && printf '  CI Bundle: %s\n' "$(basename "$bundle_path")"
  $SNAPSHOT_MODE && printf '  Snapshot: %s\n' "$snap_dir"
  $GIT_DIRTY && printf '  Dirty:    yes (manifest records dirty=true)\n'

  local size_mb=$((size / 1024 / 1024))
  if ((size_mb > MAX_ARCHIVE_MB)); then
    log_warn "Archive exceeds ${MAX_ARCHIVE_MB}MB (got ${size_mb}MB)"
  fi

  if $LIST_ARCHIVE; then
    header "Archive Contents (first 100)"
    case "$FORMAT" in
      tar.gz)  tar -tzf "$output_file" 2>/dev/null | head -100 ;;
      tar.zst) zstd -d -c "$output_file" 2>/dev/null | tar -t | head -100 ;;
      zip)     unzip -Z1 "$output_file" 2>/dev/null | head -100 ;;
    esac
  fi

  if $JSON_OUTPUT && ! $SNAPSHOT_MODE; then
    printf '{"archive":"%s","size_bytes":%d,"file_count":%s,"manifest":"%s","duration_seconds":%d,"dirty":%s}\n' \
      "$output_file" "$size" "$(wc -l < "$file_list" | tr -d ' ')" "$manifest_path" "$duration" "$GIT_DIRTY"
  fi
}

main "$@"
