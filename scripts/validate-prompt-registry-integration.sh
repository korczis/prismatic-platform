#!/usr/bin/env bash
# AIAD prompt registry / corpus / reference integration check (read-only).
#
# Contract: docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md
# Modeled on scripts/validate-doctrine-mission-integration.sh.
#
# Checks:
#   C01 canonical root exists
#   C02 every manifest row resolves to an existing artifact file
#   C03 every discovered artifact has a manifest row (both directions with C02)
#   C04 every manifest status is a supported value
#   C05 no duplicate ids (corpus, case-insensitive) and none in the manifest
#   C06 every 'aiad-prompt-<verb>' CLI verb documented in .aiad/prompts/ docs
#       has a backing script in scripts/
#   C07 the artifact validator passes (scripts/aiad-prompt-validate.sh)
#   C08 list output matches the corpus (every id exactly once, no 'Vars=00')
#   C09 every ACTIVE artifact renders with safe fixture variables
#   C10 prompt references in .aiad/commands/, .aiad/workflows/, .claude/skills/
#       and CLAUDE.md resolve to existing files and never escape allowed roots
#   C11 route-align functional layer files referenced by CLAUDE.md exist and
#       CLAUDE.md does not reference the nonexistent route_alignment_gate spike
#   C12 registry is current (declared artifact count matches the corpus)
#   C13 no fabricated analytics markers in registry/README
#
# Usage:
#   scripts/validate-prompt-registry-integration.sh            # check
#   scripts/validate-prompt-registry-integration.sh --report   # verbose
#
# Exit 0 = all checks pass · 1 = one or more failures · 2 = environment error
#
# Test overrides (see test/scripts/test-validate-prompt-registry-integration.sh):
#   AIAD_PROMPT_REPO_ROOT, AIAD_PROMPT_ROOT

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/aiad-prompt-lib.sh
source "${SCRIPT_DIR}/lib/aiad-prompt-lib.sh"

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

MODE="${1:-check}"
FAILURES=0
CHECKS=0

report() {
  if [[ "${MODE}" == "--report" ]]; then
    echo -e "${CYAN}[INFO]${NC} $*"
  fi
}

check_pass() {
  CHECKS=$((CHECKS + 1))
  echo -e "${GREEN}[PASS]${NC} $*"
}

check_fail() {
  CHECKS=$((CHECKS + 1))
  FAILURES=$((FAILURES + 1))
  echo -e "${RED}[FAIL]${NC} $*"
}

REPO_ROOT="$(aiad_prompt_repo_root)" || {
  echo -e "${RED}[FAIL]${NC} cannot resolve repository root (not a git checkout?)"
  exit 2
}
PROMPT_ROOT="$(aiad_prompt_root)" || {
  echo -e "${RED}[FAIL]${NC} cannot resolve prompt root"
  exit 2
}

# --- C01 root ----------------------------------------------------------------
if [[ -d "${PROMPT_ROOT}" ]]; then
  check_pass "C01 canonical root exists: ${PROMPT_ROOT#"${REPO_ROOT}"/}"
else
  check_fail "C01 canonical root missing: ${PROMPT_ROOT}"
  echo -e "\nsummary: checks=${CHECKS} failures=${FAILURES}"
  exit 1
fi

DISCOVERED=()
while IFS= read -r f; do
  [[ -n "${f}" ]] && DISCOVERED+=("${f}")
done < <(aiad_prompt_discover)

DISCOVERED_IDS=()
for f in ${DISCOVERED[@]+"${DISCOVERED[@]}"}; do
  DISCOVERED_IDS+=("$(aiad_prompt_id "${f}")")
done

MANIFEST_ROWS="$(aiad_prompt_registry_rows)"

# --- C02 manifest rows resolve ----------------------------------------------
c02_fail=0
while IFS='|' read -r rid rfile _rstatus _rversion _rtitle; do
  [[ -n "${rid}" ]] || continue
  if [[ ! -f "${PROMPT_ROOT}/${rfile}" ]]; then
    check_fail "C02 manifest row '${rid}' points to missing file: .aiad/prompts/${rfile}"
    c02_fail=1
  fi
done <<< "${MANIFEST_ROWS}"
[[ ${c02_fail} -eq 0 ]] && check_pass "C02 all manifest rows resolve to existing artifacts"

# --- C03 every artifact has a row -------------------------------------------
c03_fail=0
for id in ${DISCOVERED_IDS[@]+"${DISCOVERED_IDS[@]}"}; do
  if ! grep -q "^${id}|" <<< "${MANIFEST_ROWS}"; then
    check_fail "C03 artifact without manifest row: ${id} (.aiad/prompts/${id}.prompt.md)"
    c03_fail=1
  fi
