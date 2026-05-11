# CF-001 — Issue-Intel pipeline worktree chain (3-level base-branch dependency)

> 🇨🇿 **Manažerské shrnutí**: Tři aktivní worktree v Issue Intel pipeline tvoří 3-úrovňový base-branch řetězec (audit → arch → impl). Není to konflikt v pravém smyslu, ale závislostní řetězec, který musí být mergován od leaf k root nebo squashován na úrovni main.

**ID**: CF-001
**Source**: `.claude/worktrees/active/*.json` (real data, 2026-05-10)
**Drift type**: chained-base-branch dependency
**Severity**: low (intentional pipeline structure)

---

## Active worktrees

| Worktree | Branch | Base | Purpose |
|----------|--------|------|---------|
| `claude-issue-intel-audit-20260509-223811` | `wt/claude/issue-intel-audit/20260509-223811` | `main` | Phase 1 forensic audit |
| `claude-issue-intel-arch-20260510-005549` | `wt/claude/issue-intel-arch/20260510-005549` | `wt/claude/issue-intel-audit/...` | Phase 2 architecture |
| `claude-issue-intel-impl-20260510-021837` | `wt/claude/issue-intel-impl/20260510-021837` | `wt/claude/issue-intel-arch/...` | Phase 3 implementation |

## claimed_paths overlap

* Audit: `[]` (read-only audit, no claims)
* Arch: `[]` (design docs only, no claims)
* Impl: `["apps/prismatic_issue_intel", "mix.exs", "priv/schemas"]`

**Conflict status**: NONE — claimed_paths do not overlap

## Drift type

This is a **chained-base-branch** dependency, not a worktree conflict.
The leaf worktree (impl) depends on the middle (arch) which depends on
the root (audit).

## Root cause

Multi-phase mission structured as sequential worktrees per phase to
maintain branch isolation for each deliverable.

## Recommended isolation

* Merge order: audit → arch → impl (leaf last) OR squash all into one
  PR on main.
* Pre-merge: validate `last_known_head` of each worktree matches expected
  base.
* Use `just wt-merge` recipe (handles chain detection).

## Observed signals

```bash
$ just wt-status
4 active worktrees
3 in chain (audit → arch → impl)

$ git log --graph --all --oneline | head -20
* wt/claude/issue-intel-impl/...  (HEAD)
*   wt/claude/issue-intel-arch/...
*   wt/claude/issue-intel-audit/...
* main
```

## Lessons for ChangeClassifier

* Multi-phase missions should record `parent_worktree` in metadata
* `WorktreeCoordinator` should flag chain depth > 2 as `:audit_recommended`
* The Phase 4 dataset is generated INSIDE the impl worktree — itself an
  example of self-consistent pipeline structure
