#!/usr/bin/env bash
# AIAD prompt artifact renderer.
#
# Contract: docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md
# Discovery/resolution shared with list/validate via scripts/lib/aiad-prompt-lib.sh.
#
# Safety properties (tested in test/scripts/test-aiad-prompt-tools.sh):
#   - templates resolve ONLY inside the canonical root: absolute paths, ../
#     traversal, nested paths, symlinks, directories and non-artifacts are
#     rejected before any read
#   - --help / --version / error paths are strictly read-only (no directory
#     creation, no cache, no output files)
#   - substitution covers exactly the ADR-025 §5 grammar; single braces and
#     Handlebars control tokens pass through untouched; no eval, no template
#     code execution
#   - output is deterministic (no timestamps in the rendered result)
#   - --output refuses traversal ('..' components), refuses to overwrite
#     without --force, and writes via temp file + atomic rename

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/aiad-prompt-lib.sh
source "${SCRIPT_DIR}/lib/aiad-prompt-lib.sh"

VERSION="2.0.0"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TEMPLATE=""
ROUTE=""
GOAL=""
MODE="prompt-only"
QUALITY_LEVEL="production"
VENDOR="auto"
STRICT=false
SIMPLIFY=false
VERBOSE=false
OUTPUT_FILE=""
FORCE=false
VARS=()

show_help() {
  cat << EOF
AIAD Prompt Artifact Renderer v${VERSION}

USAGE:
    $0 <artifact> [options]

ARGUMENTS:
    artifact                    Artifact id (route-align) or filename
                                (route-align.prompt.md). Discover artifacts with
                                scripts/aiad-prompt-list.sh.

CORE OPTIONS:
    --route=ROUTE               Target route (required when the template uses {{route}})
    --goal=GOAL                 Analysis goal (required when the template uses {{goal}})
    --mode=MODE                 prompt-only|implementation|validation [default: prompt-only]
    --quality=LEVEL             development|staging|production [default: production]
    --vendor=VENDOR             claude|chatgpt|openrouter|ollama|auto [default: auto]
    --vars="key=value,..."      Additional template variables

TEMPLATE-SPECIFIC SHORTCUTS (equivalent to --vars entries):
    --bug-description= --error-symptoms= --severity=
    --primary-pattern= --style-guide= --consistency-scope=
    --duplication-threshold= --extraction-scope= --reuse-pressure=
    --api-version= --contract-format= --validation-level=
    --target-architecture= --migration-strategy= --risk-tolerance=

FLAGS:
    --strict                    Fail (exit 1) if any {{variable}} remains unsubstituted
    --simplify                  Simplify output for local models (with --vendor=ollama)
    --verbose                   Verbose stderr logging
    --output=FILE               Write to FILE instead of stdout (no overwrite without --force)
    --force                     Allow --output to overwrite an existing file
    --version                   Print version and exit
    --help, -h                  Show this help

EXAMPLES:
    $0 route-align --route="/admin/users/:id/edit" --goal="align with CRUD pattern"
    $0 bug-fix --route="/api/v1/reports" --goal="fix 500" --bug-description="500 on large datasets"
    $0 full-repo-doctrine-enforcement-mission        # mission prompt, no variables required

EXIT CODES:
    0 rendered · 1 rendering/validation failure · 2 usage error (bad artifact, bad option)
EOF
}

