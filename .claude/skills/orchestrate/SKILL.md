---
name: orchestrate
description: Choose and execute the right execution topology for a substantial task — direct execution, parallel subagents, worktree-isolated implementation, large fan-out or a dynamic workflow. Use when a task is big enough that how it is decomposed changes how long it takes or how trustworthy the result is.
argument-hint: [task description]
---

# orchestrate

Pick the cheapest topology that actually fits the work, then execute it. Most tasks do not need
this skill at all — delegation is normal behaviour, described in `CLAUDE.md`. Reach for
`/orchestrate` when the decomposition itself is the hard part.

## The decision

Answer three questions before choosing anything.

1. **How many genuinely independent workstreams are there?** Independent means one can finish
   without reading another's output. Two analyses of the same file are not independent if the
   second needs the first's conclusion.
2. **Do they write?** Reading is free to parallelise. Writing collides.
3. **What is serialised no matter what?** A build lock on `_build`, a database migration, port 4000,
   the shared test database, a single upstream API with a rate limit.

Then:

| Situation | Topology |
|---|---|
| One workstream, or tightly sequential | **A — direct** |
| 2–6 independent read-heavy streams | **B — parallel subagents** |
| Independent streams that modify files | **C — worktree isolation** |
| Many similar independent units (roughly 8+) | **D — large fan-out** |
| Repeated pipeline with cross-checking | **E — dynamic workflow** |
| Workers must talk to each other | **F — agent team** |

There is no minimum agent count. Launching agents to look busy costs real time and produces worse
answers than doing the work.

## A — direct execution

Default. Use it when the task is small, the steps depend on each other, the edits overlap, or a
shared resource serialises everything anyway. Coordination is not free: a subagent has to be
briefed, and its findings have to be read and reconciled. Below a few minutes of independent work,
that overhead exceeds the saving.

## B — parallel subagents

The common case for audits, reviews and investigations. Good splits:

- review dimensions — correctness, security, performance, tests, docs
- competing hypotheses for one bug, one agent each
- separate subsystems of the umbrella
- separate OSINT sources

**Issue all the `Agent` calls in a single message** so they run concurrently. Sequential launches of
independent investigators waste the entire benefit.

Brief each agent with: the exact scope, the path it owns, that it is read-only if it is, where to
write its report, and what to return. Ask for a conclusion, not a file dump — the point of
delegating a search is to not pay for its output.

Give read-only agents read-only tools. Give the hard synthesis a strong model and the mechanical
scans a cheap one.

Then synthesise yourself. You hold the architecture; subagents do not each invent their own.

## C — worktree isolation

When independent workers modify code, give each `isolation: worktree` and a disjoint set of files.
Two agents editing one file produce a merge conflict you will resolve by hand, which is slower than
having done it serially.

Partition by ownership before launching. If you cannot state which files each agent owns, the work
is not actually independent — go back to A.

## D — large fan-out

For many similar independent units — a mechanical migration across dozens of call sites, a sweep
over every app — use `/batch` rather than hand-rolling a scheduler. It decomposes the task, runs one
background agent per unit in its own worktree, and reports back.

## E — dynamic workflow

When the same pipeline repeats over many items and the results should be cross-checked
automatically, encode it as a workflow: fan out, verify each finding with an independent agent that
did not produce it, then synthesise. Worth it for audits and broad migrations; not worth it for
ordinary feature work.

## F — agent team

Only when peer-to-peer communication between workers genuinely improves the result and file
ownership can still be partitioned safely. Coordination overhead is high. This is not the default.

## Working around a serialised resource

When a long serial step holds a shared resource, do not idle — run non-conflicting work alongside
it: read-only review, static analysis, route inspection, test reading, diff review, documentation
checks.

Never start a second process that contends for the same lock. Two compiles are slower than one.

## Finishing

Synthesise into one answer. Reconcile contradictions between agents rather than concatenating them —
when two reports disagree, at least one is wrong, and finding out which is your job.

Run the validation the change actually warrants: `just check` for narrow edits, `just precommit`
before committing, broader gates only when the blast radius justifies the minutes.

Report what was verified and what was not. An agent's confident summary is not evidence; a passing
command is.
