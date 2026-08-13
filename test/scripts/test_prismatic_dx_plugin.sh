#!/usr/bin/env bash
# Smoke tests for the prismatic-dx Claude Code plugin.
#
# 🇨🇿 **Proč**: plugin přišel jako ~2 500 řádků bashe bez jediného testu, a obě
# vady, které review našlo, by odhalil triviální průchod:
#   1. `((count++))` pod `set -euo pipefail` — post-inkrement z nuly se vyhodnotí
#      na 0, což je pro `((...))` nenulový exit status, takže `set -e` skript
#      ukončí při PRVNÍM započítaném záznamu.
#   2. `read_config` bez `jq` neumí přečíst JSON pole, a protože všechny
#      bezpečnostní klíče polem jsou, `is_command_blocked` dostal prázdný seznam
#      a neblokoval nic.
#
# These tests run the real scripts. They do not assert on wording, only on the
# behaviour the two defects broke.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PLUGIN="$PROJECT_ROOT/.claude/plugins/prismatic-dx"

# Keep the suite out of the developer's real home directory and working tree.
# Without these the hooks append to ~/.claude/logs/ and create .claude/evidence/
# in whatever directory `just validate-dx-plugin` was run from.
export PRISMATIC_DX_LOG_FILE="${TMPDIR:-/tmp}/prismatic-dx-test-$$/hooks.log"
export PRISMATIC_DX_EVIDENCE_FILE="${TMPDIR:-/tmp}/prismatic-dx-test-$$/evidence.jsonl"
mkdir -p "$(dirname "$PRISMATIC_DX_LOG_FILE")"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

printf '\n🔌 prismatic-dx plugin smoke tests\n\n'

SANDBOX="$(mktemp -d)"

# --- 1. Counting does not abort under set -e ---------------------------------
#
# The evidence log is JSONL. One matching line is enough: the first increment is
# the one that used to kill the script.
EVIDENCE_DIR="$SANDBOX/.claude/evidence"
mkdir -p "$EVIDENCE_DIR"
cat > "$EVIDENCE_DIR/dx-integration.jsonl" <<'EOF'
{"timestamp":"2026-08-12T10:00:00Z","event":"tool_execution","tool":"Bash","status":"ok"}
{"timestamp":"2026-08-12T10:00:01Z","event":"tool_execution","tool":"Read","status":"ok"}
{"timestamp":"2026-08-12T10:00:02Z","event":"blocked_operation","tool":"Bash","status":"blocked"}
EOF

if [[ -x "$PLUGIN/bin/prismatic-evidence" ]]; then
  out="$(cd "$SANDBOX" && CLAUDE_PROJECT_DIR="$SANDBOX" "$PLUGIN/bin/prismatic-evidence" search tool_execution 2>&1)"
  rc=$?

  if [[ "$rc" -eq 0 ]]; then
    pass "evidence search exits 0 with matching records (no set -e abort on the first count)"
  else
    fail "evidence search exited $rc — the first increment aborted the script"
  fi

  if printf '%s' "$out" | grep -qE '2|tool_execution'; then
    pass "evidence search reached its output stage"
  else
    fail "evidence search produced nothing: $out"
  fi

  out="$(cd "$SANDBOX" && CLAUDE_PROJECT_DIR="$SANDBOX" "$PLUGIN/bin/prismatic-evidence" validate 2>&1)"
  rc=$?

  if [[ "$rc" -eq 0 ]]; then
    pass "evidence validate exits 0 over valid JSONL"
  else
    fail "evidence validate exited $rc over valid JSONL"
  fi
else
  fail "prismatic-evidence is not executable"
fi

# --- 2. No bare (( x++ )) left anywhere in the plugin ------------------------
#
# The pattern is the bug, not one instance of it: any of them under set -e is a
# script that stops at its first count.
if grep -rn '((\w*++))' "$PLUGIN" >/dev/null 2>&1; then
  printf '     %s\n' "$(grep -rn '((\w*++))' "$PLUGIN" | head -5)"
  fail "bare ((var++)) still present — aborts under set -e when the value is 0"
