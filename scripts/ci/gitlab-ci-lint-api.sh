#!/usr/bin/env bash
# =============================================================================
# scripts/ci/gitlab-ci-lint-api.sh — GitLab CI YAML Lint via API
# =============================================================================
#
# Validates .gitlab-ci.yml against GitLab's own CI lint engine via API.
# Performs server-side validation without local YAML parser, ensuring
# compatibility with production GitLab version.
#
# Features:
#   - Lints .gitlab-ci.yml via GitLab API v4
#   - Expands includes (--include-merged-yaml) → .local-ci/artifacts/.gitlab-ci.merged.yml
#   - Optional dry-run (--dry-run) to preview without changes
#   - Exports lint result to .local-ci/artifacts/gitlab-ci-lint.json
#
# Exit codes:
#   0 — YAML valid, no syntax errors
#   1 — YAML syntax error or API failure
#   2 — Missing dependencies (curl, jq) or invalid configuration
#
# Environment variables:
#   GITLAB_TOKEN        GitLab personal/project token (required)
#   GITLAB_HOST         GitLab instance hostname (default: gitlab.com)
#   GITLAB_PROJECT_ID   Project ID (default: inferred from git remote)
#   VERBOSE             Set to 1 for detailed output
#
# Usage:
#   # Basic (GitLab.com public project)
#   export GITLAB_TOKEN="glpat-xxxx"
#   ./scripts/ci/gitlab-ci-lint-api.sh
#
#   # Self-hosted GitLab
#   export GITLAB_HOST="gitlab.internal.company"
#   export GITLAB_TOKEN="glpat-xxxx"
#   ./scripts/ci/gitlab-ci-lint-api.sh
#
#   # Dry-run (no API call)
#   ./scripts/ci/gitlab-ci-lint-api.sh --dry-run
#
# WHY: Server-side validation catches GitLab-specific syntax issues
# (e.g., runner tags, permissions) that local parsers miss.
# =============================================================================

set -euo pipefail

# ==============================================================================
# Configuration & State
# ==============================================================================

readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# ANSI colors
# WHY: ANSI-C quoting ($'...') interprets the ESC escape at definition time so
# printf '%s' emits a real ESC byte instead of the literal characters \033.
readonly RED=$'\033[0;31m'
readonly GREEN=$'\033[0;32m'
readonly YELLOW=$'\033[1;33m'
readonly BLUE=$'\033[0;34m'
readonly NC=$'\033[0m'

# Configuration from environment or defaults
GITLAB_HOST="${GITLAB_HOST:-gitlab.com}"
GITLAB_TOKEN="${GITLAB_TOKEN:-}"
GITLAB_PROJECT_ID="${GITLAB_PROJECT_ID:-}"
VERBOSE="${VERBOSE:-0}"
DRY_RUN=0

# Output paths
readonly ARTIFACTS_DIR=".local-ci/artifacts"
readonly LINT_RESULT="$ARTIFACTS_DIR/gitlab-ci-lint.json"
readonly MERGED_YAML="$ARTIFACTS_DIR/.gitlab-ci.merged.yml"

# ==============================================================================
# Helper Functions
# ==============================================================================

log_error() {
  printf '%s[ERROR]%s %s\n' "$RED" "$NC" "$1" >&2
}

log_warn() {
  printf '%s[WARN]%s %s\n' "$YELLOW" "$NC" "$1" >&2
}

log_info() {
  printf '%s[INFO]%s %s\n' "$BLUE" "$NC" "$1"
}

log_pass() {
  printf '%s[PASS]%s %s\n' "$GREEN" "$NC" "$1"
}

log_verbose() {
  if [ "$VERBOSE" = "1" ]; then
    printf '%s[VERBOSE]%s %s\n' "$BLUE" "$NC" "$1"
  fi
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

# ==============================================================================
# Parse Arguments
# ==============================================================================

parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --dry-run)
        DRY_RUN=1
        ;;
      --verbose)
        VERBOSE=1
        ;;
      *)
        log_error "Unknown option: $1"
        usage
        exit 2
        ;;
    esac
    shift
  done
}

usage() {
  cat <<EOF
Usage: $SCRIPT_NAME [OPTIONS]

Options:
  --dry-run         Show what would be done without API call
  --verbose         Detailed output

Environment:
  GITLAB_TOKEN      GitLab personal/project token (required)
  GITLAB_HOST       GitLab instance (default: gitlab.com)
  GITLAB_PROJECT_ID Project ID (auto-inferred if not set)

Examples:
  export GITLAB_TOKEN="glpat-xxxx"
  $SCRIPT_NAME

  $SCRIPT_NAME --dry-run --verbose
EOF
}

