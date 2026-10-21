#!/usr/bin/env bash
# scripts/test/wt/test_env_delegation.sh — EPIC 4: the Worktree OS delegates to
# the canonical substrate (apps/prismatic_dev via scripts/dev/prismatic-dev).
#
#   (a) `wt env [--export]` prints exactly the lines derived from
#       `dev.env --format json`; a failing launcher makes `wt env` fail with the
#       cause (mutation guard: no hidden bash fallback);
#   (b) `wt status` runs under `env -i` and prints a STATE line;
#   (c) `wt status --format json` parses and carries a valid state;
#   (d) `wt new` writes readiness.json with the design's keys;
#   (e) the STATE machine walks NEEDS_FULL_VALIDATION → STALE →
#       PARTIALLY_VALIDATED → READY → STALE → CACHE_CORRUPT_RECOVERABLE;
#   (f) the scripts/worktree-env.sh facade still exports the env.
set -uo pipefail

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
NC=$'\033[0m'
PASS=0
FAIL=0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_REPO="$(cd "$SCRIPT_DIR/../../.." && pwd)"
# shellcheck source=fixture.sh
source "$SCRIPT_DIR/fixture.sh"

ok()   { printf '  %s✓%s %s\n' "$GREEN" "$NC" "$1"; PASS=$((PASS + 1)); }
bad()  { printf '  %s✗%s %s\n' "$RED" "$NC" "$1" >&2; FAIL=$((FAIL + 1)); }
check() { local name="$1"; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required" >&2
  exit 1
fi
if [[ ! -x "$ORIG_REPO/scripts/dev/prismatic-dev" || ! -d "$ORIG_REPO/apps/prismatic_dev" || ! -e "$ORIG_REPO/deps" ]]; then
  echo "substrate not available in $ORIG_REPO (need scripts/dev/prismatic-dev, apps/prismatic_dev, deps)" >&2
  exit 1
fi

TMPDIR_ROOT="$(mktemp -d -t prismatic-wt-env-XXXXXX)"
trap 'rm -rf "$TMPDIR_ROOT"' EXIT
wt_fixture_setup "$TMPDIR_ROOT" "$ORIG_REPO" || exit 1
export NO_COLOR=1

# ──────────────────────────────────────────────────────────────────────────
echo "── wt new: readiness.json (d) ──"
NEW_OUT="$(cd "$TMP_REPO" && "$WT" new claude env-delegation main 2>/dev/null)"
check "wt new exits 0" [ $? -eq 0 ]
META="$(wt_fixture_meta 'claude-env-delegation-')"
check "metadata registered in the DISPOSABLE registry" test -n "$META" -a -f "$META"
if [[ -z "$META" ]]; then
  echo "ABORT: wt new did not register inside $TMP_REPO — refusing to continue (real registry at risk)" >&2
  exit 1
fi
WT_ID="$(jq -r '.id' "$META")"
WT_PATH="$(jq -r '.path' "$META")"
READINESS="$TMP_REPO/tmp/worktrees/$WT_ID/readiness.json"
check "readiness.json written to <tmp_dir>/readiness.json" [ -f "$READINESS" ]
check "wt new printed the readiness JSON on stdout" \
  bash -c 'printf "%s" "$1" | jq -e ".schema == \"prismatic.dev.worktree-readiness/1\"" >/dev/null' _ "$NEW_OUT"
for q in '.worktree.id' '.worktree.path' '.worktree.branch' '.worktree.base_branch' '.base_sha' \
         '.cache.status == "miss"' '.cache.artifact == null' '.cache.materialization_ms == 0' \
         '.build.private_path' '.build.ready == false' '.validation.reusable_nodes == 0'; do
  check "readiness: $q" jq -e "$q" "$READINESS" >/dev/null
done
check "readiness.build.private_path follows the launcher rule <main>/tmp/worktrees/<id>/_build" \
  [ "$(jq -r '.build.private_path' "$READINESS")" == "$TMP_REPO/tmp/worktrees/$WT_ID/_build" ]
check "readiness.base_sha == metadata base_commit" \
  [ "$(jq -r '.base_sha' "$READINESS")" == "$(jq -r '.base_commit' "$META")" ]

# ──────────────────────────────────────────────────────────────────────────
# P4.2: `wt new` restores a compatible build seed when one has been
# published, using the build_seed_key computed by `dev.fingerprint` on the
# fresh checkout (excludes source_tree — computable before `deps/` exists).
# Isolated PRISMATIC_CACHE_ROOT so this never touches the real user cache.
echo "── wt new: cache seed restore (P4.2) ──"
CACHE_ROOT="$TMPDIR_ROOT/cache-root"
mkdir -p "$CACHE_ROOT"

# Filter out Mix compile chatter the launcher may write to stdout, same as
# _wt_substrate does — this call bypasses that helper deliberately (it needs
# PRISMATIC_CACHE_ROOT threaded through, which _wt_substrate has no option
# for), so it must apply the same payload filter itself.
FP_JSON="$(cd "$WT_PATH" && PRISMATIC_CACHE_ROOT="$CACHE_ROOT" "$ORIG_REPO/scripts/dev/prismatic-dev" dev.fingerprint --format json 2>/dev/null | grep -E '^\{')"
SEED_KEY="$(printf '%s' "$FP_JSON" | jq -r '.build_seed_key')"
check "build_seed_key is a non-empty hex string" bash -c '[[ "$1" =~ ^[0-9a-f]{16,}$ ]]' _ "$SEED_KEY"

# A seed is one env's build directory (`lib/...`, Provenance.build_dir/1);
# `wt new` restores it into <build root>/<env> (#2077).
SEED_SRC="$TMPDIR_ROOT/seed-src"
mkdir -p "$SEED_SRC/lib/fixture_app/ebin"
echo "fixture-beam-payload" > "$SEED_SRC/lib/fixture_app/ebin/Elixir.Fixture.beam"
PUBLISH_OUT="$(cd "$WT_PATH" && PRISMATIC_CACHE_ROOT="$CACHE_ROOT" "$ORIG_REPO/scripts/dev/prismatic-dev" dev.cache publish \
  --kind beam-build-seed --key "$SEED_KEY" --src "$SEED_SRC" --level LOCAL_VALIDATED --format json 2>/dev/null | grep -E '^\{')"
check "seed publish succeeds" bash -c 'printf "%s" "$1" | jq -e ".result" >/dev/null' _ "$PUBLISH_OUT"

SEED_NEW_OUT="$(cd "$TMP_REPO" && PRISMATIC_CACHE_ROOT="$CACHE_ROOT" "$WT" new claude cache-seed-hit main 2>/dev/null)"
check "wt new (with warm cache) exits 0" [ $? -eq 0 ]
SEED_META="$(wt_fixture_meta 'claude-cache-seed-hit-')"
if [[ -z "$SEED_META" ]]; then
  echo "ABORT: cache-seed-hit worktree did not register — refusing to continue" >&2
  exit 1
fi
SEED_WT_ID="$(jq -r '.id' "$SEED_META")"
SEED_READINESS="$TMP_REPO/tmp/worktrees/$SEED_WT_ID/readiness.json"
check "seed readiness.json exists" [ -f "$SEED_READINESS" ]
check "readiness: cache.status == hit (published seed matched)" \
  [ "$(jq -r '.cache.status' "$SEED_READINESS")" == "hit" ]
check "readiness: cache.materialization is clone/reflink/copy" \
  bash -c '[[ "$1" =~ ^(clone|reflink|copy)$ ]]' _ "$(jq -r '.cache.materialization' "$SEED_READINESS")"
check "readiness: build.ready == true on a cache hit" \
  [ "$(jq -r '.build.ready' "$SEED_READINESS")" == "true" ]
check "restored build payload is actually on disk (materialize really ran)" \
  [ -f "$TMP_REPO/tmp/worktrees/$SEED_WT_ID/_build/dev/lib/fixture_app/ebin/Elixir.Fixture.beam" ]
check "seed restored into <root>/dev, never into the flat <root>/lib (#2077)" \
  [ ! -e "$TMP_REPO/tmp/worktrees/$SEED_WT_ID/_build/lib" ]

# ──────────────────────────────────────────────────────────────────────────
echo "── wt env delegates to dev.env (a) ──"
# Expected lines, built from the substrate's JSON — NOT from any bash math.
ENV_JSON="$(cd "$WT_PATH" && "$WT_PATH/scripts/dev/prismatic-dev" dev.env --format json 2>/dev/null | tail -n 1)"
check "substrate answers dev.env --format json in the worktree" bash -c 'printf "%s" "$1" | jq -e .worktree_id >/dev/null' _ "$ENV_JSON"
EXPECTED="$(printf '%s' "$ENV_JSON" | jq -r '
  "PRISMATIC_WORKTREE_ID=\(.worktree_id)",
  "PRISMATIC_WORKTREE_PATH=\(.repo_root)",
  "PRISMATIC_WORKTREE_BRANCH=\(.branch)",
  "PRISMATIC_LOG_DIR=\(.log_dir)",
  "PRISMATIC_TMP_DIR=\(.tmp_dir)",
  "PRISMATIC_CACHE_DIR=\(.cache_dir)",
  "PRISMATIC_TEST_DB_SUFFIX=\(.test_db_suffix)",
  "MIX_TEST_PARTITION=\(.test_db_suffix)",
  "MIX_BUILD_ROOT=\(.build_path)",
  "PORT=\(.phx_port)",
  "PHX_PORT=\(.phx_port)",
  "LIVE_RELOAD_PORT=\(.live_reload_port)"')"
ACTUAL="$(cd "$WT_PATH" && "$WT" env 2>/dev/null)"
if [[ "$ACTUAL" == "$EXPECTED" ]]; then
  ok "wt env == lines derived from dev.env JSON (12 variables, same order)"
else
  bad "wt env differs from dev.env JSON"
  diff <(printf '%s\n' "$EXPECTED") <(printf '%s\n' "$ACTUAL") >&2 || true
fi
ACTUAL_EXPORT="$(cd "$WT_PATH" && "$WT" env --export 2>/dev/null)"
check "wt env --export == same lines prefixed with 'export '" \
  [ "$ACTUAL_EXPORT" == "$(printf '%s\n' "$EXPECTED" | sed 's/^/export /')" ]
check "wt env values match the registry (id)" [ "$(printf '%s\n' "$ACTUAL" | sed -n 's/^PRISMATIC_WORKTREE_ID=//p')" == "$WT_ID" ]
check "wt env MIX_BUILD_ROOT is the private build root" \
  [ "$(printf '%s\n' "$ACTUAL" | sed -n 's/^MIX_BUILD_ROOT=//p')" == "$TMP_REPO/tmp/worktrees/$WT_ID/_build" ]
check "wt env never emits MIX_BUILD_PATH (it merges dev and test, #2077)" \
  bash -c '! printf "%s\n" "$1" | grep -q "^MIX_BUILD_PATH="' _ "$ACTUAL"
check "wt env output carries no Mix compile chatter" \
  bash -c '! printf "%s\n" "$1" | grep -qvE "^[A-Z_][A-Z0-9_]*="' _ "$ACTUAL"

echo "── mutation guard: failing launcher ⇒ wt env fails, names the cause, no fallback ──"
STUB="$TMPDIR_ROOT/failing-launcher"
printf '#!/usr/bin/env bash\necho "stub launcher: elixir is not installed" >&2\nexit 7\n' > "$STUB"
chmod +x "$STUB"
STUB_OUT="$TMPDIR_ROOT/stub.out"; STUB_ERR="$TMPDIR_ROOT/stub.err"
( cd "$WT_PATH" && PRISMATIC_DEV_LAUNCHER="$STUB" "$WT" env --export >"$STUB_OUT" 2>"$STUB_ERR" )
rc=$?
check "wt env exits non-zero when the launcher fails (rc=$rc)" [ "$rc" -ne 0 ]
check "stderr names the cause from the launcher" grep -q 'stub launcher: elixir is not installed' "$STUB_ERR"
check "stderr states there is no fallback" grep -q 'no fallback' "$STUB_ERR"
check "stdout is empty (no bash-computed env leaked)" [ ! -s "$STUB_OUT" ]
check "no PRISMATIC_WORKTREE_ID anywhere in the failed output" bash -c '! grep -q PRISMATIC_WORKTREE_ID "$1" "$2"' _ "$STUB_OUT" "$STUB_ERR"

# A launcher that is missing on disk must fail the same way.
( cd "$WT_PATH" && PRISMATIC_DEV_LAUNCHER="$TMPDIR_ROOT/does-not-exist" "$WT" env >"$STUB_OUT" 2>"$STUB_ERR" )
check "missing launcher ⇒ wt env fails" [ $? -ne 0 ]
check "missing launcher ⇒ cause names the path" grep -q 'launcher missing' "$STUB_ERR"

# Static guard: the old bash computation is gone from operations.sh.
check "operations.sh no longer computes ports/suffix itself" \
  bash -c '! grep -qE "wt_port_phx|wt_port_live_reload|tr -c .a-zA-Z0-9." "$1"' _ "$ORIG_REPO/scripts/wt/operations.sh"

echo "── _wt_launcher fallback: worktree missing its own copy uses the main repo's ──"
# AI-review P1: _wt_launcher's third preference — the main repo's launcher,
# used when the CURRENT checkout has no scripts/dev/prismatic-dev of its own
# (e.g. a linked worktree checked out before that script existed, or one that
# simply never copied it) — had no test coverage. Simulate exactly that: a
# properly-registered worktree (via `wt new`, like every other worktree in
# this suite — a raw `git worktree add` would leave it unregistered and `wt
# env` fails earlier, on registry lookup, before ever reaching _wt_launcher)
# with scripts/dev/ removed afterwards, so resolution must fall through
# PRISMATIC_DEV_LAUNCHER (unset) and "own checkout" (missing) to land on
# wt_repo_root's copy.
FALLBACK_NEW_OUT="$(cd "$TMP_REPO" && "$WT" new claude no-own-launcher main 2>/dev/null)"
check "fallback fixture: wt new exits 0" [ $? -eq 0 ]
FALLBACK_META="$(wt_fixture_meta 'claude-no-own-launcher-')"
check "fallback fixture registered" test -n "$FALLBACK_META" -a -f "$FALLBACK_META"
FALLBACK_WT="$(jq -r '.path' "$FALLBACK_META")"
check "fallback fixture worktree exists on disk" [ -e "$FALLBACK_WT/.git" ]

rm -rf "$FALLBACK_WT/scripts/dev"
check "fallback fixture has no scripts/dev/prismatic-dev of its own" [ ! -e "$FALLBACK_WT/scripts/dev/prismatic-dev" ]

FALLBACK_LAUNCHER_OUT="$(cd "$FALLBACK_WT" && bash -c '
  source "$1/scripts/wt/lib.sh"
  source "$1/scripts/wt/operations.sh"
  _wt_launcher
' _ "$FALLBACK_WT" 2>/dev/null)"
check "_wt_launcher falls back to the main repo's launcher" \
  [ "$FALLBACK_LAUNCHER_OUT" == "$TMP_REPO/scripts/dev/prismatic-dev" ]
check "the resolved fallback launcher actually exists and is executable" \
  [ -x "$FALLBACK_LAUNCHER_OUT" ]

# The fallback launcher must be genuinely usable, not just resolvable: `wt env`
# from inside the worktree missing its own copy should still succeed end to end.
FALLBACK_WT_ENV_OUT="$(cd "$FALLBACK_WT" && "$WT" env 2>"$STUB_ERR")"
fallback_env_rc=$?
check "wt env succeeds from a worktree with no own launcher copy (rc=$fallback_env_rc)" \
  [ "$fallback_env_rc" -eq 0 ]
check "wt env output via the fallback launcher carries MIX_BUILD_ROOT" \
  bash -c 'printf "%s\n" "$1" | grep -q "^MIX_BUILD_ROOT="' _ "$FALLBACK_WT_ENV_OUT"

# ──────────────────────────────────────────────────────────────────────────
echo "── wt status (b, c) ──"
STATUS_OUT="$(cd "$WT_PATH" && env -i PATH="$PATH" HOME="$HOME" "$WT" status --no-fingerprint 2>/dev/null)"
check "wt status runs under env -i" [ $? -eq 0 ]
check "prints a STATE line" bash -c 'printf "%s\n" "$1" | grep -qE "^STATE: +(READY|STALE|PARTIALLY_VALIDATED|NEEDS_FULL_VALIDATION|CACHE_CORRUPT_RECOVERABLE)$"' _ "$STATUS_OUT"
for label in 'Worktree:' 'Base:' 'Branch:' 'HEAD:' 'Build path:' 'Fingerprint key:' 'Changed files:' 'Claimed paths:' 'Last validation:'; do
  check "prints '$label'" bash -c 'printf "%s\n" "$1" | grep -q "^$2"' _ "$STATUS_OUT" "$label"
done
check "fresh worktree (no build dir) ⇒ NEEDS_FULL_VALIDATION" bash -c 'printf "%s\n" "$1" | grep -q "^STATE: *NEEDS_FULL_VALIDATION$"' _ "$STATUS_OUT"

STATUS_JSON="$(cd "$WT_PATH" && "$WT" status --no-fingerprint --format json 2>/dev/null)"
check "wt status --format json parses" bash -c 'printf "%s" "$1" | jq -e . >/dev/null' _ "$STATUS_JSON"
check "json.state is a valid state" bash -c 'printf "%s" "$1" | jq -e ".state | IN(\"READY\",\"STALE\",\"PARTIALLY_VALIDATED\",\"NEEDS_FULL_VALIDATION\",\"CACHE_CORRUPT_RECOVERABLE\")" >/dev/null' _ "$STATUS_JSON"
check "json.worktree.id == registered id" [ "$(printf '%s' "$STATUS_JSON" | jq -r '.worktree.id')" == "$WT_ID" ]
check "json.build.private_path == readiness private_path" \
  [ "$(printf '%s' "$STATUS_JSON" | jq -r '.build.private_path')" == "$(jq -r '.build.private_path' "$READINESS")" ]
check "json.fingerprint.key == skipped with --no-fingerprint" [ "$(printf '%s' "$STATUS_JSON" | jq -r '.fingerprint.key')" == "skipped" ]
check "wt status --format json works with explicit id from the main repo" \
  bash -c 'cd "$1" && "$2" status "$3" --no-fingerprint --format json 2>/dev/null | jq -e .state >/dev/null' _ "$TMP_REPO" "$WT" "$WT_ID"

# Timing budget: < 2 s without fingerprint (the substrate is never compiled here).
t0=$(date +%s); ( cd "$WT_PATH" && "$WT" status --no-fingerprint >/dev/null 2>&1 ); t1=$(date +%s)
check "wt status --no-fingerprint finishes in < 2 s ($((t1 - t0))s)" [ $((t1 - t0)) -lt 2 ]

# ──────────────────────────────────────────────────────────────────────────
echo "── STATE machine (e) ──"
state_now() { ( cd "$WT_PATH" && "$WT" status --no-fingerprint --format json 2>/dev/null | jq -r '.state' ); }
BUILD_DIR="$TMP_REPO/tmp/worktrees/$WT_ID/_build"
EVID_DIR="$TMP_REPO/tmp/worktrees/$WT_ID/logs/dev-validate"
TREE="$(git -C "$WT_PATH" write-tree)"
HEAD="$(git -C "$WT_PATH" rev-parse HEAD)"
write_evidence() {
  # args: file-stamp profile exit_status tree_sha
  jq -n --arg profile "$2" --argjson exit "$3" --arg tree "$4" --arg head "$HEAD" \
    --arg at "$(date -u +%Y-%m-%dT%H:%M:%S.000000Z)" \
    '{schema:"prismatic.dev.validation-evidence/2", generated_at:$at, profile:$profile,
      exit_status:$exit, tree_sha:$tree, head_sha:$head, totals:{passed:1,failed:0}, results:[]}' \
    > "$EVID_DIR/$1-$2.json"
}

