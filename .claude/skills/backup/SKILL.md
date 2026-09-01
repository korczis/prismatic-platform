---
name: backup
description: "Create a validated backup checkpoint of already-committed work: annotated backup/ tag with a generated changelog, branch push, separate tag push — never commits, never bypasses gates."
argument-hint: "[context note]"
---

# /backup — Tag and push a committed checkpoint

Follow `CLAUDE.md`. Invocation of this skill is explicit user consent to push
the current branch, create an annotated `backup/*` tag, and push that tag —
never a force-push, never a commit, and none of this when a check below fails.
Do not ask for confirmation again once invoked. An optional argument
(`/backup <context>`) is free-text context to include in the tag body under
`Context:` — it never replaces the generated changelog.

This skill NEVER creates commits. In this repository only `/commit` commits
(the commit gate runs 15-25 minutes and requires a GitLab issue reference —
out of scope here). `/backup` tags and pushes what is already committed.

Boundaries with neighbouring skills:

- `/wip` = quick local checkpoint commit (sentinel bypass, never pushed).
- `/backup` = tag + push of already-committed state. No overlap.
- NEVER run `mix backup` — that alias is `prismatic.archive --upload s3`
  (an S3 archive upload), unrelated to this checkpoint workflow.

## 1. Preflight

Run `./scripts/backup preflight` and parse its `key=value` lines. If it
fails (not inside a Git repository), stop and report that plainly.

Abort — no push, no tag — and report why, if:
- `detached=true`
- `merge_in_progress=true`, `rebase_in_progress=true`, or
  `cherry_pick_in_progress=true`

Otherwise report the worktree (`repo_root`) and `branch` in the final
report regardless of outcome. This command only ever touches the current
worktree — never switch branches, never touch another worktree.

## 2. Committed-work-only guard

If `preflight` reported `clean=false`, STOP. Report:

```
Backup aborted: working tree has uncommitted changes.
Run /commit first — /backup never commits.
```

Do not stage, stash, or commit anything. Resume only after the user has
committed and re-invoked `/backup`.

## 3. Protected-branch guard

Run `./scripts/backup protected-branch "$branch"`. If it exits 0, stop
immediately with exactly:

```
Backup aborted: current branch is protected.
Create/switch to a feature branch or worktree first.
```

Do not create or switch to a branch automatically.

## 4. Secret check

Run `./scripts/backup secret-scan`. It scans the working tree, so it flags
credential-shaped files even when untracked. If it exits non-zero, stop.
Report only the listed file paths and that they look credential-shaped —
never their contents. Do not add anything to `.gitignore` automatically.

This check matches filename shapes only (`.env`, `*.pem`, `id_rsa*`, ...);
it does NOT inspect file contents, so a secret embedded in an ordinary file
passes it. It narrows, never replaces, your own review of what is being
checkpointed.

## 5. Anything to back up?

Find the last backup tag: `git tag -l 'backup/*' --sort=-creatordate | head -n1`.
If it exists and `git rev-list -n1 <tag>` equals `preflight`'s `head`, this
is a normal no-op, not an error — report that HEAD is already tagged and
stop here.

## 6. Changelog

Build the changelog from committed history, not from a diff review:

```sh
git log <last-backup-tag>..HEAD --oneline     # or: git log -10 --oneline
git diff --stat <last-backup-tag>..HEAD       # omit when no backup tag exists
```

Use only the categories that actually apply: `Added`, `Changed`, `Fixed`,
`Tests`, `Docs`, `Tooling`, `Removed`. Describe actual changes drawn from
those commits — do not invent entries.

## 7. Push the branch

If `preflight` reported a non-empty `upstream`, run `git push`. Otherwise
run `git push -u "$remote" "$branch"` using `preflight`'s `remote`. Never
`--force` or `--force-with-lease` here. If the push fails, stop and report
the local commit SHA plus the push error — do not create or push a tag
pretending the backup is complete.

## 8. Annotated tag

Get a name: `./scripts/backup tag-name`.

Write the tag body to a file created with `mktemp` **outside** the
worktree (the same reasoning as the `/handover` skill: a draft file inside
the repo would pollute captured Git state), containing:

```
Backup checkpoint

Date: <ISO 8601 UTC timestamp>
Branch: <branch>
Commit: <full SHA from preflight's head>
Worktree: <repo_root>

Summary:
<one or two sentences>

Changes:
<the changelog from step 6>

Validation:
<one line per check actually run in THIS session, e.g.
 "- mix check.precommit: PASS", or "- not run">
```

The `Validation:` block states honestly which checks ran in this session.
When none ran, write `- not run`. Never claim a gate that did not run —
in this repository, gates that lie are worse than no gates.

Include a `Context:` line with the `/backup` argument, verbatim, only if
one was given. Never include API keys, passwords, environment variable
values, credentials, or a full environment dump.

Run `./scripts/backup create-tag "<name>" "<message-file>"`, then delete
the temporary file. If tag creation fails, report that the branch commit
may already be pushed (from step 7) but the checkpoint is not tagged — do
not push a tag.

## 9. Push the tag

Run `./scripts/backup push-tag "$remote" "<name>"`. Never `git push
--tags`. If this fails, report plainly: commit pushed, tag exists locally,
tag push failed. Do not claim the backup is fully remote when it isn't.

## 10. Verify

`git rev-parse HEAD`, `git rev-list -n1 "<name>"` (should match), and
`git status --short` (should still be empty).

## 11. Final report

```
Backup created

Branch:
Worktree:
Commit:
Tag:
Remote:
```

Then: the changelog from step 6 (same content as the tag); validation
results as `PASS <command>` for commands actually run in this session, or
`not run`; remote state as `commit pushed: yes/no` and `tag pushed: yes/no`;
and whether the working tree is still clean afterward.
