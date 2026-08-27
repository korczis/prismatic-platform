---
name: task-finder
description: Discovery hub for mix tasks and shell scripts across the platform. Use when asked "which mix task/script does X", to find the right tool before writing new tooling, or to check whether a script is orphaned before deleting it.
argument-hint: "[mix|script] <search-term> [--app=name]"
allowed-tools: Agent, Bash, Grep, Glob, Read
---

# /task-finder — Mix Task & Script Discovery Hub

There are 750+ `mix` task modules and 800+ files under `scripts/` in this repo. Before writing new
tooling, check whether something already does the job — duplicated tooling is exactly what CDUP
and HYGIENE exist to catch.

## Subcommand Routing

| Input | Scope |
|-------|-------|
| `/task-finder mix <term>` | Search mix tasks (default if the term looks like a mix alias) |
| `/task-finder script <term>` | Search `scripts/` (absorbed from the former `scripts-discover` skill) |

---

## MIX TASK SEARCH

```bash
mix help | grep -i "<term>"                       # built-in listing, all loaded tasks
grep -rl "<term>" lib/mix/tasks apps/*/lib/mix/tasks --include='*.ex' 2>/dev/null
```

For a specific task, read its `@moduledoc` rather than guessing usage:

```bash
mix help <task.name>
```

Canonical, verified aliases worth knowing before searching further (defined in `mix.exs`):

| Alias | Purpose |
|-------|---------|
| `mix check.fast` | Compile + format check (~30s), while coding |
| `mix check.precommit` | THE pre-commit gate — format, compile, doctrines (changed files), truth.validate |
| `mix check.ci` | Full CI-equivalent — all doctrine pillars, credo, health.score, test suite |
| `mix check.strict` | All envs + dialyzer + full test coverage (~10-15min) |
| `mix readme.scaffold` / `mix readme.audit` | RDME pillar — generate/check app READMEs |
| `mix prismatic.gen.feature` | Generate a LiveView feature (route + nav + tests) — see `/app-scaffold` |

`just` mirrors most of these under `[canonical]`: `just check`, `just precommit`, `just ci`,
`just fast`, `just strict` (`just --list` shows the full set, grouped).

---

## SCRIPT SEARCH (absorbed `scripts-discover`)

```bash
grep -rl "<term>" scripts/ --include='*.sh' --include='*.mjs' --include='*.py'
find scripts -maxdepth 1 -iname "*<term>*"
```

To check whether a script is orphaned before touching or deleting it:

```bash
grep -rn "scripts/<script-name>" mix.exs justfile .githooks/ .gitlab-ci.yml .github/workflows/ 2>/dev/null
```

No hit anywhere in that grep means nothing currently invokes it — verify by hand before deleting;
some scripts are invoked only from other scripts, so also check `grep -rn "<script-name>" scripts/`.

---

## Output

Report matches as a short table (name, one-line purpose from its docstring/`@shortdoc`, how it's
invoked). If nothing matches, say so plainly rather than inventing a plausible-sounding task name —
every task or script mentioned to the user MUST be one you actually found with the greps above.

## Rules

- Never state a mix task or script exists without having grepped for it in this session.
- Prefer an existing task/script over generating new tooling; if nothing fits, say that explicitly
  before writing something new.