done
[[ ${c03_fail} -eq 0 ]] && check_pass "C03 every discovered artifact has a manifest row (${#DISCOVERED_IDS[@]} artifacts)"

# --- C04 statuses valid ------------------------------------------------------
c04_fail=0
while IFS='|' read -r rid _rfile rstatus _rversion _rtitle; do
  [[ -n "${rid}" ]] || continue
  if ! aiad_prompt_status_is_valid "${rstatus}"; then
    check_fail "C04 manifest row '${rid}' has unsupported status '${rstatus}'"
    c04_fail=1
  fi
done <<< "${MANIFEST_ROWS}"
[[ ${c04_fail} -eq 0 ]] && check_pass "C04 all manifest statuses are supported values"

# --- C05 duplicates ----------------------------------------------------------
dups="$(printf '%s\n' ${DISCOVERED_IDS[@]+"${DISCOVERED_IDS[@]}"} | tr '[:upper:]' '[:lower:]' | LC_ALL=C sort | uniq -d)"
reg_dups="$(cut -d'|' -f1 <<< "${MANIFEST_ROWS}" | grep -v '^$' | LC_ALL=C sort | uniq -d)"
if [[ -z "${dups}" && -z "${reg_dups}" ]]; then
  check_pass "C05 no duplicate artifact identities (corpus or manifest)"
else
  [[ -n "${dups}" ]] && check_fail "C05 duplicate corpus identity(ies): $(tr '\n' ' ' <<< "${dups}")"
  [[ -n "${reg_dups}" ]] && check_fail "C05 duplicate manifest id(s): $(tr '\n' ' ' <<< "${reg_dups}")"
fi

# --- C06 documented CLI verbs have scripts ----------------------------------
c06_fail=0
documented_verbs="$(grep -rhoE 'aiad-prompt-[a-z]+\.sh' "${PROMPT_ROOT}/PROMPT_REGISTRY.md" "${PROMPT_ROOT}/README.md" 2>/dev/null | sed 's/\.sh$//' | LC_ALL=C sort -u)"
while IFS= read -r verb; do
  [[ -n "${verb}" ]] || continue
  # Verbs must exist as real toolchain scripts next to this validator.
  if [[ ! -f "${SCRIPT_DIR}/${verb}.sh" ]]; then
    check_fail "C06 documented CLI verb without a script: ${verb} (expected scripts/${verb}.sh)"
    c06_fail=1
  fi
done <<< "${documented_verbs}"
[[ ${c06_fail} -eq 0 ]] && check_pass "C06 every documented aiad-prompt CLI verb has a backing script"

# --- C07 validator passes ----------------------------------------------------
if validator_out="$("${SCRIPT_DIR}/aiad-prompt-validate.sh" --format=summary 2>&1)"; then
  check_pass "C07 artifact validator passes (${validator_out##*$'\n'})"
else
  check_fail "C07 artifact validator failed:"
  echo "${validator_out}" | tail -15 | sed 's/^/       /'
fi

# --- C08 list output matches corpus ------------------------------------------
list_out="$("${SCRIPT_DIR}/aiad-prompt-list.sh" 2>/dev/null)" || list_out=""
c08_fail=0
for id in ${DISCOVERED_IDS[@]+"${DISCOVERED_IDS[@]}"}; do
  occurrences="$(grep -c "^${id} " <<< "${list_out}")" || occurrences=0
  if [[ "${occurrences}" -ne 1 ]]; then
    check_fail "C08 list output has ${occurrences} row(s) for '${id}' (expected exactly 1)"
    c08_fail=1
  fi
done
if grep -qE '(^|[[:space:]])00([[:space:]]|$)' <<< "${list_out}"; then
  check_fail "C08 list output contains a '00' variable count (Vars=00 regression)"
  c08_fail=1
fi
[[ ${c08_fail} -eq 0 ]] && check_pass "C08 list output matches the corpus contract"

# --- C09 ACTIVE artifacts render ---------------------------------------------
c09_fail=0
while IFS='|' read -r rid _rfile rstatus _rversion _rtitle; do
  [[ -n "${rid}" && "${rstatus}" == "active" ]] || continue
  if render_err="$("${SCRIPT_DIR}/aiad-prompt-render.sh" "${rid}" \
      --route="/fixture/route" --goal="integration smoke" \
      --target-architecture="fixture" 2>&1 >/dev/null)"; then
    report "C09 render smoke ok: ${rid}"
  else
    check_fail "C09 ACTIVE artifact failed render smoke: ${rid}"
    echo "${render_err}" | tail -3 | sed 's/^/       /'
    c09_fail=1
  fi
