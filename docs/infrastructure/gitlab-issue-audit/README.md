# GitLab Issue Reality Audit

**Mission**: Reconcile every open issue in `korczis/prismatic-platform` against actual repository reality. Truth, not theatre.

**Started**: 2026-05-31
**Operator**: Claude Code (Opus 4.7, 1M context) under user `nguyen@linh.cz`
**Worktree**: `claude-gitlab-issue-reality-audit-20260531-195943`
**Branch**: `wt/claude/gitlab-issue-reality-audit/20260531-195943`

## Audit scope

- Every open issue, processed in **batches of 25**
- Per-issue: evidence gathering across git history, source tree, session context, docs, tests, CI artifacts, related MRs
- Output: classification (`status::implemented` | `status::partially-implemented` | `status::needs-work` | `status::needs-verification` | `status::blocked` | `status::duplicate` | `status::obsolete` | `status::wontfix` | `status::invalid`) with confidence and evidence
- Mutation: apply proposed labels, milestones, and description audit block **only after dry-run validates**
- Closure: only with strong evidence; ambiguous → `status::needs-verification`

## Modes

1. **Dry run** (default per mission) — analyze, propose, never write
2. **Mutation** (user-approved 2026-05-31) — apply after dry-run validates per batch

## Artifacts

| Path | Purpose |
|------|---------|
| `.claude/session-context/2026-05-31-gitlab-issue-audit/state.json` | Resumable state (current batch, processed iids, mode) |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/project.json` | Cached project metadata |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/labels.json` | All project labels (cached) |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/milestones-{active,closed}.json` | All milestones |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/members.json` | Project members (for owner inference) |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/issues/<iid>.json` | Per-issue payload |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/notes/<iid>.json` | Per-issue notes |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/mrs/<iid>.json` | Related MRs per issue |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/batch-<NNNN>.md` | Human-readable batch report |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/decisions.jsonl` | Append-only decision log (one line per issue) |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/evidence.jsonl` | Append-only evidence index (one line per issue) |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/errors.jsonl` | Append-only error log |
| `.claude/session-context/2026-05-31-gitlab-issue-audit/bin/gl-api.sh` | Minimal API helper |

## Auth

Token lives in `.envrc.local` (gitignored, mode 600, symlinked from main repo into worktree). Load via:

```bash
direnv exec . bash -c '...'
```

Required scopes: `read_api` (dry-run), `api` (mutation).

## Doctrine compliance

- **WOS**: dedicated worktree, branch `wt/claude/...`, `.envrc.local` symlinked from main
- **SCTX**: parent dir is date-prefixed (`2026-05-31-gitlab-issue-audit/`); subdir files inherit context
- **NMND**: no fabricated status, no closing without evidence
- **NWB**: ambiguous → `status::needs-verification`, not silent skip
- **CZE**: human-facing summaries in Czech where natural; technical identifiers stay English
- **NCLB**: every closure attaches evidence trail

## Resume protocol

State machine resumes from `state.json`. To continue after pause:

```bash
cd /Users/linhnguyen/dev/prismatic-worktrees/claude-gitlab-issue-reality-audit-20260531-195943
direnv allow .   # if direnv hasn't loaded
# State is in .claude/session-context/2026-05-31-gitlab-issue-audit/state.json
# Last processed iid is the resume point
```
