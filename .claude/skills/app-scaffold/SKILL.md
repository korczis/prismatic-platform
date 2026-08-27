---
name: app-scaffold
description: Scaffolding hub for new umbrella apps and new features inside an existing app — mix.exs, CLAUDE.md, README, tests. Use when asked to create a new apps/* umbrella app or generate a new LiveView feature/module.
argument-hint: "<app-name>|feature <FeatureName> [--type=lib|web|storage|osint] [--path=/route]"
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 2.0.0
category: dev-workflow
---

# /app-scaffold — Scaffolding Hub

Two scopes, one skill: a brand-new `apps/*` umbrella app, or a new feature/module inside one that
already exists. There are 99 apps under `apps/` today — every new one must match their standards.

## Subcommand Routing

| Input | Scope |
|-------|-------|
| `/app-scaffold <app-name> [--type=...]` | New umbrella app (below: **NEW APP**) |
| `/app-scaffold feature <FeatureName> --path=/route [...]` | New feature in an existing app (absorbed from the former `quickstart` skill; delegates to `mix prismatic.gen.feature`) |

---

## NEW APP

```bash
/app-scaffold prismatic_new_feature                 # plain lib app
/app-scaffold prismatic_new_web --type=web           # Phoenix LiveView app
/app-scaffold prismatic_storage_x --type=storage
/app-scaffold prismatic_osint_x --type=osint --deps=prismatic_osint_core
```

No dedicated `mix gen.app` task exists — generate the structure by hand (Write tool), using
`apps/prismatic_core/mix.exs` as the reference template:

```
apps/prismatic_new_feature/
  mix.exs                # elixir: "~> 1.19", warnings_as_errors: true, dialyzer config
  CLAUDE.md
  lib/
    prismatic_new_feature.ex        # @moduledoc
    prismatic_new_feature/application.ex   # only if it needs a supervision tree
  test/
    test_helper.exs
    prismatic_new_feature_test.exs
  .formatter.exs
```

Every app depends on `:prismatic_core`. `--type=web` adds `prismatic_web`; `--type=storage` adds
`prismatic_storage_core`; `--type=osint` adds `prismatic_osint_core`.

After writing files, the README is **not optional** — RDME is a pre-commit-blocking pillar. Use
the real generator, not a hand-written stub:

```bash
mix readme.scaffold --app prismatic_new_feature --apply
```

### Post-scaffold validation (must all pass before first commit)

```bash
mix compile --warnings-as-errors --force
mix test apps/prismatic_new_feature/
mix credo apps/prismatic_new_feature/
```

Reference: `.aiad/policies/universal-app-quality-standard.policy.md`.

---

## FEATURE (absorbed `quickstart`)

For a self-contained LiveView feature inside an *existing* app (route + navigation entry + tests),
use the real generator task instead of hand-rolling boilerplate:

```bash
mix prismatic.gen.feature FeatureName --path /admin/feature-name \
  --description "..." --category system --icon hero-squares-2x2
```

This is a genuine `mix` task (`lib/mix/tasks/prismatic.gen.feature.ex`, umbrella root), not a
convention this skill invents. It generates a LiveView module, route, nav entry, and test suite in
one pass. Run `mix help prismatic.gen.feature` for the full option list before using it.

For scaffolding that has no dedicated generator (a new storage adapter, a new OSINT provider), fall
back to copying the closest existing sibling under `apps/` rather than writing from scratch —
grep for its behaviour/trait usage first so the new module implements the same contract.

## Rules

- Never invent a mix task or `just` recipe that isn't verified to exist — check with
  `mix help <task>` or `grep` in `mix.exs` first.
- A generated app or feature is not done until `mix compile --warnings-as-errors`, its tests, and
  `mix credo` all pass, and `mix readme.scaffold` has been run for RDME compliance.
