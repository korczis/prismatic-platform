# CF-002 — Hypothetical claimed_paths overlap between CI hardening and Issue Intel impl

> 🇨🇿 **Manažerské shrnutí**: Pokud by CI hardening worktree začal měnit `mix.exs` (claimed by impl), vznikl by konflikt detekovatelný `WorktreeCoordinator.detect_conflict/2`.

**ID**: CF-002
**Source**: synthetic, modeled on real worktree state
**Drift type**: claimed-paths overlap
**Severity**: medium

---

## Setup

* Worktree A: `claude-ci-hardening-20260509-143246`
  * claimed_paths: `[".gitlab-ci.yml", ".gitlab-ci/", "docs/ci/", "scripts/ci/"]`
* Worktree B: `claude-issue-intel-impl-20260510-021837`
  * claimed_paths: `["apps/prismatic_issue_intel", "mix.exs", "priv/schemas"]`

## Hypothetical conflict trigger

Worktree A maintainer wants to add CI job for `mix issue_intel.create`
in `.gitlab-ci.yml`. This requires referencing the new app's mix
configuration in `mix.exs` — which is claimed by Worktree B.

## Detection

```elixir
WorktreeCoordinator.detect_conflict(
  worktree_a_id: "claude-ci-hardening-20260509-143246",
  candidate_paths: ["mix.exs"]
)
# => {:conflict, ["mix.exs"], owner: "claude-issue-intel-impl-20260510-021837"}
```

## Root cause

Two agent sessions need to coordinate on a shared file. Without WOS,
this would result in: (a) silent overwrite, (b) merge conflict on
integration, (c) CI breakage on whichever branch lands last.

## Recommended isolation

**Option A — Sequential**: Worktree B merges to main first; Worktree A
rebases on main and adds CI job.

**Option B — Negotiated claim handoff**:
1. Worktree B publishes finalized `mix.exs` to its branch
2. Worktree B releases claim via `just wt-release apps/prismatic_issue_intel/mix.exs.snapshot`
3. Worktree A pulls that snapshot
4. Worktree A claims `.gitlab-ci.yml` extensions only (not mix.exs root)

**Option C — Single coordinator**: Merge both worktrees back to main
under supervision of a third (parent) worktree that owns the integration.

## Observed signals

```bash
$ just wt-doctor
WARNING: claude-ci-hardening edited mix.exs (claimed by claude-issue-intel-impl)
RECOMMENDATION: coordinate via wt-claim or rebase
```

## Lessons for ChangeClassifier

* `mix.exs` should be considered a high-coordination file — auto-flag
  any concurrent claim on it
* Cross-worktree integration files (`.gitlab-ci.yml`, `mix.exs`,
  `CLAUDE.md`) need a "trunk lock" abstraction
* `WorktreeCoordinator` could publish a `:high_traffic_paths` registry
