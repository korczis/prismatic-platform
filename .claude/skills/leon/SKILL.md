---
name: leon
description: Directory cleanup hub — scouts, risk-assesses, and safely deletes build artifacts, caches, and clutter. Use when asked to clean up a directory, reclaim disk space, or check whether files are safe to delete before removing them.
argument-hint: "[scout|analyze|hit|clean|protect|status] [target-dir]"
---

# /leon — Directory Cleanup Hub

Surgical elimination of build artifacts, caches, and clutter, with a mandatory look-before-you-cut
step. Never deletes anything without first classifying risk.

## Subcommand Routing

`$1` = mode, `$2` = target directory (default: `.`).

| Mode | What it does | Modifies files? |
|------|---------------|------------------|
| `scout` (default) | Survey target, list elimination candidates by size/category | No |
| `analyze` | Deep context pass (absorbed from the former `matylda` skill) — dependency, git-history, and temporal-value check on the scout candidates | No |
| `hit` | Quick strike: delete Priority-1/2 candidates that `analyze` cleared | Only with `--execute` |
| `clean` | Deep pass: duplicate detection + orphaned-file check, writes a recovery manifest | Only with `--execute` |
| `protect` | Write a `.leonignore` with the protected patterns below | Yes (creates the ignore file only) |
| `status` | Show `.leon/` history and cumulative stats | No |

**Rule**: `hit` and `clean` MUST be preceded by `analyze` on the same candidate set. A candidate
that `analyze` flags MEDIUM/HIGH/FORBIDDEN is excluded from deletion regardless of mode.

## Never Eliminate

`.git/`, `.env*`, `*.key`, `*.pem`, `config/`, `priv/`, `.claude/`, `.aiad/`, `*.md`, and lock files
(`mix.lock`, `package-lock.json`, `Cargo.lock`) — these are hard-excluded in every mode.

## SCOUT

```bash
du -sh _build deps node_modules cover .elixir_ls 2>/dev/null   # Elixir/Node build artifacts
find "$TARGET" -name '.DS_Store' -o -name 'Thumbs.db' -o -name '*.swp' -o -name 'erl_crash.dump'
```

Priority 1 (low risk, rebuildable): `_build/`, `deps/`, `node_modules/`, `cover/`, `.elixir_ls/`.
Priority 2 (low risk, junk): `.DS_Store`, `Thumbs.db`, `*.tmp`, `*.swp`, `erl_crash.dump`.
Priority 3 (needs confirmation): `*.bak`, `*.orig`, files >100MB, exact-content duplicates.

## ANALYZE (the former `matylda` skill)

Before anything in Priority 3 — or anything scout flagged but you are unsure about — check it is
not load-bearing:

```bash
git log --follow --oneline -5 -- "$FILE"        # recent activity, or none = candidate for archival
git grep -l "$(basename "$FILE" | sed 's/\..*//')" -- '*.ex' '*.exs' '*.md'   # is it referenced anywhere?
```

Classify each candidate LOW / MEDIUM / HIGH / FORBIDDEN. Only LOW clears for automatic deletion in
`hit`/`clean`. Anything MEDIUM or above gets listed for the user to decide, with the reason
(referenced from code, recently modified, no rebuild path, etc).

## HIT / CLEAN

```bash
mkdir -p .leon
# write .leon/recovery-<timestamp>.json listing what will be removed, BEFORE removing it
rm -rf _build deps node_modules cover   # only entries that cleared ANALYZE, only with --execute
```

Without `--execute`, both modes print the plan and stop (dry-run is the default).

## PROTECT

Write `.leonignore` at the target root with the "Never Eliminate" patterns above plus any
project-specific additions the user names.

## STATUS

```bash
ls -la .leon/ 2>/dev/null && cat .leon/recovery-*.json 2>/dev/null | tail -50
```

## Rules

- `scout` and `analyze` never modify the filesystem — only `hit`/`clean`/`protect` do, and only
  `hit`/`clean` require an explicit `--execute` flag.
- Every deletion writes a recovery manifest to `.leon/` first, so the operation is auditable and
  the file list is reconstructable even after removal.
- When in doubt about a file's purpose, run `analyze` rather than guessing — the whole point of
  splitting scout from analyze is to keep the classification step distinct from the deletion step.
