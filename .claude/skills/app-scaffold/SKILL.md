---
name: app-scaffold
description: Scaffold new umbrella apps with full platform standards - mix.exs, CLAUDE.md, quality DNA, tests
argument-hint: <app-name> [--type=lib|web|storage|osint] [--deps=app1,app2]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: dev-workflow
---

## New Umbrella App Scaffolding

Creates fully compliant umbrella apps matching all 99 existing apps' standards.

## Core Operations

### Create New App
```bash
# Basic library app
/app-scaffold prismatic_new_feature

# Web app with Phoenix
/app-scaffold prismatic_new_web --type=web

# Storage adapter
/app-scaffold prismatic_storage_neo4j --type=storage

# OSINT module
/app-scaffold prismatic_osint_darkweb --type=osint --deps=prismatic_osint_core
```

### Generated Structure

```
apps/prismatic_new_feature/
  mix.exs                          # Standardized with warnings_as_errors, dialyzer, coverage
  CLAUDE.md                        # App documentation
  .claude/quality-dna/
    current-state.json             # Quality DNA tracking
  lib/
    prismatic_new_feature.ex       # Main module with @moduledoc
    prismatic_new_feature/
      application.ex               # OTP Application (if stateful)
  test/
    test_helper.exs
    prismatic_new_feature_test.exs # Initial tests
  .formatter.exs
```

### Standardized mix.exs Template

Every generated `mix.exs` includes:
- `elixir: "~> 1.19"` version
- `warnings_as_errors: true` in `elixirc_options`
- Dialyzer config with PLT path
- Coverage config (threshold: 80)
- Standard deps (`:prismatic_core` always included)
- Quality alias

### Post-Scaffold Validation

After creation:
1. `mix compile --warnings-as-errors` - zero warnings
2. `mix test apps/prismatic_new_feature/` - tests pass
3. `mix credo apps/prismatic_new_feature/` - credo clean
4. Quality DNA initialized

## App Types

| Type | Includes | Base Deps |
|------|----------|-----------|
| **lib** | Standard OTP app | prismatic_core |
| **web** | Phoenix LiveView, router | prismatic_core, prismatic_web |
| **storage** | Storage trait, adapter pattern | prismatic_storage_core |
| **osint** | OSINT provider pattern | prismatic_osint_core |

## Key Paths

- **Existing apps**: `apps/` (99 directories)
- **Reference mix.exs**: `apps/prismatic_core/mix.exs`
- **Quality standard**: `.aiad/policies/universal-app-quality-standard.policy.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