# #2131: the root alone, or a legacy flat <root>/lib from before #2077, is not
# a build Mix reuses, so it must not read as built.
mkdir -p "$BUILD_DIR/lib/fixture_app"
check "bare root with a legacy flat <root>/lib ⇒ still NEEDS_FULL_VALIDATION" \
  [ "$(state_now)" == "NEEDS_FULL_VALIDATION" ]
rm -rf "$BUILD_DIR/lib"
mkdir -p "$BUILD_DIR/dev/lib"
check "env build tree <root>/dev/lib but no evidence ⇒ STALE" [ "$(state_now)" == "STALE" ]

mkdir -p "$EVID_DIR"
write_evidence "2026-01-01T00-00-01-000000Z" fast 0 "$TREE"
check "passed fast evidence for this tree ⇒ PARTIALLY_VALIDATED" [ "$(state_now)" == "PARTIALLY_VALIDATED" ]

write_evidence "2026-01-01T00-00-02-000000Z" standard 0 "$TREE"
check "passed standard evidence (still no merge/full) ⇒ PARTIALLY_VALIDATED" [ "$(state_now)" == "PARTIALLY_VALIDATED" ]

write_evidence "2026-01-01T00-00-03-000000Z" full 0 "$TREE"
check "passed full evidence for this tree ⇒ READY" [ "$(state_now)" == "READY" ]
LAST_PROFILE="$(cd "$WT_PATH" && "$WT" status --no-fingerprint --format json 2>/dev/null | jq -r '.last_validation.profile')"
check "last_validation.profile reports the newest record (full)" [ "$LAST_PROFILE" == "full" ]

