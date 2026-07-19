#!/usr/bin/env bash
# Regression tests for the AIAD prompt toolchain:
#   scripts/aiad-prompt-validate.sh
#   scripts/aiad-prompt-list.sh
#   scripts/aiad-prompt-render.sh
#
# Strategy (mirrors test-validate-doctrine-mission-integration.sh): build
# throwaway fixture corpora in $TMPDIR, point the REAL scripts at them via the
# documented AIAD_PROMPT_ROOT / AIAD_PROMPT_REPO_ROOT overrides, and assert on
# exit codes + diagnostics. Real repository prompt artifacts are never mutated.
#
# Usage:  bash test/scripts/test-aiad-prompt-tools.sh
# Exit 0 = all tests pass, 1 = failures, 2 = environment error.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
VALIDATE="${REPO_ROOT}/scripts/aiad-prompt-validate.sh"
LIST="${REPO_ROOT}/scripts/aiad-prompt-list.sh"
RENDER="${REPO_ROOT}/scripts/aiad-prompt-render.sh"

for s in "${VALIDATE}" "${LIST}" "${RENDER}"; do
  [[ -f "${s}" ]] || { echo "FATAL: script not found: ${s}"; exit 2; }
done

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

WORK="$(mktemp -d "${TMPDIR:-/tmp}/aiad-prompt-tools-test-XXXXXX")"
trap 'rm -rf "${WORK}"' EXIT

