# Handovers

Deliberate session checkpoints for the `.ai/` vendor-neutral session-continuity protocol
(see [`../README.md`](../README.md) for the full protocol). A handover is contextual evidence,
not repository truth: Git state and repository files always override anything a record claims.

Create and recover records through the shared repository command (pure shell — git and the
filesystem only, no Mix task and no umbrella boot):

```sh
./scripts/handover write < handover-body.md
./scripts/handover resolve
```

## Naming contract

`<timestamp>--<branch>--<short-head>--<random>.md`, for example
`20260901T101112345Z--main--8580af7--57b6199f6477942d.md`:

- `timestamp` — UTC creation time, basic ISO 8601 with milliseconds.
- `branch` — the current branch with unsafe characters replaced by `-`, or `DETACHED`.
- `short-head` — the first 7 hex digits of the commit the record was written at.
- `random` — 16 hex characters, making concurrent writes collision-free.

## Content contract

Records use `schema_version: 1`: a `---`-delimited front-matter block of `key: <JSON value>`
lines holding observed Git state (added by the writer — never edit it by hand), followed by the
raw authored body. Canonical authored body sections:

```markdown
# Objective

# Current State

# Completed

# Decisions

# Files Changed

# Verification

# Known Failures / Risks

# Open Work

# Recommended Next Action
```

`Objective` and `Current State` must contain useful text; the writer rejects a body without
them. Do not duplicate full diffs or raw prompts — the front matter already carries the
observed Git metadata.

## Handling

- Records are never auto-staged or auto-committed. The writer only creates the file and prints
  its path; staging is a deliberate, reviewed act.
- Handover Markdown is not ignored by Git. Review every record for credentials, private URLs,
  logs, and other sensitive material before staging it.
- `./scripts/handover resolve` picks the most relevant record for the current worktree and
  branch, and reports how far Git has moved since it was written (`exact`, `advanced`,
  `diverged`, `different_context`).

## Relationship to neighboring stores

- `.ai/` (this tree) covers session continuity and prompt provenance only — vendor-neutral and
  validated against Git.
- `.aiad/` is the repository's AI-Assisted Development runtime standard (policies, baselines,
  ratchets). It is a different system; cross-reference it, never conflate the two.
- `.claude/session-context/` is the Claude-native session-notes store. The `.ai/` protocol
  complements it; it does not replace it.
