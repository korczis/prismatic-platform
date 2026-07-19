#!/usr/bin/env bash
# Test suite for scripts/validate-docs-prompt-corpus.sh (ADR-026 lifecycle).
#
# Strategy (mirrors test-validate-prompt-registry-integration.sh): build a
# KNOWN-GOOD fixture repo in $TMPDIR (archive index + archived artifacts +
# ADR-026), point the REAL script at it via DOCS_PROMPT_CORPUS_REPO_ROOT,
# then mutate exactly one thing per test and assert exit code + diagnostics.
#
# Generator tests are intentionally absent: ADR-026 retains no generator
# (verified-negative provenance; mission §23.5 "do not write a generator test
# if no generator is retained").
#
# Usage:  bash test/scripts/test-validate-docs-prompt-corpus.sh
# Exit 0 = all tests pass, 1 = failures, 2 = environment error.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUT="${REPO_ROOT}/scripts/validate-docs-prompt-corpus.sh"

[[ -f "${SUT}" ]] || { echo "FATAL: script not found: ${SUT}"; exit 2; }

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

WORK="$(mktemp -d "${TMPDIR:-/tmp}/docs-prompt-corpus-test-XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

run_case() {
  local name="$1" expected_exit="$2" must_contain="$3"
  TESTS_RUN=$((TESTS_RUN + 1))

  local output actual_exit
  output="$(DOCS_PROMPT_CORPUS_REPO_ROOT="${FIXTURE}" bash "${SUT}" 2>&1)"
  actual_exit=$?

  local ok=1
  if [[ "${actual_exit}" -ne "${expected_exit}" ]]; then
    ok=0
    echo "  [FAIL] ${name}: exit ${actual_exit}, expected ${expected_exit}"
  fi
  if [[ "${must_contain}" != "-" && "${output}" != *"${must_contain}"* ]]; then
    ok=0
    echo "  [FAIL] ${name}: output missing '${must_contain}'"
  fi

  if [[ ${ok} -eq 1 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo "  [PASS] ${name}"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAILED_NAMES+=("${name}")
    echo "         output tail: $(echo "${output}" | grep FAIL | head -2 | tr '\n' ' ' | cut -c1-200)"
  fi
}

make_good_fixture() {
  FIXTURE="${WORK}/$1"
  mkdir -p "${FIXTURE}/docs/archive/prompts" "${FIXTURE}/docs/architecture/adr"

  cat > "${FIXTURE}/docs/architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md" << 'EOF'
# ADR-026: docs prompt corpus lifecycle (fixture)
EOF

  cat > "${FIXTURE}/docs/archive/prompts/README.md" << 'EOF'
# Fixture Archive Index

> **Status**: HISTORICAL — nothing here describes current code.
> **Provenance**: bulk import commit a98472df48 (fixture).
> **Validation**: just validate-docs-prompt-corpus (per ADR-026).

## Domain map

| domain | one-liner |
|--------|-----------|
| alpha | fixture domain |

## Lifecycle

States per ADR-026.

See [alpha-README.md](alpha-README.md).
EOF

  cat > "${FIXTURE}/docs/archive/prompts/alpha-README.md" << 'EOF'
> **Status**: HISTORICAL (archived, fixture)
> **Provenance**: bulk import commit a98472df48
> **Disclaimer**: design-intent record — modules described were NEVER implemented. Not current.

# Alpha

Fixture historical content.
EOF
}

echo "── docs-prompt-corpus validator ───────────────────────────────"

make_good_fixture clean
run_case "clean fixture passes" 0 "failures=0"

# R1: recreated active surface fails.
make_good_fixture resurrect
mkdir -p "${FIXTURE}/docs/prompts/zombie"
echo "# Zombie" > "${FIXTURE}/docs/prompts/zombie/README.md"
run_case "recreated docs/prompts fails (R1)" 1 "surface retired by ADR-026"

# R2: stray PROMPT.txt outside archive fails.
make_good_fixture stray
mkdir -p "${FIXTURE}/docs/other"
echo "# stray" > "${FIXTURE}/docs/other/PROMPT.txt"
run_case "stray PROMPT.txt outside archive fails (R2)" 1 "PROMPT.txt outside the archive"

# R3: missing index fails.
make_good_fixture noindex
rm "${FIXTURE}/docs/archive/prompts/README.md"
run_case "missing archive index fails (R3)" 1 "archive index missing"

# R4: archived artifact without historical header fails.
make_good_fixture noheader
cat > "${FIXTURE}/docs/archive/prompts/alpha-README.md" << 'EOF'
# Alpha

No header here.
EOF
run_case "archived artifact without HISTORICAL header fails (R4)" 1 "missing 'Status: HISTORICAL' header"

# R5: naked checkbox in governed index fails.
make_good_fixture nakedbox
printf -- '- [ ] Do the thing\n' >> "${FIXTURE}/docs/archive/prompts/README.md"
run_case "naked unchecked item in governed index fails (R5)" 1 "naked unchecked item"

# R5-exemption: archived copy MAY contain checkboxes (policy voids semantics).
make_good_fixture archivedbox
printf -- '- [ ] historical inert checkbox\n' >> "${FIXTURE}/docs/archive/prompts/alpha-README.md"
run_case "checkbox inside archived copy passes (archive policy exemption)" 0 "failures=0"

# R6: broken local link fails.
make_good_fixture brokenlink
printf '\nSee [ghost](ghost-README.md).\n' >> "${FIXTURE}/docs/archive/prompts/README.md"
run_case "broken local link fails (R6)" 1 "broken local link"

# R6 non-false-positive: historical prose mentioning old path (no md link) passes.
make_good_fixture prose
printf '\nHistoricky byl korpus v docs/prompts/actor (smazano, viz ledger).\n' >> "${FIXTURE}/docs/archive/prompts/README.md"
run_case "historical prose mentioning old path does not false-positive" 0 "failures=0"

# R7: archived artifact claiming current capability (no disclaimer) fails.
make_good_fixture current-claim
cat > "${FIXTURE}/docs/archive/prompts/alpha-README.md" << 'EOF'
> **Status**: HISTORICAL (archived, fixture)
> **Provenance**: bulk import commit a98472df48

# Alpha

This module is production ready and fully implemented.
EOF
run_case "archived artifact without non-current disclaimer fails (R7)" 1 "lacks the non-current disclaimer"

# R8: missing ADR fails.
make_good_fixture noadr
rm "${FIXTURE}/docs/architecture/adr/ADR-026-docs-prompt-corpus-lifecycle.md"
run_case "missing lifecycle ADR fails (R8)" 1 "lifecycle ADR missing"

# R8: index without ADR reference fails.
make_good_fixture noref
grep -v "ADR-026" "${FIXTURE}/docs/archive/prompts/README.md" > "${FIXTURE}/tmp.md" \
  && mv "${FIXTURE}/tmp.md" "${FIXTURE}/docs/archive/prompts/README.md"
run_case "index without ADR-026 reference fails (R8)" 1 "does not reference ADR-026"

echo
echo "───────────────────────────────────────────────────────────────"
echo "docs-prompt-corpus: ${TESTS_PASSED}/${TESTS_RUN} passed, ${TESTS_FAILED} failed"
if [[ ${TESTS_FAILED} -gt 0 ]]; then
  printf 'failed: %s\n' "${FAILED_NAMES[@]}"
  exit 1
fi
exit 0
