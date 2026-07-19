#!/usr/bin/env bash
# docs prompt-corpus lifecycle validation (read-only).
#
# Contract: docs/architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md
# Modeled on scripts/validate-prompt-registry-integration.sh (Phase 02A).
#
# Checks:
#   R1 docs/prompts/ does not exist as a tracked surface (retired by ADR-026)
#   R2 no PROMPT.txt exists outside docs/archive/prompts/
#   R3 archive index docs/archive/prompts/README.md exists with required
#      sections (Status/Provenance/Domain map/Lifecycle)
#   R4 every archived artifact carries the historical header
#      (Status: HISTORICAL + Provenance line)
#   R5 no naked unchecked '[ ]' items in the archive index (archived copies
#      are exempt by explicit ADR-026 policy - checklist semantics voided)
#   R6 local markdown links inside docs/archive/prompts/ resolve
#   R7 no archived artifact claims current implementation
#      (required disclaimer marker present)
#   R8 ADR-026 exists and is referenced by the index
#
# Usage:
#   scripts/validate-docs-prompt-corpus.sh            # check
#   scripts/validate-docs-prompt-corpus.sh --report   # verbose
#
# Exit 0 = pass · 1 = failures · 2 = environment error
# Test override: DOCS_PROMPT_CORPUS_REPO_ROOT

set -uo pipefail

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

MODE="${1:-check}"
FAILURES=0
CHECKS=0

if [[ -n "${DOCS_PROMPT_CORPUS_REPO_ROOT:-}" ]]; then
  REPO_ROOT="${DOCS_PROMPT_CORPUS_REPO_ROOT}"
else
  REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo -e "${RED}[FAIL]${NC} cannot resolve repository root"
    exit 2
  }
fi
ARCHIVE_DIR="${REPO_ROOT}/docs/archive/prompts"
INDEX="${ARCHIVE_DIR}/README.md"
ADR="${REPO_ROOT}/docs/architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md"

# shellcheck disable=SC2329  # verbose-mode helper, invoked only under --report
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

# --- R1 retired surface ------------------------------------------------------
if [[ -d "${REPO_ROOT}/docs/prompts" ]]; then
  check_fail "R1 docs/prompts/ exists — surface retired by ADR-026; active prompts belong to .aiad/prompts (ADR-025)"
else
  check_pass "R1 docs/prompts/ surface is retired (does not exist)"
fi

