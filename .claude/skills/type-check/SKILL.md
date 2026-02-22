---
name: type-check
description: Dialyzer type analysis - PLT management, warning diagnosis, spec generation, auto-fix
argument-hint: [APP-NAME] [--fix] [--rebuild-plt] [--specs-for=module]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: code-quality
---

## Dialyzer Type Analysis for Prismatic Platform

Manages Dialyzer across 99+ apps with shared PLT and intelligent warning resolution.

## Core Operations

### Run Type Check
```bash
# Full Dialyzer analysis
/type-check

# Single app
/type-check prismatic_perimeter

# Rebuild PLT from scratch
/type-check --rebuild-plt

# Auto-fix warnings
/type-check --fix
```

### PLT Management
```bash
/type-check --rebuild-plt
```

**Process**:
1. Remove stale PLT: `rm -rf priv/plts/dialyzer.plt`
2. Build fresh PLT: `mix dialyzer --plt`
3. Run analysis: `mix dialyzer --format dialyxir`

**PLT Location**: `priv/plts/dialyzer.plt`

### Warning Diagnosis
```bash
/type-check prismatic_web --verbose
```

**Common Dialyzer warnings and fixes**:

| Warning | Auto-Fix | Resolution |
|---------|----------|------------|
| Unknown type | No | Add missing @type definition |
| Pattern can never match | No | Fix logic error |
| Contract violation | No | Fix @spec or implementation |
| Unused return value | Yes | Prefix with `_` or use result |
| Missing @spec | Yes | Generate from implementation |

### Spec Generation
```bash
/type-check --specs-for=PrismaticPerimeter.SecurityRating
```

**Process**:
1. Analyze module's public functions
2. Infer types from implementation and usage
3. Generate `@spec` annotations
4. Validate specs with Dialyzer

## Key Commands

```bash
mix dialyzer                       # Run Dialyzer
mix dialyzer --plt                 # Build/update PLT
mix dialyzer --format dialyxir     # Detailed output
mix dialyzer --format short        # Compact output
```

## Nuclear Fix

When Dialyzer is stuck with phantom warnings:
```bash
rm -rf _build/dev/lib/prismatic_claude/ebin
rm -rf priv/plts/dialyzer.plt
mix deps.compile
mix dialyzer --plt
mix dialyzer
```

## Key Paths

- **PLT file**: `priv/plts/dialyzer.plt`
- **Dialyzer config**: `apps/*/mix.exs` (dialyzer section)
- **Build cache**: `_build/dev/lib/*/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
