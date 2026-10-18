# Large task

A task too big for one sitting, one context window or one worker: a program of several
issues, a refactor across applications, a layer refresh, a multi-wave investigation. The
rules it keeps are the ones the small task keeps (`task-lifecycle.md`); what changes is that
the work outlives every session doing it, runs in parallel, and lands through gates that
cost tens of minutes each. Every step below reads or writes a record that already exists,
so a session that picks the work up finds it without being told.

```
# 1. Plan: the work exists as a milestone before it exists as commits
/milestone propose <key>                      # .aiad/milestones/<key>.milestone.yaml
mix milestone.validate <key>                  # findings, issue DAG, READY set, autonomy verdict
mix milestone.sync <key> --apply              # GitLab is the system of record (ADR-0112)

# 2. Isolate: one worktree per writing workstream, based on the remote trunk
git fetch origin && just wt-new <agent> <purpose> origin/main
majordomus start "<issue: outcome>" --scope <p1>,<p2> --profile deep-work
majordomus mesh peers --full ; majordomus mesh state --full   # who else writes where
majordomus_announce (MCP) — intent, worktree path, scope by file

# 3. Execute: fan out reads, serialise writes, record as you go
majordomus checkpoint < progress.md           # at the profile's interval and before any risk
majordomus decision add "<choice>" --why "<why>"
majordomus question add "<what only the owner can answer>"
majordomus reasoning plan --materiality high  # when a judgement call needs another model
majordomus check                              # before claiming any step is done

# 4. Leave it resumable, every time a session ends or the context fills
majordomus handover < handover.md             # Objective / Current State / Next Action
majordomus mesh handover publish              # so another runtime can consume it

# 5. Land: one issue, one squashed commit, one gate run at a time
/commit                                        # never auto-commit; the gate runs per commit
majordomus finish --outcome completed --verify-command "<cmd>"
```

## The facts that make each step correct

- **A milestone, not a to-do list.** `AGENTS.md` (Milestone-backed work) obliges an agent to
  claim only issues `mix milestone.inspect <key> --remote` reports READY, to record a
  discovered dependency as a spec change with a `metadata.revision` bump, and to escalate
  scope (L2) and intent (L3) changes instead of absorbing them. The issue is what the task
  names: `majordomus start "#<issue>: ..."`, and every commit references it (GITL).
- **One task per checkout, one checkout per writer.** The primary checkout is shared by
  several sessions and hosts other tasks; a large task never runs there
  (`project.task-in-own-checkout`). `just wt-new` bases on the ref it is given and never
  fetches: pass `origin/main` after a fetch (`knowledge/curated/wt-new-base-argument-stale-local-main.md`).
- **The scope is the claim.** `majordomus start` claims the scope on every linked runtime;
  name files and narrow directories, not the repository. Before writing a path another
  session touches, follow `peer-overlap.md`. A subagent cannot see the board: put the
  worktree path, the scope, the task id and "announce before writing anything else" into
  its prompt, and give it only paths inside the parent's claim.
- **Parallelise reads freely, writes rarely.** Two workers never write one file; the
  `_build` lock, port 4000, the test database and the commit gate are serialised whatever
  the topology (`.claude/skills/orchestrate/SKILL.md`). On a loaded machine run at most one
  or two gates and no full test matrix (`knowledge/curated/commit-and-push-gate-economics.md`).
- **Records, not memory.** A checkpoint is what the next session reads first; a decision
  is what stops the next one from relitigating; a question is what stops it guessing. A
  conversation is not state (`.ai/README.md`). Write them when they happen, not at the end.
- **Independent review where it matters.** A finding that changes what lands, a choice
  between two sessions' work, or a claim of root cause gets `majordomus reasoning plan`
  and the advisors it selects; a consultation that failed is recorded as failed.
- **Handover before the context runs out.** The policy asks for one when the window fills
  (`session.handover_on_fill`); write it while there is room to say what is half-done. A
  handover names the worktree, the branch, the head and the exact next command.
- **Landing is per commit.** The AI review judges each commit on its own, so a follow-up fix
  commit cannot clear an earlier commit's finding: re-cut a squashed commit instead
  (`knowledge/curated/ai-review-commit-gate-mechanics.md`). The commit hook appends to a
  tracked audit file the push reads; a task that commits names it in its scope
  (`knowledge/curated/hook-owned-audit-files.md`). A red `check.ci` is compared with main
  before it is called the branch's fault (`knowledge/curated/check-ci-is-measured-not-passing.md`).
- **Done means verified.** `finish` refuses without a verify command, and a milestone is
  complete when its issues carry evidence in their Completion Reports, never from a count.

## When the work is a Majordomus defect, not a Prismatic one

Friction with the tool itself — a command that misleads, a check that cannot pass here, a
default that assumes the tool's own repository — is recorded as an observation and reported
upstream, not worked around in this layer: `majordomus knowledge observe --kind <defect|
friction|drift> --subject command:<name> "<statement>"` routes it `platform`, and the report
goes to the Majordomus repository with the command that reproduces it.
