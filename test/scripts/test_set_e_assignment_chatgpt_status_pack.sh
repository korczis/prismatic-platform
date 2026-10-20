#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/chatgpt-status-pack.sh runs under
# `set -euo pipefail`, calls pack-sources.sh with `|| true`, and then did
#
#     PACK_ARCHIVE=$(ls -t "$OUTPUT_DIR"/prismatic-platform-chatgpt-*.zip ... | awk 'NR<=1')
#     if [[ -z "$PACK_ARCHIVE" ]]; then  # fallback: build a minimal archive
#
# When pack-sources.sh produced no zip, ls failed, pipefail failed the
# pipeline and the assignment aborted the script: the minimal-archive fallback
# written for exactly that case was unreachable.
#
# With the fallback reachable, its result must be checked: both zip calls end
# in `|| true`, so a failed zip reported "Pack Complete" for an archive that did
# not exist. And `$(mix compile || true)` dropped the exit status, so a compile
# error was reported to ChatGPT as "Compilation | CLEAN".
#
# Runs in a throwaway git repository with no pack-sources.sh next to the
# script; `mix` is a stub on PATH. --no-open keeps Finder and the browser shut.

set -uo pipefail

# A git hook exports these; the fixture repository must not inherit them, or
# `git add -A` and `commit` below would write into the calling repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/chatgpt-status-pack.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

if ! command -v zip >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1; then
  echo "FAIL: zip and unzip are required by the script under test" >&2
  exit 1
fi

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
REPO="$SANDBOX/repo"
mkdir -p "$REPO/scripts" "$REPO/apps/demo/lib" "$SANDBOX/bin"
cp "$TARGET" "$REPO/scripts/chatgpt-status-pack.sh"
# mix stub: `mix compile` fails like a compile error when COMPILE_FAILS=1.
cat > "$SANDBOX/bin/mix" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "compile" && "${COMPILE_FAILS:-0}" == "1" ]]; then
  echo "error: undefined function foo/0"
  exit 1
fi
exit 0
EOF
chmod +x "$SANDBOX/bin/mix"
# zip stub for the no-archive case: writes nothing and fails.
mkdir -p "$SANDBOX/nozip"
printf '#!/usr/bin/env bash\nexit 12\n' > "$SANDBOX/nozip/zip"
chmod +x "$SANDBOX/nozip/zip"

for f in CLAUDE.md AGENTS.md README.md; do printf '# %s\n' "$f" > "$REPO/$f"; done
printf 'defmodule Stub.MixProject do\nend\n' > "$REPO/mix.exs"
printf 'defmodule Demo do\nend\n' > "$REPO/apps/demo/lib/demo.ex"
git -C "$REPO" init -q
git -C "$REPO" add -A
git -C "$REPO" -c user.email=test@example.invalid -c user.name=test \
  -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -qm "fixture"

printf '\nset -e assignment: chatgpt-status-pack.sh\n\n'

printf 'pack-sources.sh produces no zip\n'
out="$(cd "$REPO" && env -u GITLAB_TOKEN PATH="$SANDBOX/bin:$PATH" \
  bash "$REPO/scripts/chatgpt-status-pack.sh" --no-open 2>&1)" && rc=0 || rc=$?

if [[ "$out" == *"didn't produce a zip, creating minimal archive"* ]]; then
  pass "the minimal-archive fallback is reached"
else
  fail "fallback unreachable (aborted at PACK_ARCHIVE?); rc=$rc tail: $(tail -2 <<<"$out")"
fi

archive="$(ls "$REPO"/.pack/prismatic-status-*.zip 2>/dev/null | head -1)"
# Listing captured first: `unzip -l | grep -q` under pipefail fails when grep
# exits early and unzip takes SIGPIPE.
listing="$([[ -n "$archive" ]] && unzip -l "$archive" 2>/dev/null)"
if [[ "$listing" == *"PROJECT_STATUS.md"* && "$listing" == *"CLAUDE.md"* ]]; then
  pass "the fallback archive holds the status file and the key files"
else
  fail "no fallback archive with PROJECT_STATUS.md and CLAUDE.md"
fi

if [[ "$rc" -eq 0 && "$out" == *"ChatGPT PROJECT STATUS Pack Complete"* ]]; then
  pass "the script completes and exits 0"
else
  fail "expected completion and exit 0; rc=$rc"
fi

status="$(cat "$REPO"/.pack/PROJECT_STATUS.md 2>/dev/null)"
if [[ "$status" == *"| Compilation | CLEAN |"* ]]; then
  pass "a clean compile is reported as CLEAN"
else
  fail "clean compile misreported: $(grep Compilation <<<"$status")"
fi

# ── 2. A compile error is not CLEAN ────────────────────────────────────────
printf 'mix compile fails\n'
rm -rf "$REPO/.pack"
out="$(cd "$REPO" && env -u GITLAB_TOKEN COMPILE_FAILS=1 PATH="$SANDBOX/bin:$PATH" \
  bash "$REPO/scripts/chatgpt-status-pack.sh" --no-open 2>&1)" && rc=0 || rc=$?
status="$(cat "$REPO"/.pack/PROJECT_STATUS.md 2>/dev/null)"
if [[ "$status" == *"| Compilation | FAILED (exit 1) |"* ]]; then
  pass "a compile error is reported as FAILED"
else
  fail "compile error misreported: $(grep Compilation <<<"$status")"
fi

# ── 3. No archive written ──────────────────────────────────────────────────
printf 'zip fails\n'
rm -rf "$REPO/.pack"
out="$(cd "$REPO" && env -u GITLAB_TOKEN PATH="$SANDBOX/nozip:$SANDBOX/bin:$PATH" \
  bash "$REPO/scripts/chatgpt-status-pack.sh" --no-open 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"no archive was written"* \
   && "$out" != *"Pack Complete"* ]]; then
  pass "a missing archive fails instead of reporting completion"
else
  fail "missing archive reported as complete; rc=$rc tail: $(tail -2 <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