# ==============================================================================
# Dependency Checks
# ==============================================================================

check_dependencies() {
  log_info "Checking dependencies..."

  if ! command_exists curl; then
    log_error "curl not found; install curl to use GitLab API"
    exit 2
  fi
  log_verbose "curl available"

  # WHY: jq is REQUIRED, not optional. It is the only safe way to JSON-encode
  # arbitrary .gitlab-ci.yml content for the request payload and to reliably
  # parse the response. The previous "basic" string fallbacks were incorrect
  # (they still shelled out to jq, and grep-based parsing produced false results).
  if ! command_exists jq; then
    log_error "jq not found; jq is required for safe JSON encoding/parsing"
    log_info "Install jq: brew install jq (macOS) / apt-get install jq (Linux)"
    exit 2
  fi
  log_verbose "jq available"

  if [ ! -f "$REPO_ROOT/.gitlab-ci.yml" ]; then
    log_error ".gitlab-ci.yml not found in repository root"
    exit 2
  fi
  log_verbose ".gitlab-ci.yml found"
}

# ==============================================================================
# Configuration Validation
# ==============================================================================

validate_config() {
  log_info "Validating configuration..."

  # GITLAB_TOKEN is required (NEVER printed in logs)
  if [ -z "$GITLAB_TOKEN" ]; then
    log_error "GITLAB_TOKEN environment variable not set"
    log_info "Set via: export GITLAB_TOKEN='glpat-xxxx'"
    exit 2
  fi
  log_verbose "GITLAB_TOKEN set (length: ${#GITLAB_TOKEN})"

  # Infer GITLAB_PROJECT_ID from git remote if not provided
  if [ -z "$GITLAB_PROJECT_ID" ]; then
    log_verbose "GITLAB_PROJECT_ID not set; inferring from git remote..."

    # WHY: GitLab API v4 accepts either a numeric project ID or the URL-encoded
    # "namespace/path" (e.g. korczis%2Fprismatic-platform). The previous sed only
    # captured the bare project name (no namespace, not encoded), which yields a
    # 404 on every API call. Here we extract the full namespace/path from both
    # SSH (git@host:ns/proj.git) and HTTPS (https://host/ns/proj.git) remotes,
    # strip the .git suffix, then URL-encode the slash separators.
    local remote_url ns_path
    # `git config --get` exits 1 when the key is unset; under `set -e` a bare
    # assignment aborted with exit 1 and no message, so this branch (exit 2
    # with a remedy) was unreachable (GitLab #2109).
    if ! remote_url=$(git -C "$REPO_ROOT" config --get remote.origin.url 2>/dev/null) \
      || [ -z "$remote_url" ]; then
      log_error "Could not read git remote origin URL"
      log_info "Set manually: export GITLAB_PROJECT_ID=12345 (or namespace%2Fpath)"
      exit 2
    fi

    ns_path="${remote_url%.git}"
    case "$ns_path" in
      *://*) ns_path="${ns_path#*://}"; ns_path="${ns_path#*/}" ;; # HTTPS: drop scheme + host
      *@*:*) ns_path="${ns_path#*:}" ;;                            # SSH: drop user@host:
      *:*) ns_path="${ns_path#*:}" ;;                              # scp-like without user@
    esac

    if [ -z "$ns_path" ] || [ "$ns_path" = "$remote_url" ]; then
      log_error "Could not infer namespace/path from git remote: $remote_url"
      log_info "Set manually: export GITLAB_PROJECT_ID=12345 (or namespace%2Fpath)"
      exit 2
    fi

    # URL-encode the path separators for the GitLab API v4 :id parameter.
    GITLAB_PROJECT_ID="${ns_path//\//%2F}"
  fi

  log_info "Configuration valid (HOST=$GITLAB_HOST, PROJECT_ID=$GITLAB_PROJECT_ID)"
}

# ==============================================================================
# Prepare Artifacts Directory
# ==============================================================================

prepare_artifacts() {
  if [ ! -d "$ARTIFACTS_DIR" ]; then
    mkdir -p "$ARTIFACTS_DIR"
    log_verbose "Created artifacts directory: $ARTIFACTS_DIR"
  fi
}

# ==============================================================================
# Perform GitLab API Lint
# ==============================================================================