log_info() { [[ "${VERBOSE}" == "true" ]] && echo -e "${BLUE}[INFO]${NC} $*" >&2 || true; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*" >&2; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_success() { [[ "${VERBOSE}" == "true" ]] && echo -e "${GREEN}[OK]${NC} $*" >&2 || true; }

parse_args() {
  # --help/--version anywhere win before anything else and have no side effects.
  local arg
  for arg in "$@"; do
    case "${arg}" in
      --help|-h) show_help; exit 0 ;;
      --version) echo "aiad-prompt-render ${VERSION}"; exit 0 ;;
    esac
  done

  if [[ $# -eq 0 ]]; then
    show_help
    exit 2
  fi

  while [[ $# -gt 0 ]]; do
    case $1 in
      --route=*) ROUTE="${1#*=}" ;;
      --goal=*) GOAL="${1#*=}" ;;
      --mode=*) MODE="${1#*=}" ;;
      --quality=*) QUALITY_LEVEL="${1#*=}" ;;
      --vendor=*) VENDOR="${1#*=}" ;;
      --vars=*)
        local VARS_ARRAY
        IFS=',' read -ra VARS_ARRAY <<< "${1#*=}"
        VARS+=("${VARS_ARRAY[@]}")
        ;;
      --output=*) OUTPUT_FILE="${1#*=}" ;;
      --bug-description=*) VARS+=("bug_description=${1#*=}") ;;
      --error-symptoms=*) VARS+=("error_symptoms=${1#*=}") ;;
      --severity=*) VARS+=("severity=${1#*=}") ;;
      --primary-pattern=*) VARS+=("primary_pattern=${1#*=}") ;;
      --style-guide=*) VARS+=("style_guide=${1#*=}") ;;
      --consistency-scope=*) VARS+=("consistency_scope=${1#*=}") ;;
      --duplication-threshold=*) VARS+=("duplication_threshold=${1#*=}") ;;
      --extraction-scope=*) VARS+=("extraction_scope=${1#*=}") ;;
      --reuse-pressure=*) VARS+=("reuse_pressure=${1#*=}") ;;
      --api-version=*) VARS+=("api_version=${1#*=}") ;;
      --contract-format=*) VARS+=("contract_format=${1#*=}") ;;
      --validation-level=*) VARS+=("validation_level=${1#*=}") ;;
      --target-architecture=*) VARS+=("target_architecture=${1#*=}") ;;
      --migration-strategy=*) VARS+=("migration_strategy=${1#*=}") ;;
      --risk-tolerance=*) VARS+=("risk_tolerance=${1#*=}") ;;
      --strict) STRICT=true ;;
      --simplify) SIMPLIFY=true ;;
      --verbose) VERBOSE=true ;;
      --force) FORCE=true ;;
      -*)
        log_error "Unknown option: $1"
        echo "Use --help for usage information." >&2
        exit 2
        ;;
      *)
        if [[ -z "${TEMPLATE}" ]]; then
          TEMPLATE="$1"
        else
          log_error "Multiple artifacts specified: ${TEMPLATE} and $1"
          exit 2
        fi
        ;;
    esac
    shift
  done
}

# Resolve TEMPLATE via the shared contract; sets TEMPLATE_PATH.
resolve_template() {
  if [[ -z "${TEMPLATE}" ]]; then
    log_error "No artifact specified."
    echo "Use --help for usage information." >&2
    exit 2
  fi

  local rc=0
  TEMPLATE_PATH="$(aiad_prompt_resolve "${TEMPLATE}")" || rc=$?
  case ${rc} in
    0) ;;
    2)
      log_error "Invalid artifact identifier: '${TEMPLATE}' — absolute paths, '..' traversal and nested paths are rejected."
      exit 2
      ;;
    3)
      log_error "Unknown artifact: '${TEMPLATE}'. Discover artifacts with scripts/aiad-prompt-list.sh."
      exit 2
      ;;
    *)
      log_error "Not a renderable artifact (symlink, directory, or outside the canonical root): '${TEMPLATE}'"
      exit 2
      ;;
  esac
}

validate_inputs() {
  local errors=0

  if [[ ! "${MODE}" =~ ^(prompt-only|implementation|validation)$ ]]; then
    log_error "Invalid mode: ${MODE} (prompt-only|implementation|validation)"
    errors=$((errors + 1))
  fi
  if [[ ! "${QUALITY_LEVEL}" =~ ^(development|staging|production)$ ]]; then
    log_error "Invalid quality level: ${QUALITY_LEVEL} (development|staging|production)"
    errors=$((errors + 1))
  fi
  if [[ ! "${VENDOR}" =~ ^(claude|chatgpt|openrouter|ollama|auto)$ ]]; then
    log_error "Invalid vendor: ${VENDOR} (claude|chatgpt|openrouter|ollama|auto)"
    errors=$((errors + 1))
  fi

  # Mandatory variables: required exactly when the template uses them.
  local template_vars
  template_vars="$(aiad_prompt_extract_vars "${TEMPLATE_PATH}")"
  if grep -qx 'route' <<< "${template_vars}" && [[ -z "${ROUTE}" ]]; then
    log_error "Template uses {{route}} — --route=... is required."
    errors=$((errors + 1))
  fi
  if grep -qx 'goal' <<< "${template_vars}" && [[ -z "${GOAL}" ]]; then
    log_error "Template uses {{goal}} — --goal=... is required."
    errors=$((errors + 1))
  fi

  # Output file validation (before any rendering work).
  if [[ -n "${OUTPUT_FILE}" ]]; then
    case "${OUTPUT_FILE}" in
      *..*)
        log_error "Output path must not contain '..' components: ${OUTPUT_FILE}"
        errors=$((errors + 1))
        ;;
    esac
    local out_dir
    out_dir="$(dirname -- "${OUTPUT_FILE}")"
    if [[ ! -d "${out_dir}" ]]; then
      log_error "Output directory does not exist: ${out_dir}"
      errors=$((errors + 1))
    fi
    if [[ -e "${OUTPUT_FILE}" && "${FORCE}" != "true" ]]; then
      log_error "Output file exists (use --force to overwrite): ${OUTPUT_FILE}"
      errors=$((errors + 1))
    fi
  fi

  if [[ ${errors} -gt 0 ]]; then
    exit 1
  fi
}

