#!/usr/bin/env bash
# scripts/validate-command-orchestration.sh
#
# Wrapper around `mix aiad.commands.validate_orchestration` for use in
# pre-commit hooks, CI pipelines, and ad-hoc developer invocations.
#
# Exit codes:
#   0 — all eligible commands have the fanout directive
#   1 — at least one violation detected
#   2 — internal error (mix unavailable, etc.)
#
# Spec: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md

set -uo pipefail

MODE="${1:-validate}"            # validate | apply | apply-only-staged | json
shift || true
EXTRA_ARGS=("$@")

cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" || exit 2

if ! command -v mix >/dev/null 2>&1; then
  echo "validate-command-orchestration: mix not found in PATH" >&2
  exit 2
fi

run_validator() {
  mix run --no-start -e \
    "Mix.Task.run(\"aiad.commands.validate_orchestration\", $1)" 2>&1
}

case "$MODE" in
  validate)
    output=$(run_validator '[]')
    rc=$?
    echo "$output"
    exit $rc
    ;;

  json)
    run_validator '["--json"]'
    exit $?
    ;;

  apply)
    output=$(run_validator '["--apply"]')
    rc=$?
    echo "$output"
    exit $rc
    ;;

  apply-only-staged)
    # Only patch command files that are staged for commit.
    staged=$(git diff --cached --name-only --diff-filter=ACM | \
      grep -E '^(\.aiad|\.claude)/commands/.*\.(cmd\.)?md$' || true)
    if [ -z "$staged" ]; then
      echo "validate-command-orchestration: no staged command files"
      exit 0
    fi
    csv=$(echo "$staged" | paste -sd ',' -)
    output=$(run_validator "[\"--apply\", \"--paths\", \"$csv\"]")
    rc=$?
    echo "$output"
    # Re-stage any patched files
    echo "$staged" | xargs -r git add
    exit $rc
    ;;

  staged-validate)
    staged=$(git diff --cached --name-only --diff-filter=ACM | \
      grep -E '^(\.aiad|\.claude)/commands/.*\.(cmd\.)?md$' || true)
    if [ -z "$staged" ]; then
      exit 0
    fi
    csv=$(echo "$staged" | paste -sd ',' -)
    output=$(run_validator "[\"--paths\", \"$csv\"]")
    rc=$?
    echo "$output"
    exit $rc
    ;;

  *)
    cat <<USAGE >&2
Usage: $0 [MODE] [EXTRA_ARGS...]

Modes:
  validate            Validate all command files (default)
  json                Validate, output JSON
  apply               Auto-inject missing fanout blocks across all files
  apply-only-staged   Auto-inject only on staged files (re-stages after)
  staged-validate     Validate only files staged for commit

Spec: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
USAGE
    exit 2
    ;;
esac
