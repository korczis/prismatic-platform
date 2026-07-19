#!/usr/bin/env bash
# AIAD prompt artifact validation (read-only).
#
# Contract: docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md
# Discovery/grammar shared with list/render via scripts/lib/aiad-prompt-lib.sh.
#
# Checks per artifact:
#   - identity (id derivable, no case-insensitive duplicate)
#   - mandatory metadata (H1 title + one metadata line in first 15 lines)
#   - registry manifest row with a supported status (active|experimental|historical|deprecated)
#   - variable grammar: {{identifier}} / {{identifier | default: "..."}} / Handlebars
#     control tokens; single braces are literal; malformed forms are errors
#   - unclosed {{ detection
#   - local .aiad/prompts/ references resolve and never escape the root
#
# Exit codes: 0 all pass · 1 validation errors · 2 usage/environment error
# This tool never mutates repository files (the former --fix mode was removed
# as contract-violating; see docs/reports/prompt-system/phase-02a/03-validator-repair.md).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/aiad-prompt-lib.sh
source "${SCRIPT_DIR}/lib/aiad-prompt-lib.sh"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TEMPLATE=""
STRICT_MODE=false
VERBOSE=false
OUTPUT_FORMAT="report"

ERRORS=0
WARNINGS=0

show_help() {
  cat << EOF
AIAD Prompt Artifact Validation v2.0.0

USAGE:
    $0 [artifact] [options]

ARGUMENTS:
    artifact        Artifact id (route-align) or filename (route-align.prompt.md).
                    Omit to validate the whole corpus.

OPTIONS:
    --strict        Treat warnings as errors
    --verbose       Detailed per-check output
    --format=TYPE   Output format: report|json|summary [default: report]
    --help, -h      Show this help

CHECKS:
    - artifact identity and duplicate detection (ADR-025 §3)
    - mandatory metadata: H1 title + metadata line (ADR-025 §4)
    - registry manifest status (ADR-025 §6/§7)
    - variable grammar {{identifier}} with literal single braces (ADR-025 §5)
    - local .aiad/prompts references resolve, no root escape

EXIT CODES:
    0  all validations passed
    1  validation errors found
    2  usage or environment error

This tool is read-only. It never modifies prompt files.
EOF
}

log_info() {
  if [[ "${VERBOSE}" == "true" ]]; then
    echo -e "${BLUE}[INFO]${NC} $*" >&2
  fi
}

# shellcheck disable=SC2329  # invoked indirectly via "log_${severity}" in check_metadata
log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $*" >&2
  WARNINGS=$((WARNINGS + 1))
}

log_error() {
  echo -e "${RED}[ERROR]${NC} $*" >&2
  ERRORS=$((ERRORS + 1))
}

log_success() {
  echo -e "${GREEN}[OK]${NC} $*" >&2
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case $1 in
      --strict) STRICT_MODE=true ;;
      --verbose) VERBOSE=true ;;
      --format=*) OUTPUT_FORMAT="${1#*=}" ;;
      --help|-h) show_help; exit 0 ;;
      -*)
        echo -e "${RED}[ERROR]${NC} Unknown option: $1" >&2
        echo "Use --help for usage information." >&2
        exit 2
        ;;
      *)
        if [[ -z "${TEMPLATE}" ]]; then
          TEMPLATE="$1"
        else
          echo -e "${RED}[ERROR]${NC} Multiple artifacts specified: ${TEMPLATE} and $1" >&2
          exit 2
        fi
        ;;
    esac
    shift
  done

  case "${OUTPUT_FORMAT}" in
    report|json|summary) ;;
    *)
      echo -e "${RED}[ERROR]${NC} Invalid format: ${OUTPUT_FORMAT} (report|json|summary)" >&2
      exit 2
      ;;
  esac
}

# --- per-artifact checks -----------------------------------------------------