write_evidence "2026-01-01T00-00-04-000000Z" full 1 "$TREE"
check "newest evidence failed ⇒ STALE (older pass does not carry)" [ "$(state_now)" == "STALE" ]
rm -f "$EVID_DIR/2026-01-01T00-00-04-000000Z-full.json"
check "back to READY after removing the failed record" [ "$(state_now)" == "READY" ]

write_evidence "2026-01-01T00-00-05-000000Z" full 0 "0000000000000000000000000000000000000000"
check "newest evidence for ANOTHER tree ⇒ STALE" [ "$(state_now)" == "STALE" ]
rm -f "$EVID_DIR/2026-01-01T00-00-05-000000Z-full.json"

echo "dirty" > "$WT_PATH/dirty.txt"
check "dirty tree ⇒ STALE even with matching evidence" [ "$(state_now)" == "STALE" ]
CHANGED="$(cd "$WT_PATH" && "$WT" status --no-fingerprint --format json 2>/dev/null | jq -r '.changed_files')"
check "changed_files counts the dirty file ($CHANGED)" [ "$CHANGED" == "1" ]
rm -f "$WT_PATH/dirty.txt"
check "clean again ⇒ READY" [ "$(state_now)" == "READY" ]

# Legacy schema/1 record (no tree_sha): matched by time against the HEAD commit.
rm -f "$EVID_DIR"/*.json
jq -n --arg at "$(date -u +%Y-%m-%dT%H:%M:%S.000000Z)" \
  '{schema:"prismatic.dev.validation-evidence/1", generated_at:$at, profile:"full", exit_status:0, totals:{}, results:[]}' \
  > "$EVID_DIR/2026-01-01T00-00-06-000000Z-full.json"
check "schema/1 record newer than HEAD commit ⇒ READY (time-matched)" [ "$(state_now)" == "READY" ]
jq -n '{schema:"prismatic.dev.validation-evidence/1", generated_at:"2000-01-01T00:00:00.000000Z", profile:"full", exit_status:0, totals:{}, results:[]}' \
  > "$EVID_DIR/2026-01-01T00-00-07-000000Z-full.json"
check "schema/1 record older than HEAD commit ⇒ STALE" [ "$(state_now)" == "STALE" ]

jq '.cache.status = "corrupt"' "$READINESS" > "$READINESS.tmp" && mv "$READINESS.tmp" "$READINESS"
check "readiness cache.status=corrupt ⇒ CACHE_CORRUPT_RECOVERABLE" [ "$(state_now)" == "CACHE_CORRUPT_RECOVERABLE" ]
jq '.cache.status = "miss"' "$READINESS" > "$READINESS.tmp" && mv "$READINESS.tmp" "$READINESS"

echo "── _wt_status_write_tree surfaces a diagnostic on failure (P1) ──"
# AI-review P1: a broken write-tree used to return the same empty string a
# clean, genuinely-treeless repo would — indistinguishable from the caller's
# side. Corrupt the real index (not the throwaway copy _wt_status_write_tree
# makes) so `git write-tree` itself fails, and confirm the failure is now
# named on stderr rather than silently swallowed.
REAL_IDX="$(git -C "$WT_PATH" rev-parse --git-dir)/index"
[[ "$REAL_IDX" == /* ]] || REAL_IDX="$WT_PATH/$REAL_IDX"
cp "$REAL_IDX" "$TMPDIR_ROOT/index.bak"
printf 'not a git index' > "$REAL_IDX"
WRITE_TREE_ERR="$TMPDIR_ROOT/write_tree.err"
WRITE_TREE_OUT="$(cd "$WT_PATH" && bash -c '
  source "$1/scripts/wt/lib.sh"
  source "$1/scripts/wt/operations.sh"
  _wt_status_write_tree "$2"
' _ "$WT_PATH" "$WT_PATH" 2>"$WRITE_TREE_ERR")"
check "_wt_status_write_tree still returns empty on a corrupt index (contract unchanged)" \
  [ -z "$WRITE_TREE_OUT" ]
check "_wt_status_write_tree now names the failure on stderr" \
  grep -qE 'write-tree:.*(corrupt index|write-tree failed)' "$WRITE_TREE_ERR"
cp "$TMPDIR_ROOT/index.bak" "$REAL_IDX"
# The state assertion below needs FRESH matching evidence for the current
# tree, not the leftover legacy schema/1 record from the "older than HEAD"
# case above (line ~245): that record's generated_at is deliberately
# 2000-01-01, so by name-based "newest" selection (_wt_status's evidence_dir
# scan sorts by the timestamp-prefixed filename) it would still be picked as
# newest and keep the state STALE — a stale FIXTURE left over from an
# earlier assertion, not a bug in the selection logic itself (that logic is
# exactly what "schema/1 record older than HEAD commit ⇒ STALE" above is
# testing). Clear the evidence dir and write one current, tree-matching,
# passed record so this block tests only what it claims to: that restoring
# the index brings the state back to READY.
rm -f "$EVID_DIR"/*.json
write_evidence "2026-01-01T00-00-08-000000Z" full 0 "$TREE"
check "index restored, worktree clean again ⇒ READY" [ "$(state_now)" == "READY" ]

rm -rf "$BUILD_DIR"
check "build dir removed ⇒ NEEDS_FULL_VALIDATION wins over everything" [ "$(state_now)" == "NEEDS_FULL_VALIDATION" ]

# ──────────────────────────────────────────────────────────────────────────
echo "── wt doctor substrate checks ──"
DOCTOR_ERR="$TMPDIR_ROOT/doctor.err"
( cd "$WT_PATH" && "$WT" doctor >/dev/null 2>"$DOCTOR_ERR" ); rc=$?
check "wt doctor passes in a healthy fixture (rc=$rc)" [ "$rc" -eq 0 ]
check "doctor: launcher present and executable" grep -q 'launcher present and executable' "$DOCTOR_ERR"
check "doctor: substrate answers dev.env" grep -q 'substrate answers dev.env' "$DOCTOR_ERR"
check "doctor: registered build path matches dev.env" grep -q 'registered build path matches dev.env' "$DOCTOR_ERR"

mkdir -p "$WT_PATH/_build"
( cd "$WT_PATH" && "$WT" doctor >/dev/null 2>"$DOCTOR_ERR" ); rc=$?
check "stray <worktree>/_build ⇒ doctor warns (rc=$rc)" [ "$rc" -eq 1 ]
check "doctor names the stray dir" grep -q "stray build dir beside the private build path: $WT_PATH/_build" "$DOCTOR_ERR"
check "doctor did not delete the stray dir" [ -d "$WT_PATH/_build" ]
rmdir "$WT_PATH/_build"

LEGACY_LIB="$TMP_REPO/tmp/worktrees/$WT_ID/_build/lib"
mkdir -p "$LEGACY_LIB"
( cd "$WT_PATH" && "$WT" doctor >/dev/null 2>"$DOCTOR_ERR" ); rc=$?
check "legacy flat <root>/lib is information only: doctor stays clean (rc=$rc)" [ "$rc" -eq 0 ]
check "doctor names the legacy flat tree" grep -q "legacy flat build tree: $LEGACY_LIB" "$DOCTOR_ERR"
check "doctor did not delete the legacy tree" [ -d "$LEGACY_LIB" ]
rmdir "$LEGACY_LIB"

( cd "$WT_PATH" && PRISMATIC_DEV_LAUNCHER="$STUB" "$WT" doctor >/dev/null 2>"$DOCTOR_ERR" ); rc=$?
check "failing launcher ⇒ doctor errors (rc=$rc)" [ "$rc" -eq 2 ]
check "doctor reports the substrate failure" grep -q 'substrate does not answer dev.env' "$DOCTOR_ERR"

( cd "$WT_PATH" && "$WT" doctor --no-substrate >/dev/null 2>"$DOCTOR_ERR" ); rc=$?
check "doctor --no-substrate skips the mix-backed checks (rc=$rc)" bash -c '[[ "$1" -eq 0 ]] && grep -q "substrate checks skipped" "$2"' _ "$rc" "$DOCTOR_ERR"

# ──────────────────────────────────────────────────────────────────────────
echo "── worktree-env.sh facade (f) ──"
# The shell still carries MIX_BUILD_PATH from an older facade: it must go.
FACADE_OUT="$(cd "$WT_PATH" && MIX_BUILD_PATH=/stale/flat/_build bash -c 'source scripts/worktree-env.sh >/dev/null 2>&1 && printf "%s|%s|%s|%s" "$PRISMATIC_WORKTREE_ID" "$MIX_BUILD_ROOT" "$PHX_PORT" "${MIX_BUILD_PATH-<unset>}"')"
check "facade exports PRISMATIC_WORKTREE_ID" [ "${FACADE_OUT%%|*}" == "$WT_ID" ]
check "facade exports MIX_BUILD_ROOT (private build root)" [ "$(printf '%s' "$FACADE_OUT" | cut -d'|' -f2)" == "$TMP_REPO/tmp/worktrees/$WT_ID/_build" ]
check "facade unsets an inherited MIX_BUILD_PATH (#2077)" [ "$(printf '%s' "$FACADE_OUT" | cut -d'|' -f4)" == "<unset>" ]
check "facade exports PHX_PORT from the substrate" [ "$(printf '%s' "$FACADE_OUT" | cut -d'|' -f3)" == "$(printf '%s' "$ENV_JSON" | jq -r '.phx_port')" ]
( cd "$WT_PATH" && bash -c 'PRISMATIC_DEV_LAUNCHER="$1" source scripts/worktree-env.sh' _ "$STUB" >/dev/null 2>&1 )
check "facade fails when the substrate fails (no fallback through the facade either)" [ $? -ne 0 ]

# ──────────────────────────────────────────────────────────────────────────
printf '\nenv-delegation summary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" == "0" ]]