# --- R2 no stray PROMPT.txt --------------------------------------------------
stray=""
while IFS= read -r f; do
  [[ -n "${f}" ]] || continue
  case "${f}" in
    docs/archive/prompts/*) ;;
    *) stray="${stray}${f} " ;;
  esac
done < <(cd "${REPO_ROOT}" && { git ls-files '*PROMPT.txt' 2>/dev/null || find . -name 'PROMPT.txt' -not -path './.git/*' 2>/dev/null | sed 's|^\./||'; } | LC_ALL=C sort -u)
if [[ -n "${stray}" ]]; then
  check_fail "R2 PROMPT.txt outside the archive: ${stray}"
else
  check_pass "R2 no PROMPT.txt outside docs/archive/prompts/"
fi

# --- R3 archive index --------------------------------------------------------
if [[ ! -f "${INDEX}" ]]; then
  check_fail "R3 archive index missing: docs/archive/prompts/README.md"
else
  r3_fail=0
  for section in "Status" "Provenance" "Domain map" "Lifecycle"; do
    if ! grep -qi "${section}" "${INDEX}"; then
      check_fail "R3 archive index missing required section/marker: ${section}"
      r3_fail=1
    fi
  done
  [[ ${r3_fail} -eq 0 ]] && check_pass "R3 archive index present with required sections"
fi

# --- R4 historical headers ---------------------------------------------------
r4_fail=0
if [[ -d "${ARCHIVE_DIR}" ]]; then
  while IFS= read -r f; do
    [[ -n "${f}" ]] || continue
    base="$(basename -- "${f}")"
    [[ "${base}" == "README.md" ]] && continue
    if ! head -8 -- "${f}" | grep -q "Status\*\*: HISTORICAL"; then
      check_fail "R4 archived artifact missing 'Status: HISTORICAL' header: docs/archive/prompts/${base}"
      r4_fail=1
    fi
    if ! head -8 -- "${f}" | grep -qi "Provenance"; then
      check_fail "R4 archived artifact missing Provenance line: docs/archive/prompts/${base}"
      r4_fail=1
    fi
  done < <(find "${ARCHIVE_DIR}" -maxdepth 1 -type f \( -name '*.md' -o -name '*.txt' \) 2>/dev/null | LC_ALL=C sort)
  [[ ${r4_fail} -eq 0 ]] && check_pass "R4 all archived artifacts carry historical headers"
else
  check_fail "R4 archive directory missing: docs/archive/prompts/"
fi

# --- R5 no naked checkboxes in the index -------------------------------------
if [[ -f "${INDEX}" ]]; then
  naked="$(grep -n '\[ \]' "${INDEX}" || true)"
  if [[ -n "${naked}" ]]; then
    check_fail "R5 naked unchecked item(s) in governed archive index: $(echo "${naked}" | head -2 | tr '\n' ' ')"
  else
    check_pass "R5 no naked unchecked items in the governed archive index"
  fi
fi

# --- R6 local links resolve --------------------------------------------------
r6_fail=0
if [[ -d "${ARCHIVE_DIR}" ]]; then
  while IFS=: read -r file link; do
    [[ -n "${link}" ]] || continue
    case "${link}" in
      http*|mailto*|\#*) continue ;;
    esac
    target="${link%%#*}"
    if [[ ! -e "$(dirname -- "${file}")/${target}" ]]; then
      check_fail "R6 broken local link in $(basename -- "${file}"): ${link}"
      r6_fail=1
    fi
  done < <(grep -oHE '\]\(([^)]+)\)' "${ARCHIVE_DIR}"/*.md 2>/dev/null | sed -E 's/\]\(([^)]+)\)/:\1/' | sed 's/:(/:/' | awk -F: 'NF>=2 {print $1":"$NF}')
  [[ ${r6_fail} -eq 0 ]] && check_pass "R6 all local links in the archive resolve"
fi

# --- R7 no current-capability claims -----------------------------------------
r7_fail=0
if [[ -d "${ARCHIVE_DIR}" ]]; then
  while IFS= read -r f; do
    [[ -n "${f}" ]] || continue
    base="$(basename -- "${f}")"
    [[ "${base}" == "README.md" ]] && continue
    if ! head -8 -- "${f}" | grep -qiE "NEVER implemented|not current|Disclaimer"; then
      check_fail "R7 archived artifact lacks the non-current disclaimer: docs/archive/prompts/${base}"
      r7_fail=1
    fi
  done < <(find "${ARCHIVE_DIR}" -maxdepth 1 -type f \( -name '*.md' -o -name '*.txt' \) 2>/dev/null | LC_ALL=C sort)
  [[ ${r7_fail} -eq 0 ]] && check_pass "R7 archived artifacts carry the non-current disclaimer"
fi

# --- R8 ADR linkage ----------------------------------------------------------
if [[ ! -f "${ADR}" ]]; then
  check_fail "R8 lifecycle ADR missing: docs/architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md"
elif [[ -f "${INDEX}" ]] && ! grep -q "ADR-026" "${INDEX}"; then
  check_fail "R8 archive index does not reference ADR-026"
else
  check_pass "R8 lifecycle ADR present and referenced by the index"
fi

echo
echo -e "summary: checks=${CHECKS} failures=${FAILURES}"
if [[ ${FAILURES} -gt 0 ]]; then
  exit 1
fi
exit 0