check_metadata() {
  # Severity per ADR-025 §6: metadata gaps are errors for active artifacts,
  # warnings for experimental/historical/deprecated/unregistered ones.
  local file="$1" name="$2" id="$3" first_line status severity
  status="$(aiad_prompt_registry_status "${id}")" || status=""
  if [[ "${status}" == "active" ]]; then
    severity="error"
  else
    severity="warn"
  fi

  first_line="$(grep -m1 -v '^[[:space:]]*$' -- "${file}" || true)"
  if [[ ! "${first_line}" =~ ^#\  ]]; then
    "log_${severity}" "${name}: missing H1 title as first non-empty line (found: '${first_line:0:40}')"
  fi
  if ! head -15 -- "${file}" | grep -qE '^(> )?\*\*[^*]+\*\*:'; then
    "log_${severity}" "${name}: missing metadata line ('> **Key**: value' or '**Key**: value') in first 15 lines"
  fi
}

check_registry_status() {
  local name="$1" id="$2" status
  if status="$(aiad_prompt_registry_status "${id}")"; then
    if ! aiad_prompt_status_is_valid "${status}"; then
      log_error "${name}: unsupported status '${status}' in PROMPT_REGISTRY.md (expected active|experimental|historical|deprecated)"
    elif [[ "${status}" == "deprecated" || "${status}" == "historical" ]]; then
      log_info "${name}: status ${status} (not supported for new use)"
    fi
  else
    log_error "${name}: not registered in PROMPT_REGISTRY.md manifest (every artifact needs a manifest row)"
  fi
}

check_variables() {
  local file="$1" name="$2" token body ident rest
  while IFS= read -r token; do
    [[ -n "${token}" ]] || continue
    body="${token:2:${#token}-4}"

    if [[ -z "${body}" ]]; then
      log_error "${name}: empty variable '{{}}'"
      continue
    fi
    if aiad_prompt_is_control_token "${body}"; then
      continue
    fi

    ident="${body%%[[:space:]|]*}"
    rest="${body#"${ident}"}"

    if [[ ! "${ident}" =~ ^[a-z][a-z0-9_]*$ ]]; then
      if [[ "${ident}" == *.* ]]; then
        log_error "${name}: dotted variable '${token}' — dots are not supported (ADR-025 §5)"
      else
        log_error "${name}: malformed variable '${token}' — identifier must match [a-z][a-z0-9_]*"
      fi
      continue
    fi

    if [[ -n "${rest}" ]]; then
      # Only the default form may follow the identifier.
      if [[ ! "${rest}" =~ ^[[:space:]]*\|[[:space:]]*default:[[:space:]]*\".*\"[[:space:]]*$ ]]; then
        log_error "${name}: malformed variable '${token}' — only '{{id | default: \"value\"}}' may follow the identifier"
      fi
    fi
  done < <(aiad_prompt_raw_tokens "${file}")

  # Unclosed variable openings (per line).
  local unclosed
  unclosed="$(grep -nE '\{\{[^}]*$' -- "${file}" || true)"
  if [[ -n "${unclosed}" ]]; then
    log_error "${name}: unclosed '{{' found: $(echo "${unclosed}" | head -3 | tr '\n' ' ')"
  fi
}

check_local_references() {
  local file="$1" name="$2" repo ref
  repo="$(aiad_prompt_repo_root)" || return 0
  while IFS= read -r ref; do
    [[ -n "${ref}" ]] || continue
    if [[ "${ref}" == *..* ]]; then
      log_error "${name}: reference escapes allowed roots: '${ref}'"
      continue
    fi
    if [[ ! -e "${repo}/${ref}" ]]; then
      log_error "${name}: broken local prompt reference: '${ref}'"
    fi
  done < <(grep -oE '\.aiad/prompts/[A-Za-z0-9._/-]+\.(md|txt)' -- "${file}" 2>/dev/null | LC_ALL=C sort -u)
}

validate_artifact() {
  local file="$1" name id
  name="$(basename -- "${file}")"
  id="$(aiad_prompt_id "${file}")"

  local initial_errors=${ERRORS}
  local initial_warnings=${WARNINGS}

  log_info "Validating ${name}"

  check_metadata "${file}" "${name}" "${id}"
  check_registry_status "${name}" "${id}"
  check_variables "${file}" "${name}"
  check_local_references "${file}" "${name}"

  local file_errors=$((ERRORS - initial_errors))
  local file_warnings=$((WARNINGS - initial_warnings))

  if [[ "${STRICT_MODE}" == "true" && ${file_warnings} -gt 0 ]]; then
    ERRORS=$((ERRORS + file_warnings))
    log_error "${name}: strict mode — ${file_warnings} warning(s) treated as errors"
    file_errors=$((file_errors + file_warnings))
  fi

  if [[ ${file_errors} -eq 0 && ${file_warnings} -eq 0 ]]; then
    log_success "${name}: all checks passed"
  elif [[ ${file_errors} -eq 0 ]]; then
    echo -e "${YELLOW}[PARTIAL]${NC} ${name}: ${file_warnings} warning(s)" >&2
  else
    echo -e "${RED}[FAILED]${NC} ${name}: ${file_errors} error(s), ${file_warnings} warning(s)" >&2
  fi
}

check_duplicate_identities() {
  local dups
  dups="$(printf '%s\n' "${ARTIFACTS[@]}" | while IFS= read -r f; do
    aiad_prompt_id "${f}" | tr '[:upper:]' '[:lower:]'
  done | LC_ALL=C sort | uniq -d)"
  if [[ -n "${dups}" ]]; then
    local dup
    while IFS= read -r dup; do
      local matches
      matches="$(printf '%s\n' "${ARTIFACTS[@]}" | grep -i "/${dup}\.prompt\.md$" | tr '\n' ' ')"
      log_error "duplicate artifact identity '${dup}': ${matches}"
    done <<< "${dups}"
  fi

  # Duplicate ids inside the registry manifest itself.
  local reg_dups
  reg_dups="$(aiad_prompt_registry_rows | cut -d'|' -f1 | LC_ALL=C sort | uniq -d)"
  if [[ -n "${reg_dups}" ]]; then
    log_error "duplicate id(s) in PROMPT_REGISTRY.md manifest: $(echo "${reg_dups}" | tr '\n' ' ')"
  fi
}

generate_report() {
  case "${OUTPUT_FORMAT}" in
    json)
      cat << EOF
{
  "validation_results": {
    "total_artifacts": ${#ARTIFACTS[@]},
    "errors": ${ERRORS},
    "warnings": ${WARNINGS},
    "strict_mode": ${STRICT_MODE}
  }
}
EOF
      ;;
    summary)
      echo "Validation summary: artifacts=${#ARTIFACTS[@]} errors=${ERRORS} warnings=${WARNINGS} strict=${STRICT_MODE}"
      ;;
    report|*)
      echo
      echo -e "${BLUE}=== AIAD Prompt Artifact Validation ===${NC}"
      echo "Artifacts validated: ${#ARTIFACTS[@]}"
      echo -e "Errors: ${RED}${ERRORS}${NC}  Warnings: ${YELLOW}${WARNINGS}${NC}  Strict: ${STRICT_MODE}"
      if [[ ${ERRORS} -eq 0 ]]; then
        echo -e "${GREEN}All validations passed${NC}"
      else
        echo -e "${RED}Validation failed${NC}"
      fi
      ;;
  esac
}

main() {
  parse_args "$@"

  local root
  if ! root="$(aiad_prompt_root)" || [[ ! -d "${root}" ]]; then
    echo -e "${RED}[ERROR]${NC} Prompt root not found: ${root:-<unresolved>}" >&2
    exit 2
  fi

  ARTIFACTS=()
  if [[ -n "${TEMPLATE}" ]]; then
    local resolved rc=0
    resolved="$(aiad_prompt_resolve "${TEMPLATE}")" || rc=$?
    case ${rc} in
      0) ARTIFACTS=("${resolved}") ;;
      2) echo -e "${RED}[ERROR]${NC} Invalid artifact identifier: '${TEMPLATE}' (no paths, no traversal)" >&2; exit 2 ;;
      3) echo -e "${RED}[ERROR]${NC} Artifact not found: '${TEMPLATE}'" >&2; exit 2 ;;
      *) echo -e "${RED}[ERROR]${NC} Not a valid artifact (symlink/directory/outside root): '${TEMPLATE}'" >&2; exit 2 ;;
    esac
  else
    while IFS= read -r f; do
      [[ -n "${f}" ]] && ARTIFACTS+=("${f}")
    done < <(aiad_prompt_discover)
  fi

  if [[ ${#ARTIFACTS[@]} -eq 0 ]]; then
    echo -e "${YELLOW}[WARN]${NC} No prompt artifacts found in ${root} — nothing to validate." >&2
    generate_report
    exit 0
  fi

  if [[ -z "${TEMPLATE}" ]]; then
    check_duplicate_identities
  fi

  local artifact
  for artifact in "${ARTIFACTS[@]}"; do
    validate_artifact "${artifact}"
  done

  generate_report

  if [[ ${ERRORS} -gt 0 ]]; then
    exit 1
  fi
  exit 0
}

main "$@"