# run_case <name> <expected_exit> <must_contain|-> <must_not_contain|-> <cmd...>
run_case() {
  local name="$1" expected_exit="$2" must_contain="$3" must_not_contain="$4"
  shift 4
  TESTS_RUN=$((TESTS_RUN + 1))

  local output actual_exit
  output="$("$@" 2>&1)"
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
  if [[ "${must_not_contain}" != "-" && "${output}" == *"${must_not_contain}"* ]]; then
    ok=0
    echo "  [FAIL] ${name}: output must NOT contain '${must_not_contain}'"
  fi

  if [[ ${ok} -eq 1 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo "  [PASS] ${name}"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAILED_NAMES+=("${name}")
    echo "         output tail: $(echo "${output}" | tail -3 | tr '\n' ' ' | cut -c1-200)"
  fi
}

# make_fixture <name> — creates fixture repo dir, sets FIXTURE, PROOT.
make_fixture() {
  local name="$1"
  FIXTURE="${WORK}/${name}"
  PROOT="${FIXTURE}/.aiad/prompts"
  mkdir -p "${PROOT}"
}

# write_artifact <filename> <body...>
write_artifact() {
  local fname="$1"
  shift
  {
    echo "# ${fname%.prompt.md} Title"
    echo
    echo "> **Template**: fixture template"
    echo
    printf '%s\n' "$@"
  } > "${PROOT}/${fname}"
}

# write_manifest <rows...> — rows are 'id|file|status|version|title'
write_manifest() {
  {
    echo "# Fixture Registry"
    echo
    echo "> **Artifact count**: $#"
    echo
    echo "<!-- aiad-prompt-manifest:begin -->"
    echo
    echo "| id | file | status | version | title |"
    echo "|----|------|--------|---------|-------|"
    local row
    for row in "$@"; do
      IFS='|' read -r i f s v t <<< "${row}"
      echo "| ${i} | ${f} | ${s} | ${v} | ${t} |"
    done
    echo
    echo "<!-- aiad-prompt-manifest:end -->"
  } > "${PROOT}/PROMPT_REGISTRY.md"
}

with_fixture() {
  AIAD_PROMPT_REPO_ROOT="${FIXTURE}" AIAD_PROMPT_ROOT="${PROOT}" "$@"
}

echo "── validator ──────────────────────────────────────────────────"

# Real shipped corpus must pass (no fixture, real repo).
run_case "validator: shipped corpus passes" 0 "All validations passed" "arithmetic syntax error" \
  bash "${VALIDATE}"

# Arithmetic regression: template with NO handlebars conditionals.
make_fixture arith
write_artifact alpha.prompt.md "Plain body, no conditionals, no variables."
write_manifest "alpha|alpha.prompt.md|active|1.0.0|Alpha"
run_case "validator: no-conditional template has no arithmetic error" 0 "All validations passed" "arithmetic syntax error" \
  with_fixture bash "${VALIDATE}"

# Literal braces: JSON, single-brace keys, Elixir maps must pass.
make_fixture braces
write_artifact braces.prompt.md \
  'JSON example: {"json": true, "n": 1}' \
  'Single-brace literal: {literal_json_key}' \
  'Elixir map: %{elixir: "map", other: :atom}' \
  'A real variable: {{route}} and default {{depth | default: "medium"}}'
write_manifest "braces|braces.prompt.md|active|1.0.0|Braces"
run_case "validator: literal JSON/Elixir braces pass" 0 "All validations passed" "malformed" \
  with_fixture bash "${VALIDATE}"

# Malformed variables fail.
make_fixture badvar
write_artifact badvar.prompt.md 'Bad: {{invalid name}} here'
write_manifest "badvar|badvar.prompt.md|active|1.0.0|BadVar"
run_case "validator: '{{invalid name}}' fails" 1 "malformed variable" - \
  with_fixture bash "${VALIDATE}"

make_fixture dotted
write_artifact dotted.prompt.md 'Bad: {{a.b}} here'
write_manifest "dotted|dotted.prompt.md|active|1.0.0|Dotted"
run_case "validator: dotted '{{a.b}}' fails" 1 "dots are not supported" - \
  with_fixture bash "${VALIDATE}"

make_fixture emptyvar
write_artifact emptyvar.prompt.md 'Bad: {{}} here'
write_manifest "emptyvar|emptyvar.prompt.md|active|1.0.0|EmptyVar"
run_case "validator: empty '{{}}' fails" 1 "empty variable" - \
  with_fixture bash "${VALIDATE}"

# Duplicate identity in the manifest fails.
make_fixture dupreg
write_artifact solo.prompt.md 'Body {{route}}'
write_manifest "solo|solo.prompt.md|active|1.0.0|Solo" "solo|solo.prompt.md|active|1.0.1|Solo again"
run_case "validator: duplicate manifest id fails" 1 "duplicate id" - \
  with_fixture bash "${VALIDATE}"

# Non-prompts are excluded: README/registry/subdir-ADR invisible.
make_fixture excl
write_artifact only.prompt.md 'Body.'
write_manifest "only|only.prompt.md|active|1.0.0|Only"
echo "# Not a prompt {{broken" > "${PROOT}/README.md"
mkdir -p "${PROOT}/some-adr-dir"
echo "# ADR {{broken" > "${PROOT}/some-adr-dir/ADR-000-fixture.md"
run_case "validator: README/registry/subdir excluded from validation" 0 "Artifacts validated: 1" "README.md" \
  with_fixture bash "${VALIDATE}"

# Filename with spaces.
make_fixture spaces
write_artifact "my spaced.prompt.md" 'Body {{route}}'
write_manifest "my spaced|my spaced.prompt.md|active|1.0.0|Spaced"
run_case "validator: filename with spaces works" 0 "my spaced.prompt.md: all checks passed" - \
  with_fixture bash "${VALIDATE}"

# Empty corpus: documented behavior = warning + exit 0.
make_fixture empty
write_manifest
run_case "validator: empty corpus warns and exits 0" 0 "No prompt artifacts found" - \
  with_fixture bash "${VALIDATE}"

# Unregistered artifact fails.
make_fixture unreg
write_artifact ghost.prompt.md 'Body.'
write_manifest
run_case "validator: unregistered artifact fails" 1 "not registered in PROMPT_REGISTRY.md" - \
  with_fixture bash "${VALIDATE}"

echo "── list ───────────────────────────────────────────────────────"

make_fixture listfx
write_artifact zeta.prompt.md 'No variables here.'
write_artifact alpha.prompt.md 'Vars: {{aa}} {{aa}} {{bb}}'
write_manifest "alpha|alpha.prompt.md|active|1.2.0|Alpha" "zeta|zeta.prompt.md|experimental|0.1.0|Zeta"

list_out_1="$(with_fixture bash "${LIST}" 2>/dev/null)"
list_out_2="$(with_fixture bash "${LIST}" 2>/dev/null)"
TESTS_RUN=$((TESTS_RUN + 1))
if [[ "${list_out_1}" == "${list_out_2}" ]]; then
  TESTS_PASSED=$((TESTS_PASSED + 1)); echo "  [PASS] list: deterministic output"
else
  TESTS_FAILED=$((TESTS_FAILED + 1)); FAILED_NAMES+=("list: deterministic output")
  echo "  [FAIL] list: two runs differ"
fi

run_case "list: correct unique variable count (2)" 0 "alpha" - \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' | grep -E '^alpha .* 2 +'"
run_case "list: zero-var artifact shows 0, never 00" 0 "zeta" "00" \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' | grep '^zeta '"
run_case "list: no duplicate rows" 0 "1" - \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' | grep -c '^alpha '"
run_case "list: excludes non-prompt files" 0 "-" "PROMPT_REGISTRY" \
  with_fixture bash "${LIST}"
run_case "list: displays manifest status accurately" 0 "experimental" - \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' | grep '^zeta '"
run_case "list: alphabetical order (alpha before zeta)" 0 "-" "-" \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' | grep -n '^alpha\\|^zeta' | head -2 | paste -sd' ' - | grep -qE 'alpha.*zeta'"
run_case "list: JSON mode emits valid JSON" 0 "-" "-" \
  bash -c "AIAD_PROMPT_REPO_ROOT='${FIXTURE}' AIAD_PROMPT_ROOT='${PROOT}' bash '${LIST}' --format=json | jq -e '.artifacts | length == 2' >/dev/null"

echo "── render ─────────────────────────────────────────────────────"

make_fixture renderfx
write_artifact hello.prompt.md \
  'Route is {{route}} and goal is {{goal}}.' \
  'Literal: {json_key} and %{elixir: "map"} stay.' \
  'Default: {{depth | default: "medium"}}.' \
  'Optional extra: {{extra_thing}}.'
write_manifest "hello|hello.prompt.md|active|1.0.0|Hello"

run_case "render: valid template renders with substitution" 0 "Route is /r1 and goal is g1." - \
  with_fixture bash "${RENDER}" hello --route=/r1 --goal=g1
run_case "render: missing required {{route}} fails" 1 "--route=... is required" - \
  with_fixture bash "${RENDER}" hello --goal=g1
run_case "render: literal braces unchanged" 0 'Literal: {json_key} and %{elixir: "map"} stay.' - \
  with_fixture bash "${RENDER}" hello --route=/r1 --goal=g1
run_case "render: default applied for unset default-var" 0 'Default: medium.' - \
  with_fixture bash "${RENDER}" hello --route=/r1 --goal=g1
run_case "render: traversal '../x' rejected" 2 "Invalid artifact identifier" - \
  with_fixture bash "${RENDER}" "../outside.prompt.md" --route=/r --goal=g
run_case "render: absolute path rejected" 2 "Invalid artifact identifier" - \
  with_fixture bash "${RENDER}" "/etc/passwd" --route=/r --goal=g
run_case "render: unknown artifact rejected" 2 "Unknown artifact" - \
  with_fixture bash "${RENDER}" nonexistent --route=/r --goal=g
run_case "render: strict mode fails on unsubstituted vars" 1 "unsubstituted variable" - \
  with_fixture bash "${RENDER}" hello --route=/r1 --goal=g1 --strict
run_case "render: strict mode passes when all vars provided" 0 "Optional extra: yes." - \
  with_fixture bash "${RENDER}" hello --route=/r1 --goal=g1 --vars="extra_thing=yes" --strict

# Symlink escape: symlink inside root pointing outside.
echo "# Outside {{route}}" > "${FIXTURE}/outside-target.prompt.md"
ln -s "${FIXTURE}/outside-target.prompt.md" "${PROOT}/sneaky.prompt.md"
run_case "render: symlink escape rejected" 2 "Not a renderable artifact" - \
  with_fixture bash "${RENDER}" sneaky --route=/r --goal=g
rm -f "${PROOT}/sneaky.prompt.md" "${FIXTURE}/outside-target.prompt.md"

# Ambiguous identifier: structurally impossible under the flat ADR-025 contract
# (id == unique basename); covered by duplicate-identity validation instead.
echo "  [SKIP] render: ambiguous identifier (impossible under flat contract; see validator duplicate-id test)"

# Help/version side-effect freedom: run inside a pristine dir, verify nothing appears.
sefx="${WORK}/sefx"
mkdir -p "${sefx}/repo/.aiad/prompts"
before="$(find "${sefx}" | LC_ALL=C sort)"
( cd "${sefx}" && AIAD_PROMPT_REPO_ROOT="${sefx}/repo" AIAD_PROMPT_ROOT="${sefx}/repo/.aiad/prompts" \
    bash "${RENDER}" --help >/dev/null 2>&1 )
( cd "${sefx}" && AIAD_PROMPT_REPO_ROOT="${sefx}/repo" AIAD_PROMPT_ROOT="${sefx}/repo/.aiad/prompts" \
    bash "${RENDER}" --version >/dev/null 2>&1 )
( cd "${sefx}" && AIAD_PROMPT_REPO_ROOT="${sefx}/repo" AIAD_PROMPT_ROOT="${sefx}/repo/.aiad/prompts" \
    bash "${RENDER}" invalid-template >/dev/null 2>&1 )
after="$(find "${sefx}" | LC_ALL=C sort)"
TESTS_RUN=$((TESTS_RUN + 1))
if [[ "${before}" == "${after}" ]]; then
  TESTS_PASSED=$((TESTS_PASSED + 1)); echo "  [PASS] render: --help/--version/error paths create nothing"
else
  TESTS_FAILED=$((TESTS_FAILED + 1)); FAILED_NAMES+=("render: side-effect freedom")
  echo "  [FAIL] render: filesystem changed by help/version/error invocation"
  diff <(echo "${before}") <(echo "${after}") | head -5
fi

run_case "render: --help exits 0 with usage" 0 "USAGE" - \
  with_fixture bash "${RENDER}" --help
run_case "render: --version exits 0" 0 "aiad-prompt-render" - \
  with_fixture bash "${RENDER}" --version

# Filename with spaces renders.
make_fixture renderspace
write_artifact "spaced name.prompt.md" 'Hello {{route}}.'
write_manifest "spaced name|spaced name.prompt.md|active|1.0.0|Spaced"
run_case "render: filename with spaces renders" 0 "Hello /r." - \
  with_fixture bash "${RENDER}" "spaced name.prompt.md" --route=/r

# Deterministic output: two renders byte-identical.
make_fixture renderdet
write_artifact det.prompt.md 'Deterministic {{route}}.'
write_manifest "det|det.prompt.md|active|1.0.0|Det"
r1="$(with_fixture bash "${RENDER}" det --route=/r 2>/dev/null)"
r2="$(with_fixture bash "${RENDER}" det --route=/r 2>/dev/null)"
TESTS_RUN=$((TESTS_RUN + 1))
if [[ "${r1}" == "${r2}" && -n "${r1}" ]]; then
  TESTS_PASSED=$((TESTS_PASSED + 1)); echo "  [PASS] render: deterministic output"
else
  TESTS_FAILED=$((TESTS_FAILED + 1)); FAILED_NAMES+=("render: deterministic output")
  echo "  [FAIL] render: two renders differ or empty"
fi

# Output-file handling: refuses overwrite without --force, atomic write works.
outdir="${WORK}/out"
mkdir -p "${outdir}"
run_case "render: --output writes file" 0 "-" "-" \
  with_fixture bash "${RENDER}" det --route=/r --output="${outdir}/o.md"
run_case "render: --output refuses overwrite without --force" 1 "use --force" - \
  with_fixture bash "${RENDER}" det --route=/r --output="${outdir}/o.md"
run_case "render: --output with --force overwrites" 0 "-" "-" \
  with_fixture bash "${RENDER}" det --route=/r --output="${outdir}/o.md" --force
run_case "render: --output rejects '..' components" 1 "must not contain '..'" - \
  with_fixture bash "${RENDER}" det --route=/r --output="${outdir}/../escape.md"

echo
echo "───────────────────────────────────────────────────────────────"
echo "aiad-prompt-tools: ${TESTS_PASSED}/${TESTS_RUN} passed, ${TESTS_FAILED} failed"
if [[ ${TESTS_FAILED} -gt 0 ]]; then
  printf 'failed: %s\n' "${FAILED_NAMES[@]}"
  exit 1
fi
exit 0
