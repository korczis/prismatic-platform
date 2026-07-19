#!/usr/bin/env bash
# AIAD prompt artifact listing (read-only).
#
# Contract: docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md
# Discovery shared with render/validate via scripts/lib/aiad-prompt-lib.sh.
#
# Output columns: ID, TITLE, STATUS, VERSION, VARS, PATH — every field is read
# from the file or the registry manifest; nothing is invented. Artifacts with
# no manifest row are visibly marked UNREGISTERED (they are not hidden).
#
# Formats: table (default) | json (jq-assembled, guaranteed valid).
# The former yaml and --details modes were removed with the v2 rewrite —
# neither had a repository consumer (verified via rg before removal).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/aiad-prompt-lib.sh
source "${SCRIPT_DIR}/lib/aiad-prompt-lib.sh"

RED='\033[0;31m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

FORMAT="table"
FILTER=""

show_help() {
  cat << EOF
AIAD Prompt Artifact Listing v2.0.0

USAGE:
    $0 [options]

OPTIONS:
    --format=FORMAT     Output format: table|json [default: table]
    --filter=PATTERN    Substring filter on artifact id
    --help, -h          Show this help

COLUMNS:
    ID        artifact id (filename without .prompt.md)
    TITLE     first H1 heading of the file
    STATUS    manifest status (active|experimental|historical|deprecated)
              or UNREGISTERED when no manifest row exists
    VERSION   manifest version (or '-')
    VARS      count of unique {{variable}} identifiers
    PATH      path relative to the repository root

Registry manifest: .aiad/prompts/PROMPT_REGISTRY.md (ADR-025 §7).
EOF
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --format=*) FORMAT="${1#*=}" ;;
    --filter=*) FILTER="${1#*=}" ;;
    --help|-h) show_help; exit 0 ;;
    *)
      echo -e "${RED}[ERROR]${NC} Unknown option: $1" >&2
      echo "Use --help for usage information." >&2
      exit 2
      ;;
  esac
  shift
done

case "${FORMAT}" in
  table|json) ;;
  *)
    echo -e "${RED}[ERROR]${NC} Invalid format: ${FORMAT}. Must be: table|json" >&2
    exit 2
    ;;
esac

# Emit one 'id<TAB>title<TAB>status<TAB>version<TAB>vars<TAB>relpath' line per artifact.
collect_rows() {
  local repo file id title status version vars relpath
  repo="$(aiad_prompt_repo_root)" || repo=""
  while IFS= read -r file; do
    [[ -n "${file}" ]] || continue
    id="$(aiad_prompt_id "${file}")"
    if [[ -n "${FILTER}" && "${id}" != *"${FILTER}"* ]]; then
      continue
    fi
    title="$(aiad_prompt_title "${file}")"
    status="$(aiad_prompt_registry_status "${id}")" || status="UNREGISTERED"
    version="$(aiad_prompt_registry_version "${id}")" || version="-"
    vars="$(aiad_prompt_var_count "${file}")"
    if [[ -n "${repo}" && "${file}" == "${repo}/"* ]]; then
      relpath="${file#"${repo}"/}"
    else
      relpath="${file}"
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "${id}" "${title}" "${status}" "${version}" "${vars}" "${relpath}"
  done < <(aiad_prompt_discover)
}

list_table() {
  echo -e "${BLUE}AIAD Prompt Artifacts${NC}"
  echo -e "${BLUE}=====================${NC}"
  echo
  {
    printf 'ID\tTITLE\tSTATUS\tVERSION\tVARS\tPATH\n'
    collect_rows
  } | awk -F'\t' '{ printf "%-40s %-45.45s %-13s %-8s %-5s %s\n", $1, $2, $3, $4, $5, $6 }'
  echo
  echo -e "${CYAN}Render:${NC}   scripts/aiad-prompt-render.sh <id> --route=<route> --goal=<goal>"
  echo -e "${CYAN}Validate:${NC} scripts/aiad-prompt-validate.sh"
}

list_json() {
  collect_rows | jq -R -s '
    split("\n")
    | map(select(length > 0) | split("\t"))
    | map({
        id: .[0],
        title: .[1],
        status: .[2],
        version: .[3],
        variables: (.[4] | tonumber),
        path: .[5]
      })
    | { artifacts: . }
  '
}

main() {
  local root
  if ! root="$(aiad_prompt_root)" || [[ ! -d "${root}" ]]; then
    echo -e "${RED}[ERROR]${NC} Prompt root not found: ${root:-<unresolved>}" >&2
    exit 2
  fi

  if ! command -v jq >/dev/null 2>&1 && [[ "${FORMAT}" == "json" ]]; then
    echo -e "${RED}[ERROR]${NC} jq is required for --format=json" >&2
    exit 2
  fi

  case "${FORMAT}" in
    table) list_table ;;
    json) list_json ;;
  esac
}

main "$@"