# Deterministic metadata header — real values only, no timestamp.
generate_metadata() {
  local id
  id="$(aiad_prompt_id "${TEMPLATE_PATH}")"
  cat << EOF
<!--
AIAD Prompt Render
Artifact: ${id}
Vendor: ${VENDOR}
Quality: ${QUALITY_LEVEL}
Mode: ${MODE}
EOF
  if [[ -n "${ROUTE}" ]]; then echo "Route: ${ROUTE}"; fi
  if [[ -n "${GOAL}" ]]; then echo "Goal: ${GOAL}"; fi
  local var
  for var in "${VARS[@]}"; do
    echo "Var: ${var}"
  done
  cat << 'EOF'
-->

EOF
}

# ADR-025 §5 substitution: provided vars, then documented defaults.
# Pure string replacement — no eval, no code execution.
substitute_variables() {
  local content="$1"

  if [[ -n "${ROUTE}" ]]; then content="${content//\{\{route\}\}/${ROUTE}}"; fi
  if [[ -n "${GOAL}" ]]; then content="${content//\{\{goal\}\}/${GOAL}}"; fi
  content="${content//\{\{mode\}\}/${MODE}}"
  content="${content//\{\{quality_level\}\}/${QUALITY_LEVEL}}"

  local var key value
  for var in "${VARS[@]}"; do
    key="${var%%=*}"
    value="${var#*=}"
    content="${content//\{\{${key}\}\}/${value}}"
  done

  # Remaining default-form variables collapse to their documented default.
  content="$(sed -E 's/\{\{[a-z][a-z0-9_]*[[:space:]]*\|[[:space:]]*default:[[:space:]]*"([^"]*)"\}\}/\1/g' <<< "${content}")"

  printf '%s\n' "${content}"
}

apply_vendor_optimizations() {
  local content="$1"
  case "${VENDOR}" in
    claude)
      content="${content//You are performing/You are Claude, performing}"
      ;;
    chatgpt)
      content="${content//### Phase/### Step}"
      content="${content//Systematically/Step by step, systematically}"
      ;;
    openrouter)
      content="${content//You are performing/You are an AI assistant performing}"
      ;;
    ollama)
      if [[ "${SIMPLIFY}" == "true" ]]; then
        content="$(sed '/### Phase 3:/,$d' <<< "${content}")"
        content="${content//comprehensive/thorough}"
        content="${content//systematically/carefully}"
      fi
      ;;
  esac
  printf '%s\n' "${content}"
}

# Count bare {{variable}} tokens left after substitution (control tokens excluded).
count_unsubstituted() {
  local content="$1" token body count=0
  while IFS= read -r token; do
    [[ -n "${token}" ]] || continue
    body="${token:2:${#token}-4}"
    aiad_prompt_is_control_token "${body}" && continue
    count=$((count + 1))
  done < <(grep -oE '\{\{[^}]*\}\}' <<< "${content}" || true)
  printf '%s\n' "${count}"
}

render_template() {
  local content
  content="$(cat -- "${TEMPLATE_PATH}")"

  log_info "Substituting variables"
  content="$(substitute_variables "${content}")"

  log_info "Applying vendor profile: ${VENDOR}"
  content="$(apply_vendor_optimizations "${content}")"

  local remaining
  remaining="$(count_unsubstituted "${content}")"
  if [[ "${remaining}" -gt 0 ]]; then
    if [[ "${STRICT}" == "true" ]]; then
      log_error "${remaining} unsubstituted variable(s) remain (strict mode). Provide them via --vars or shortcuts."
      exit 1
    fi
    log_warn "${remaining} variable placeholder(s) left unsubstituted (use --strict to fail on this)."
  fi

  generate_metadata
  printf '%s\n' "${content}"
}

write_output() {
  local rendered="$1"
  if [[ -z "${OUTPUT_FILE}" ]]; then
    printf '%s\n' "${rendered}"
    return 0
  fi

  local out_dir tmp
  out_dir="$(dirname -- "${OUTPUT_FILE}")"
  tmp="$(mktemp "${out_dir}/.aiad-prompt-render.XXXXXX")"
  printf '%s\n' "${rendered}" > "${tmp}"
  mv -- "${tmp}" "${OUTPUT_FILE}"
  log_success "Prompt written to: ${OUTPUT_FILE}"
}

main() {
  parse_args "$@"
  resolve_template
  validate_inputs

  local id status
  id="$(aiad_prompt_id "${TEMPLATE_PATH}")"
  if status="$(aiad_prompt_registry_status "${id}")"; then
    case "${status}" in
      experimental|historical|deprecated)
        log_warn "Artifact '${id}' has status '${status}' — not a supported (active) template."
        ;;
    esac
  else
    log_warn "Artifact '${id}' is not registered in PROMPT_REGISTRY.md."
  fi

  local rendered
  rendered="$(render_template)"
  write_output "${rendered}"
}

main "$@"
