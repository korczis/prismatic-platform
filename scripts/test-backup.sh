#!/bin/sh
# Smoke tests for scripts/backup — the deterministic primitives behind the
# /backup skill. Everything runs against a throwaway temp repo plus a
# throwaway *bare* repo (reached via file://) standing in for the remote;
# nothing here ever touches the real prismatic repository or GitLab. The
# temp root's name deliberately contains a space to catch quoting bugs.
set -eu

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
backup=$script_dir/backup
tmp_parent=${TMPDIR:-/tmp}
tmp_root=$(mktemp -d "${tmp_parent%/}/prismatic ai-protocol.XXXXXX")
tmp_root=$(CDPATH='' cd -- "$tmp_root" && pwd -P)
trap 'rm -rf "$tmp_root"' EXIT HUP INT TERM

fail() {
  echo "test-backup: $*" >&2
  exit 1
}

# --- fixture: a bare "remote" reached via file:// plus a working repo ---

remote=$tmp_root/remote.git
git init -q --bare "$remote"

repo=$tmp_root/repo
git init -q "$repo"
git -C "$repo" config user.name "Backup CLI Test"
git -C "$repo" config user.email "backup-cli@example.invalid"
git -C "$repo" remote add origin "file://$remote"
git -C "$repo" commit -q --allow-empty -m "chore: initialize fixture"
git -C "$repo" checkout -q -b feature/test
git -C "$repo" push -q -u origin feature/test

