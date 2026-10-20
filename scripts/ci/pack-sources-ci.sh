#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 📦 pack-sources.sh - CI/CD Integration Script
# ═══════════════════════════════════════════════════════════════════════════════
#
# Usage in CI pipelines:
#   ./scripts/ci/pack-sources-ci.sh [test|build|validate|all]
#
# Environment variables:
#   PACK_SOURCES_OUTPUT_DIR  - Output directory (default: ./artifacts)
#   PACK_SOURCES_MODE        - Archive mode: fast|full (default: fast)
#   PACK_SOURCES_MANIFEST    - Generate manifest: true|false (default: true)
#   CI                       - Set to 'true' in CI environments
#
# ═══════════════════════════════════════════════════════════════════════════════
set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$PROJECT_ROOT"

OUTPUT_DIR="${PACK_SOURCES_OUTPUT_DIR:-./artifacts}"
MODE="${PACK_SOURCES_MODE:-fast}"
MANIFEST="${PACK_SOURCES_MANIFEST:-true}"
CI="${CI:-false}"

# Colors (disabled in CI for clean logs)
if [[ "$CI" == "true" ]]; then
  RED='' GREEN='' YELLOW='' BLUE='' NC=''
else
  RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' BLUE='\033[0;34m' NC='\033[0m'
fi

log() { echo -e "${BLUE}[pack-sources-ci]${NC} $1"; }
log_success() { echo -e "${GREEN}[pack-sources-ci]${NC} $1"; }
log_error() { echo -e "${RED}[pack-sources-ci]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[pack-sources-ci]${NC} $1"; }

# ═══════════════════════════════════════════════════════════════════════════════
# COMMANDS
# ═══════════════════════════════════════════════════════════════════════════════

cmd_test() {
  log "Running test suite..."

  if ./scripts/test-pack-sources.sh; then
    log_success "All tests passed"
    return 0
  else
    log_error "Tests failed"
    return 1
  fi
}

cmd_build() {
  log "Building archive (mode: $MODE)..."

  mkdir -p "$OUTPUT_DIR"

  local args=("--output-dir" "$OUTPUT_DIR")

  case "$MODE" in
    fast)
      args+=("--fast")
      ;;
    full)
      args+=("--full")
      ;;
    *)
      log_error "Unknown mode: $MODE"
      return 1
      ;;
  esac

  if [[ "$MANIFEST" == "true" ]]; then
    args+=("--manifest")
  fi

  if ./scripts/pack-sources.sh "${args[@]}"; then
    log_success "Archive built successfully"

    # Show results
    log "Archive files:"
    ls -lh "$OUTPUT_DIR"/*.zip 2>/dev/null || true
    ls -lh "$OUTPUT_DIR"/*.manifest.json 2>/dev/null || true

    return 0
  else
    log_error "Build failed"
    return 1
  fi
}

cmd_validate() {
  log "Validating archive..."

  local archive
  # ls exits non-zero when the glob matches nothing; under `set -e` + pipefail
  # a bare assignment aborted `pack-sources-ci.sh validate` silently, so the
  # "No archive found" branch below was unreachable (GitLab #2109).
  archive=$(ls -t "$OUTPUT_DIR"/*.zip 2>/dev/null | head -1) || archive=""

  if [[ -z "$archive" ]]; then
    log_error "No archive found in $OUTPUT_DIR"
    return 1
  fi

  log "Validating: $(basename "$archive")"

  # Check zip integrity
  if ! unzip -t "$archive" >/dev/null 2>&1; then
    log_error "Archive integrity check failed"
    return 1
  fi
  log_success "Archive integrity: OK"

  # Check size limit
  local size_mb
  size_mb=$(( $(stat -f%z "$archive" 2>/dev/null || stat -c%s "$archive" 2>/dev/null) / 1024 / 1024 ))

  if [[ $size_mb -gt 512 ]]; then
    log_warn "Archive exceeds 512MB limit: ${size_mb}MB"
  else
    log_success "Archive size: ${size_mb}MB (within 512MB limit)"
  fi

  # Validate manifest if exists
  local manifest="${archive%.zip}.manifest.json"
  if [[ -f "$manifest" ]]; then
    if command -v jq &>/dev/null; then
      if jq . "$manifest" >/dev/null 2>&1; then
        log_success "Manifest JSON: valid"

        # Check manifest version
        local version
        version=$(jq -r '.version' "$manifest")
        log "Manifest version: $version"
      else
        log_error "Manifest JSON: invalid"
        return 1
      fi
    else
      log_warn "jq not available, skipping JSON validation"
    fi
  fi

  # Check essential files (disable pipefail for grep in subshell)
  local essential_files=("CLAUDE.md" "mix.exs" "config/")

  for file in "${essential_files[@]}"; do
    if ( set +o pipefail; unzip -l "$archive" 2>/dev/null | grep -Fq "$file" ); then
      log_success "Contains: $file"
    else
      log_error "Missing essential file: $file"
      return 1
    fi
  done

  log_success "Validation complete"
  return 0
}

cmd_all() {
  log "Running full CI pipeline..."

  cmd_test || return 1
  cmd_build || return 1
  cmd_validate || return 1

  log_success "CI pipeline complete"
}

cmd_help() {
  cat <<EOF
pack-sources-ci.sh - CI/CD Integration for pack-sources.sh

Usage:
  ./scripts/ci/pack-sources-ci.sh [command]

Commands:
  test      Run test suite (74 tests)
  build     Build archive with configured options
  validate  Validate archive integrity and contents
  all       Run full pipeline: test -> build -> validate
  help      Show this help

Environment Variables:
  PACK_SOURCES_OUTPUT_DIR  Output directory (default: ./artifacts)
  PACK_SOURCES_MODE        Archive mode: fast|full (default: fast)
  PACK_SOURCES_MANIFEST    Generate manifest: true|false (default: true)
  CI                       Set to 'true' for CI-friendly output

Examples:
  # Run tests only
  ./scripts/ci/pack-sources-ci.sh test

  # Build fast archive
  PACK_SOURCES_MODE=fast ./scripts/ci/pack-sources-ci.sh build

  # Full pipeline with custom output
  PACK_SOURCES_OUTPUT_DIR=./dist ./scripts/ci/pack-sources-ci.sh all

GitLab CI Example:
  pack-sources:
    stage: build
    script:
      - ./scripts/ci/pack-sources-ci.sh all
    artifacts:
      paths:
        - artifacts/*.zip
        - artifacts/*.manifest.json
EOF
}

# ═══════════════════════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════════════════════

main() {
  local command="${1:-all}"

  case "$command" in
    test)     cmd_test ;;
    build)    cmd_build ;;
    validate) cmd_validate ;;
    all)      cmd_all ;;
    help|-h|--help) cmd_help ;;
    *)
      log_error "Unknown command: $command"
      cmd_help
      exit 1
      ;;
  esac
}

main "$@"