done <<< "${MANIFEST_ROWS}"
[[ ${c09_fail} -eq 0 ]] && check_pass "C09 all ACTIVE artifacts pass render smoke"

# --- C10 references in commands/workflows/skills/CLAUDE.md -------------------
c10_fail=0
ref_sources=()
[[ -d "${REPO_ROOT}/.aiad/commands" ]] && ref_sources+=("${REPO_ROOT}/.aiad/commands")
[[ -d "${REPO_ROOT}/.aiad/workflows" ]] && ref_sources+=("${REPO_ROOT}/.aiad/workflows")
[[ -d "${REPO_ROOT}/.claude/skills" ]] && ref_sources+=("${REPO_ROOT}/.claude/skills")
[[ -f "${REPO_ROOT}/CLAUDE.md" ]] && ref_sources+=("${REPO_ROOT}/CLAUDE.md")
if [[ ${#ref_sources[@]} -gt 0 ]]; then
  refs="$(grep -rhoE '\.aiad/prompts/[A-Za-z0-9._/-]+\.prompt\.md' "${ref_sources[@]}" 2>/dev/null | LC_ALL=C sort -u)"
  while IFS= read -r ref; do
    [[ -n "${ref}" ]] || continue
    if [[ "${ref}" == *..* ]]; then
      check_fail "C10 reference escapes allowed roots: ${ref}"
      c10_fail=1
      continue
    fi
    if [[ ! -f "${REPO_ROOT}/${ref}" ]]; then
      check_fail "C10 broken prompt reference: ${ref} (referenced from commands/workflows/skills/CLAUDE.md)"
      c10_fail=1
    fi
  done <<< "${refs}"
fi
[[ ${c10_fail} -eq 0 ]] && check_pass "C10 all prompt references in commands/workflows/skills/CLAUDE.md resolve"

# --- C11 route-align functional layer ---------------------------------------
c11_fail=0
route_align_layer=(
  ".claude/skills/route-align/SKILL.md"
  ".aiad/commands/route-align.md"
  ".aiad/prompts/route-align.prompt.md"
  ".aiad/workflows/route-alignment.workflow.md"
)
for path in "${route_align_layer[@]}"; do
  if [[ ! -f "${REPO_ROOT}/${path}" ]]; then
    check_fail "C11 route-align functional layer file missing: ${path}"
    c11_fail=1
  fi
done
if [[ -f "${REPO_ROOT}/CLAUDE.md" ]] && grep -q 'experimental/route_alignment_gate' "${REPO_ROOT}/CLAUDE.md"; then
  check_fail "C11 CLAUDE.md references nonexistent experimental/route_alignment_gate spike"
  c11_fail=1
fi
[[ ${c11_fail} -eq 0 ]] && check_pass "C11 route-align functional layer is truthful"

# --- C12 registry currency ---------------------------------------------------
declared_count="$(grep -oE '\*\*Artifact count\*\*: [0-9]+' "${PROMPT_ROOT}/PROMPT_REGISTRY.md" 2>/dev/null | grep -oE '[0-9]+' | head -1)" || declared_count=""
manifest_count="$(grep -c '.' <<< "${MANIFEST_ROWS}")" || manifest_count=0
[[ -z "${MANIFEST_ROWS}" ]] && manifest_count=0
if [[ -z "${declared_count}" ]]; then
  check_fail "C12 registry missing '**Artifact count**: N' declaration"
elif [[ "${declared_count}" -ne "${#DISCOVERED_IDS[@]}" || "${manifest_count}" -ne "${#DISCOVERED_IDS[@]}" ]]; then
  check_fail "C12 registry stale: declared=${declared_count} manifest_rows=${manifest_count} discovered=${#DISCOVERED_IDS[@]}"
else
  check_pass "C12 registry is current (${declared_count} artifacts declared = ${#DISCOVERED_IDS[@]} discovered)"
fi

# --- C13 fabricated analytics -------------------------------------------------
if fabricated="$(grep -rniE 'success rate|usage_count|adoption rate|performance benchmark|provider distribution' \
    "${PROMPT_ROOT}/PROMPT_REGISTRY.md" "${PROMPT_ROOT}/README.md" 2>/dev/null)"; then
  check_fail "C13 fabricated analytics markers present in registry docs:"
  echo "${fabricated}" | head -5 | sed 's/^/       /'
else
  check_pass "C13 no fabricated analytics markers in registry docs"
fi

echo
echo -e "summary: checks=${CHECKS} failures=${FAILURES}"
if [[ ${FAILURES} -gt 0 ]]; then
  exit 1
fi
exit 0
