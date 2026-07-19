#!/usr/bin/env bash
# Test suite for scripts/validate-prompt-registry-integration.sh
#
# Strategy (mirrors test-validate-doctrine-mission-integration.sh): build a
# KNOWN-GOOD fixture repo in $TMPDIR (corpus + manifest + route-align layer +
# CLAUDE.md + commands/workflows/skills references), point the REAL script at
# it via AIAD_PROMPT_REPO_ROOT / AIAD_PROMPT_ROOT, then mutate exactly one
# thing per test and assert exit code + diagnostic text.
#
# Usage:  bash test/scripts/test-validate-prompt-registry-integration.sh
# Exit 0 = all tests pass, 1 = failures, 2 = environment error.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUT="${REPO_ROOT}/scripts/validate-prompt-registry-integration.sh"

[[ -f "${SUT}" ]] || { echo "FATAL: script not found: ${SUT}"; exit 2; }

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

WORK="$(mktemp -d "${TMPDIR:-/tmp}/prompt-registry-integration-test-XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

run_case() {
  local name="$1" expected_exit="$2" must_contain="$3"
  shift 3
  TESTS_RUN=$((TESTS_RUN + 1))

  local output actual_exit
  output="$(AIAD_PROMPT_REPO_ROOT="${FIXTURE}" AIAD_PROMPT_ROOT="${FIXTURE}/.aiad/prompts" bash "${SUT}" 2>&1)"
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
    echo "         output tail: $(echo "${output}" | grep FAIL | head -3 | tr '\n' ' ' | cut -c1-220)"
  fi
}

# Build a known-good fixture into $FIXTURE.
make_good_fixture() {
  FIXTURE="${WORK}/$1"
  local proot="${FIXTURE}/.aiad/prompts"
  mkdir -p "${proot}" \
    "${FIXTURE}/.aiad/commands" "${FIXTURE}/.aiad/workflows" \
    "${FIXTURE}/.claude/skills/route-align"

  # Corpus: two artifacts (one active, one experimental).
  cat > "${proot}/route-align.prompt.md" << 'EOF'
# Route Alignment Fixture

> **Template**: fixture base template

Analyze {{route}} toward {{goal}}. Depth {{depth | default: "medium"}}.
EOF
  cat > "${proot}/side-quest.prompt.md" << 'EOF'
# Side Quest Fixture

> **Template**: fixture experimental

No variables.
EOF

  cat > "${proot}/PROMPT_REGISTRY.md" << 'EOF'
# Fixture Registry

> **Artifact count**: 2

Real CLI: aiad-prompt-list.sh, aiad-prompt-render.sh, aiad-prompt-validate.sh

<!-- aiad-prompt-manifest:begin -->

| id | file | status | version | title |
|----|------|--------|---------|-------|
| route-align | route-align.prompt.md | active | 1.0.0 | Route Alignment Fixture |
| side-quest | side-quest.prompt.md | experimental | 0.1.0 | Side Quest Fixture |

<!-- aiad-prompt-manifest:end -->
EOF
  echo "# Fixture prompts README" > "${proot}/README.md"

  # Route-align functional layer + CLAUDE.md (checked by C11).
  echo "# route-align skill" > "${FIXTURE}/.claude/skills/route-align/SKILL.md"
  echo "# route-align spec referencing .aiad/prompts/route-align.prompt.md" > "${FIXTURE}/.aiad/commands/route-align.md"
  echo "# workflow referencing .aiad/prompts/route-align.prompt.md" > "${FIXTURE}/.aiad/workflows/route-alignment.workflow.md"
  cat > "${FIXTURE}/CLAUDE.md" << 'EOF'
# Fixture CLAUDE.md
Functional layer: prompt `.aiad/prompts/route-align.prompt.md`.
EOF
}

echo "── integration validator ──────────────────────────────────────"

make_good_fixture clean
run_case "clean fixture passes" 0 "failures=0"

make_good_fixture missing_file
rm "${FIXTURE}/.aiad/prompts/side-quest.prompt.md"
run_case "manifest row without file fails (C02)" 1 "points to missing file"

make_good_fixture unregistered
cat > "${FIXTURE}/.aiad/prompts/rogue.prompt.md" << 'EOF'
# Rogue Fixture

> **Template**: unregistered

Body.
EOF
run_case "unregistered artifact fails (C03)" 1 "artifact without manifest row: rogue"

make_good_fixture badstatus
sed -i '' 's/| experimental |/| legendary |/' "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md" 2>/dev/null \
  || sed -i 's/| experimental |/| legendary |/' "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md"
run_case "unsupported status fails (C04)" 1 "unsupported status 'legendary'"

make_good_fixture fakeverb
printf '\nAlso try aiad-prompt-magic.sh for miracles.\n' >> "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md"
run_case "nonexistent CLI verb fails (C06)" 1 "documented CLI verb without a script: aiad-prompt-magic"

make_good_fixture brokenwf
printf '\nSee .aiad/prompts/vanished.prompt.md for details.\n' >> "${FIXTURE}/.aiad/workflows/route-alignment.workflow.md"
run_case "broken workflow reference fails (C10)" 1 "broken prompt reference: .aiad/prompts/vanished.prompt.md"

make_good_fixture stale
sed -i '' 's/\*\*Artifact count\*\*: 2/**Artifact count**: 7/' "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md" 2>/dev/null \
  || sed -i 's/\*\*Artifact count\*\*: 2/**Artifact count**: 7/' "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md"
run_case "stale registry count fails (C12)" 1 "registry stale"

make_good_fixture analytics
printf '\n| Template | Success Rate |\n|---|---|\n| route-align | 92%% |\n' >> "${FIXTURE}/.aiad/prompts/PROMPT_REGISTRY.md"
run_case "fabricated analytics marker fails (C13)" 1 "fabricated analytics markers"

make_good_fixture badclaudemd
# shellcheck disable=SC2016  # literal backticks are intended markdown, not expansion
printf '\nEngine: `experimental/route_alignment_gate/` spike.\n' >> "${FIXTURE}/CLAUDE.md"
run_case "CLAUDE.md dead spike reference fails (C11)" 1 "nonexistent experimental/route_alignment_gate"

echo
echo "───────────────────────────────────────────────────────────────"
echo "prompt-registry-integration: ${TESTS_PASSED}/${TESTS_RUN} passed, ${TESTS_FAILED} failed"
if [[ ${TESTS_FAILED} -gt 0 ]]; then
  printf 'failed: %s\n' "${FAILED_NAMES[@]}"
  exit 1
fi
exit 0