git_dir=$(git -C "$repo" rev-parse --git-dir)
case "$git_dir" in
  /*) : ;;
  *) git_dir="$repo/$git_dir" ;;
esac

# --- usage error ---

rc=0
"$backup" 2> /dev/null || rc=$?
[ "$rc" -eq 2 ] || fail "usage error should exit 2, got $rc"

# --- preflight: not a Git repository ---

outside=$tmp_root/not-a-repo
mkdir -p "$outside"
rc=0
(cd "$outside" && "$backup" preflight) 2> /dev/null || rc=$?
[ "$rc" -eq 2 ] || fail "preflight outside a Git repository should exit 2, got $rc"

# --- preflight: clean tree on a normal branch with upstream ---

out=$(cd "$repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "branch=feature/test" || fail "preflight: wrong branch"
printf '%s\n' "$out" | grep -Fxq "detached=false" || fail "preflight: expected not detached"
printf '%s\n' "$out" | grep -Fxq "clean=true" || fail "preflight: expected clean tree"
printf '%s\n' "$out" | grep -Fxq "remote=origin" || fail "preflight: wrong remote"
printf '%s\n' "$out" | grep -Fq "upstream=origin/feature/test" || fail "preflight: wrong upstream"
printf '%s\n' "$out" | grep -Fxq "merge_in_progress=false" || fail "preflight: false positive merge"
printf '%s\n' "$out" | grep -Fxq "rebase_in_progress=false" || fail "preflight: false positive rebase"
printf '%s\n' "$out" | grep -Fxq "cherry_pick_in_progress=false" ||
  fail "preflight: false positive cherry-pick"

# --- preflight: dirty tree ---

echo "x" > "$repo/dirty.txt"
out=$(cd "$repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "clean=false" || fail "preflight: expected dirty tree"
rm -f "$repo/dirty.txt"

# --- preflight: detached HEAD ---

detached_repo=$tmp_root/detached
git clone -q --branch feature/test "file://$remote" "$detached_repo"
git -C "$detached_repo" config user.name "Backup CLI Test"
git -C "$detached_repo" config user.email "backup-cli@example.invalid"
commit=$(git -C "$detached_repo" rev-parse HEAD)
git -C "$detached_repo" checkout -q "$commit"
out=$(cd "$detached_repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "detached=true" || fail "preflight: expected detached=true"
printf '%s\n' "$out" | grep -Fxq "branch=" || fail "preflight: expected empty branch when detached"

# --- preflight: merge / rebase / cherry-pick in progress (simulated via markers) ---

: > "$git_dir/MERGE_HEAD"
out=$(cd "$repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "merge_in_progress=true" ||
  fail "preflight: expected merge_in_progress=true"
rm -f "$git_dir/MERGE_HEAD"

mkdir -p "$git_dir/rebase-merge"
out=$(cd "$repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "rebase_in_progress=true" ||
  fail "preflight: expected rebase_in_progress=true"
rmdir "$git_dir/rebase-merge"

: > "$git_dir/CHERRY_PICK_HEAD"
out=$(cd "$repo" && "$backup" preflight)
printf '%s\n' "$out" | grep -Fxq "cherry_pick_in_progress=true" ||
  fail "preflight: expected cherry_pick_in_progress=true"
rm -f "$git_dir/CHERRY_PICK_HEAD"

# --- protected-branch ---

if (cd "$repo" && "$backup" protected-branch main); then
  :
else
  fail "protected-branch: 'main' should be treated as protected"
fi

if (cd "$repo" && "$backup" protected-branch feature/x); then
  fail "protected-branch: 'feature/x' should not be treated as protected"
fi

# --- secret-scan: clean vs. a staged .env plus an untracked id_rsa_test ---

out=$(cd "$repo" && "$backup" secret-scan) || fail "secret-scan: unexpected failure on a clean tree"
[ -z "$out" ] || fail "secret-scan: false positive on a clean tree"

printf 'SECRET=1\n' > "$repo/.env"
git -C "$repo" add .env
: > "$repo/id_rsa_test"
rc=0
out=$(cd "$repo" && "$backup" secret-scan) || rc=$?
[ "$rc" -eq 1 ] || fail "secret-scan: expected exit 1 with planted secrets, got $rc"
printf '%s\n' "$out" | grep -Fxq ".env" || fail "secret-scan: did not report the staged .env"
printf '%s\n' "$out" | grep -Fxq "id_rsa_test" ||
  fail "secret-scan: did not report the untracked id_rsa_test"
git -C "$repo" rm -q --cached .env
rm -f "$repo/.env" "$repo/id_rsa_test"

# keystore-class and dotfile-credential globs are covered too
: > "$repo/client.p12"
: > "$repo/.npmrc"
rc=0
out=$(cd "$repo" && "$backup" secret-scan) || rc=$?
[ "$rc" -eq 1 ] || fail "secret-scan: expected exit 1 with keystore-class files, got $rc"
printf '%s\n' "$out" | grep -Fxq "client.p12" || fail "secret-scan: did not report client.p12"
printf '%s\n' "$out" | grep -Fxq ".npmrc" || fail "secret-scan: did not report .npmrc"
rm -f "$repo/client.p12" "$repo/.npmrc"

# --- tag-name: backup/ prefix and collision bump to -2 ---
# Retried because the timestamped base changes if the clock crosses a second
# boundary between the two calls; one clean same-second pair is enough.

bumped=""
attempt=1
while [ "$attempt" -le 3 ]; do
  name1=$(cd "$repo" && "$backup" tag-name)
  case "$name1" in
    backup/*) : ;;
    *) fail "tag-name: '$name1' does not start with backup/" ;;
  esac
  git -C "$repo" tag -a "$name1" -m "seed"
  name2=$(cd "$repo" && "$backup" tag-name)
  git -C "$repo" tag -d "$name1" > /dev/null
  if [ "$name2" = "$name1-2" ]; then
    bumped=yes
    break
  fi
  attempt=$((attempt + 1))
done
[ "$bumped" = yes ] || fail "tag-name: never produced the -2 suffix while the base tag existed"

# --- create-tag / push-tag round trip, refusal to overwrite, exactly one tag ---

msg=$tmp_root/message.txt
cat > "$msg" << 'EOF'
Backup checkpoint

Date: 2026-09-01T00:00:00Z
Branch: feature/test
Commit: (test)
Worktree: (test)

Summary:
Smoke-test tag.
EOF

git -C "$repo" tag -a "backup/decoy-local-only" -m "decoy that must never be pushed"

tag_name=$(cd "$repo" && "$backup" tag-name)
(cd "$repo" && "$backup" create-tag "$tag_name" "$msg") || fail "create-tag: failed to create the tag"

git -C "$repo" cat-file -t "refs/tags/$tag_name" | grep -Fxq "tag" ||
  fail "create-tag: ref is not an annotated tag object"

(cd "$repo" && "$backup" push-tag origin "$tag_name" 2> /dev/null) || fail "push-tag: failed to push"

remote_tags=$(git -C "$remote" tag -l)
printf '%s\n' "$remote_tags" | grep -Fxq "$tag_name" || fail "push-tag: tag missing on the remote"
[ "$(printf '%s\n' "$remote_tags" | grep -c .)" -eq 1 ] ||
  fail "push-tag: expected exactly one tag on the remote, got: $remote_tags"

local_target=$(git -C "$repo" rev-list -n1 "$tag_name")
remote_target=$(git -C "$remote" rev-list -n1 "$tag_name")
[ "$local_target" = "$remote_target" ] || fail "push-tag: remote tag points at a different commit"

if (cd "$repo" && "$backup" create-tag "$tag_name" "$msg" 2> /dev/null); then
  fail "create-tag: must refuse to overwrite an existing tag"
fi

# push-tag must propagate a push failure, never mask it.
if (cd "$repo" && "$backup" push-tag "$tmp_root/no such remote.git" "$tag_name" 2> /dev/null); then
  fail "push-tag: pushing to a nonexistent remote must fail"
fi

echo "backup CLI smoke tests passed"
