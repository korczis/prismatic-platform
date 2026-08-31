---
name: milestone
description: Milestone execution protocol — turn a brainstorm synthesis into a validated milestone spec with a dependency-linked issue DAG, project it idempotently into GitLab, and inspect readiness, blocking reasons and autonomy verdict. Use for /milestone propose|validate|inspect|sync|execute, or whenever a coherent feature, refactor or program should become milestone-backed work instead of ad-hoc issues.
argument-hint: "[propose <key> | validate <key> | inspect <key> [--remote] | sync <key> [--apply] | execute <key>]"
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
---

# /milestone — Milestone Execution Protocol

GitLab stays the system of record. This skill drives the planning plane on top of it:

```text
brainstorm / synthesis → spec (.aiad/milestones/<key>.milestone.yaml) → validate ("compile")
→ issue DAG + ready work + autonomy verdict → dry-run projection → GitLab milestone + issues
→ inspect (reconcile) → refine spec (bump revision) → converge
```

Authoritative docs: `docs/architecture/milestones/README.md` (lifecycle, spec, issue contract, DAG,
GitLab projection, autonomy) and ADR-0112. Code: `Prismatic.Milestones` (`apps/prismatic`).

## Subcommand routing

Parse `$ARGS`. With no argument, list specs (`ls .aiad/milestones/*.milestone.yaml`) and stop.

| Input | Action |
|---|---|
| `/milestone propose <key>` | **PROPOSE** — write the spec from a synthesis |
| `/milestone validate <key>` | `mix milestone.validate <key>` (add `--doctrine`, `--format json`, `--strict`) |
| `/milestone inspect <key> [--remote]` | `mix milestone.inspect <key> [--remote]` |
| `/milestone sync <key> [--apply]` | `mix milestone.sync <key>` (dry run) then, only when asked, `--apply` |
| `/milestone execute <key>` | **EXECUTE** — bounded, see below |

Run Mix tasks from the repository root. They load config without booting the platform; `--remote`
and `sync` need `GITLAB_TOKEN` + `GITLAB_PROJECT_ID` in the environment (the adapter's application
config only exists in production). A 401 means the token in `.envrc.local` is stale; a personal
access token (`glpat-…`) or glab's OAuth token both work:
`GITLAB_TOKEN="$(glab auth status --show-token 2>&1 | grep -oE '[0-9a-f]{64}' | head -1)"`.

## PROPOSE

Input is a synthesis, not a raw idea: problem framing, alternatives, opposition, decision(s) with
rejected alternatives, assumptions, unknowns, risks, scope, acceptance criteria. If you only have a
brainstorm, run `/project-roadmap brainstorm <topic>` first and record the opposition explicitly —
disagreement is information; keep dissent as `decisions[].alternatives` and open questions as
decisions with `status: proposed`.

1. `mix milestone.new <key> --title "<title>"` — skeleton in `.aiad/milestones/`.
2. Fill every section from the synthesis. Rules that the validator enforces:
   - `intent.problem` and `intent.outcome`; explicit `scope.included`/`excluded`.
   - Decisions carry alternatives; unresolved ones stay `proposed` (they block autonomy, on purpose).
   - Milestone `acceptance` = exit criteria with a `verification` command, or a `kind: validation`
     issue; without either there is no convergence path.
   - Issues: stable `key`, `objective`, `requires` (hard dependencies), acceptance criteria with a
     `verification`, `validation` commands, GITL labels (`type`, `scope_label`, `priority`).
   - Doctrine: classify every wired pillar as universal (derived), `applicable` or
     `not_applicable` with a rationale — `mix milestone.validate <key> --doctrine` shows the gaps.
   - Do not emit 30 issues from one thought: 4–8 issues with a real DAG is the shape; split later at
     L1 when execution discovers the need.
3. Check for existing live work before adding an issue: `glab issue list --state opened --search "<words>"`.
4. `mix milestone.validate <key>` until `errors 0`; read the autonomy verdict and its reasons.

## SYNC

Always dry-run first and show the operations: `mix milestone.sync <key> --bodies`. Then, when the
human agrees, `mix milestone.sync <key> --apply`. The projection is idempotent (correlation marker
in every description), preserves human text outside the managed block, skips human edits inside it
at the current revision, and writes `<key>.gitlab.json` (a cache, safe to delete). Re-running after
a network failure converges instead of duplicating.

## INSPECT

`mix milestone.inspect <key> --remote` shows: GitLab identities, per-issue state (done from closed
issues, `status/*` labels), DAG levels and critical path, READY vs BLOCKED with reasons, executor
candidates per ready issue, evidence gaps, drift (renames, human edits, legacy bodies) and the
autonomy verdict. Use it as the convergence audit before closing a milestone.

## EXECUTE — what is allowed today

There is no autonomous executor wired yet; `Prismatic.Milestones.Execution` is the seam
(`Prismatic.AIBridge.Provider` capabilities → eligible executors). Executing a milestone with this
skill therefore means: pick a READY issue from `inspect`, do the work in a dedicated worktree
(`just wt-new claude <purpose>`), reference the GitLab issue in every commit, attach evidence in the
issue's Completion Report, and re-run `inspect --remote`.
`mix milestone.inspect <key> --format json` carries, per READY issue, `execution.<key>.specification`
— the provider-neutral execution specification (goal, scope, dependencies, acceptance criteria,
validation commands, doctrine applicability, capabilities, autonomy, done condition, provenance).
Work from that contract, not from the conversation that produced the spec; anything runtime-specific
belongs under `extensions.provider_specific` and never changes the contract's meaning.

Autonomy boundaries (from the spec's `execution.autonomy`):

- **L0** bookkeeping — progress, evidence, validation results, completion notes.
- **L1** tactical replanning — split an issue, add a discovered dependency, reorder, add a narrow
  supporting issue; record the rationale; bump `metadata.revision`; re-sync.
- **L2** scope/architecture change — new subsystem, production dependency, external service, schema
  or public API change, security boundary: stop and escalate; do not sync.
- **L3** intent change — the milestone no longer describes what should be built: human decision.

Never close an issue without evidence, never declare a milestone done from issue counts, never edit
the spec's intent to match what was built.

## Rules

- This skill is a router over `mix milestone.*`; it does not reimplement validation or GitLab calls.
- Never `--apply` on a spec with errors or without showing the dry run first.
- The spec is the source; `<key>.gitlab.json` is a cache; GitLab is the record. Never hand-edit iids
  into the spec.