else
  pass "no bare ((var++)) increments remain"
fi

# --- 3. Every shipped script parses ------------------------------------------
syntax_failures=0
while IFS= read -r script; do
  bash -n "$script" 2>/dev/null || {
    printf '     bad syntax: %s\n' "$script"
    syntax_failures=$((syntax_failures + 1))
  }
done < <(find "$PLUGIN" -type f \( -name '*.sh' -o -path '*/bin/*' \) 2>/dev/null)

if [[ "$syntax_failures" -eq 0 ]]; then
  pass "every shipped plugin script parses"
else
  fail "$syntax_failures plugin script(s) fail bash -n"
fi

# --- 4. prismatic-doctor survives its own failure branches -------------------
# `bash -n` is a syntax check and cannot see this: under `set -euo pipefail` a
# bare `var=$(helper)` where the helper `return 1`s trips errexit and kills the
# script. prismatic-doctor did that at six sites, so it died right after
# printing its header whenever it had something to report — no git repo, no
# mix, a missing plugin file. Running it in a bare directory exercises exactly
# those branches.
doctor_out="$(cd "$SANDBOX" && bash "$PLUGIN/bin/prismatic-doctor" --fast 2>&1 || true)"

if printf '%s' "$doctor_out" | grep -q 'Summary'; then
  pass "prismatic-doctor completes its report outside a git repo"
else
  fail "prismatic-doctor aborted before its summary (set -e on a failing helper?)"
fi

if printf '%s' "$doctor_out" | grep -qi 'missing\|not a git\|unavailable\|❌'; then
  pass "prismatic-doctor actually reports the failures it found"
else
  fail "prismatic-doctor reported nothing in a directory where checks must fail"
fi

unguarded=0
while IFS= read -r line; do
  unguarded=$((unguarded + 1))
  printf '     unguarded: %s\n' "$line"
done < <(grep -nE '^[[:space:]]*[a-z_]+=\$\([a-z_]+\)[[:space:]]*$' \
         "$PLUGIN/bin/prismatic-doctor" 2>/dev/null || true)

if [[ "$unguarded" -eq 0 ]]; then
  pass "no bare var=\$(helper) assignment can abort prismatic-doctor"
else
  fail "$unguarded unguarded assignment(s) in prismatic-doctor"
fi

# --- 5. Timestamps are portable ----------------------------------------------
# `date +%s%3N` is a GNU extension; BSD date (macOS) returns a literal "N",
# which ended up inside evidence ids meant to be sortable.
# Only flag ids built from the raw call. _now_ms itself keeps `date +%s%3N` as
# its GNU branch, guarded by a numeric check — that use is the fix, not the bug.
if grep -rnE '(_id|_ID)=.*date \+%s%3N' "$PLUGIN/bin/" >/dev/null 2>&1; then
  fail "a bin script still stamps an id with the non-portable date +%s%3N"
else
  pass "ids are stamped through the portable helper, not raw date"
fi

for script in prismatic-evidence prismatic-session-debrief; do
  if grep -q '_now_ms()' "$PLUGIN/bin/$script"; then
    pass "$script carries the portable timestamp helper"
  else
    fail "$script has no _now_ms and does not source common.sh"
  fi
done

# --- 6. plugin.json declares nothing it does not ship ------------------------
if python3 - "$PLUGIN/plugin.json" <<'PYEOF'
import json, sys
d = json.load(open(sys.argv[1]))
assert "mcp_servers" not in d.get("integration", {}), "declares an MCP server that does not ship"
assert "agents" not in d.get("components", {}), "declares agent components that do not ship"
assert "hooks" not in d.get("components", {}), "declares hooks that do not ship"
PYEOF
then
  pass "plugin.json declares only what it ships"
else
  fail "plugin.json has a dangling component reference"
fi

if [[ ! -e "$PLUGIN/hooks" ]]; then
  pass "the unshipped hook subsystem is absent from the tree"
else
  fail "hooks/ is present but not declared — dead code"
fi

rm -rf "$(dirname "$PRISMATIC_DX_LOG_FILE")"

printf '\n  passed: %s   failed: %s\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