lint_via_api() {
  log_info "Linting via GitLab API..."

  if [ "$DRY_RUN" = "1" ]; then
    log_warn "[DRY RUN] Would POST to: https://$GITLAB_HOST/api/v4/projects/$GITLAB_PROJECT_ID/ci/lint"
    log_warn "[DRY RUN] Skipping actual API call"
    return 0
  fi

  # Build API URL
  # WHY: We construct the full API endpoint from components to handle
  # both GitLab.com and self-hosted instances with different hostnames.
  local api_url="https://$GITLAB_HOST/api/v4/projects/$GITLAB_PROJECT_ID/ci/lint"

  # Read .gitlab-ci.yml content
  local yaml_content
  yaml_content=$(cat "$REPO_ROOT/.gitlab-ci.yml")

  # Build JSON payload. jq is guaranteed present (validate_config exits otherwise),
  # so encode the YAML safely without a fragile string fallback.
  local payload
  payload=$(jq -n --arg yaml "$yaml_content" \
    '{dry_run: false, include_merged_yaml: true, yaml: $yaml}')

  # Call GitLab API (capture HTTP code separately)
  # WHY: We split the curl call into status + output to detect API errors
  # (e.g., 401 Unauthorized, 404 Not Found) separately from parsing errors.
  local http_code
  local response

  log_verbose "POST $api_url with include_merged_yaml=true"

  # WHY: write the response (which may echo back config internals and is fetched
  # with a PRIVATE-TOKEN) to a private temp file (mode 600 via mktemp), not a
  # predictable world-readable /tmp path. Avoids info leak + TOCTOU on shared hosts.
  local response_file
  response_file=$(mktemp "${TMPDIR:-/tmp}/gitlab-ci-lint-response.XXXXXX")
  # shellcheck disable=SC2064
  trap 'rm -f "$response_file"' RETURN

  http_code=$(curl -s -w '%{http_code}' -X POST "$api_url" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
    -H "Content-Type: application/json" \
    -d "$payload" \
    -o "$response_file")

  response=$(cat "$response_file")

  # Validate HTTP response
  if [ "$http_code" != "200" ]; then
    log_error "GitLab API error (HTTP $http_code)"

    # Parse error message (jq guaranteed present)
    local error_msg
    error_msg=$(echo "$response" | jq -r '.message // .error // .' 2>/dev/null || echo "Unknown error")

    log_error "API response: $error_msg"

    if [ "$http_code" = "401" ]; then
      log_error "Authentication failed; check GITLAB_TOKEN"
    elif [ "$http_code" = "404" ]; then
      log_error "Project not found; check GITLAB_PROJECT_ID"
    fi

    exit 1
  fi

  # Save response for later inspection
  echo "$response" > "$LINT_RESULT"
  log_pass "Lint result saved to: $LINT_RESULT"

  # Parse lint result
  parse_lint_result "$response"
}

# ==============================================================================
# Parse Lint Result
# ==============================================================================

parse_lint_result() {
  local response="$1"

  log_info "Parsing lint result..."

  # Extract valid flag (jq guaranteed present)
  local is_valid
  is_valid=$(echo "$response" | jq -r '.valid // false')

  if [ "$is_valid" != "true" ]; then
    log_error "YAML validation FAILED"

    # Extract error details
    local errors
    errors=$(echo "$response" | jq -r '.errors[]? // empty' 2>/dev/null)
    if [ -n "$errors" ]; then
      log_error "Errors:"
      echo "$errors" | sed 's/^/  /'
    fi

    local warnings
    warnings=$(echo "$response" | jq -r '.warnings[]? // empty' 2>/dev/null)
    if [ -n "$warnings" ]; then
      log_warn "Warnings:"
      echo "$warnings" | sed 's/^/  /'
    fi

    return 1
  fi

  log_pass "YAML syntax valid"

  # Extract merged YAML if available
  local merged_yaml
  merged_yaml=$(echo "$response" | jq -r '.merged_yaml // empty' 2>/dev/null)
  if [ -n "$merged_yaml" ]; then
    echo "$merged_yaml" > "$MERGED_YAML"
    log_pass "Merged YAML exported to: $MERGED_YAML"
  fi

  return 0
}

# ==============================================================================
# Main Execution
# ==============================================================================

main() {
  log_info "GitLab CI Lint API ($(date '+%Y-%m-%d %H:%M:%S'))"
  echo ""

  parse_args "$@"
  check_dependencies
  validate_config
  prepare_artifacts

  if lint_via_api; then
    echo ""
    echo "=========================================="
    echo "✅ CI/CD YAML validation PASSED"
    echo "=========================================="
    return 0
  else
    echo ""
    echo "=========================================="
    echo "❌ CI/CD YAML validation FAILED"
    echo "=========================================="
    return 1
  fi
}

trap 'log_error "Script interrupted"; exit 1' INT TERM

main "$@"
