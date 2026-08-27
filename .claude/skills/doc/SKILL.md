---
name: doc
description: Generate or refresh documentation — @moduledoc/@doc/@spec, app READMEs, ExDoc, and periodic sync of .claude/**/*.md against the current codebase. Use when the user asks to document a module/app, write a README, or bring stale .claude docs back in line with reality.
argument-hint: [module/app path | --sync]
---

# /doc — Documentation Generation & Maintenance Hub

Two modes over the same underlying discipline: writing new documentation for code, and keeping
existing `.claude/**` documentation from drifting away from what the code actually does.

## Language rule (non-negotiable, this repo)

Prose, headings, and rationale in **Czech**. Code identifiers, module names, `@moduledoc`/`@doc`/
`@spec` bodies, log-level tokens, and conventional-commit prefixes (`feat:`/`fix:`/`refactor:`/
`perf:`/`build:`/`ci:`/`style:`/`test:`/`revert:`) in **English**, always. This applies to every
artifact this skill produces — a generated README has Czech section text and English code blocks.

## Never write counts that rot

Do not hardcode agent totals, file totals, test totals, or health scores into generated docs — they
go stale the moment someone adds a file. Point at the command that computes them instead:

| Instead of writing | Write |
|---|---|
| "546 agents" | "run `mix prismatic.stats.validate` for the current agent count" |
| "Health score: 92/100" | "run `mix health.score`" |
| "15,752 source files" | (omit, or link to the validator) |

## Mode: GENERATE

Target: a module, an app, or a component the user names.

1. Read the target's actual code — do not infer API shape from a filename.
2. Write `@moduledoc`/`@doc`/`@spec` for public functions, matching existing style in sibling
   modules of the same app (check 2–3 neighbors before inventing a format).
3. For an app-level target, ensure `README.md` exists (RDME pillar requires one in every umbrella
   app — 98 apps currently have one; check `ls apps/<app>/README.md` first) with: purpose,
   how it fits the umbrella, how to run its tests, and links to the modules that matter.
4. If the user wants rendered docs, `mix docs` (ExDoc, configured at `mix.exs:54` via
   `docs_config()`) builds the umbrella-wide HTML docs — mention this rather than hand-rolling
   an HTML generator.
5. Diagrams: ASCII for inline `@moduledoc`, Mermaid fences for standalone markdown — only when a
   diagram clarifies something prose can't (a shape, a flow, a state machine), not by default.

## Mode: SYNC (`--sync`, absorbs the former `/chronic`)

Periodic pass to catch `.claude/**` and `docs/**` documentation that no longer matches the repo.
There is no automated scheduler for this — it runs when invoked, same as before.

1. `git log --oneline --since="<last sync>" -- .claude apps` to see what changed since the last pass
   (check `.claude/audits/` for the most recent dated entry as a rough "last run" marker; there is
   no dedicated timestamp file guaranteeing freshness).
2. Grep for structural drift signals: paths that no longer exist, counts hardcoded where a command
   should be referenced (see table above), links using the old `.claude/commands/*.json` layout.
3. Fix what you find directly with Edit; do not draft a plan file first for small drift.
4. For a substantial pass, write a dated note under `.claude/audits/YYYY-MM-DD-<topic>.md`
   summarizing what changed and why — follow the SCTX filename convention
   (`YYYY-MM-DD-<slug>.md`; see the `session` skill for what is/isn't actually enforced on that
   pattern).

## Quality bar for anything this skill writes

- Every internal link/path must exist — verify with `ls` before writing it, not from memory of an
  older repo layout.
- No `Task` tool references — the current tool is `Agent`.
- No fabricated metrics, fabricated module names, or fabricated command output.
- If the target doesn't compile, say so and stop rather than documenting invented behavior.

## Related

- `/adr` — when documentation work uncovers or requires an actual architecture decision.
- `/session` — session-context files follow the same YYYY-MM-DD naming discipline referenced above.
