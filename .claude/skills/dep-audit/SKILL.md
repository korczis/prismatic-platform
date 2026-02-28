---
name: dep-audit
description: Dependency health audit - security vulnerabilities, unused deps, version conflicts, update recommendations
argument-hint: [--security] [--unused] [--outdated] [--app=name] [--fix]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: dev-workflow
---

## Dependency Health Audit for Prismatic Platform

Comprehensive dependency analysis across the umbrella's shared and per-app dependencies.

## Core Operations

### Full Audit
```bash
# Complete dependency audit
/dep-audit

# Security-focused audit
/dep-audit --security

# Find unused dependencies
/dep-audit --unused

# Check for outdated packages
/dep-audit --outdated
```

### Security Scan
```bash
/dep-audit --security
```

**Process**:
1. Run `mix deps.audit` (if available) or `mix hex.audit`
2. Check known vulnerability databases
3. Report CVEs with severity ratings
4. Suggest version updates to fix vulnerabilities

### Unused Detection
```bash
/dep-audit --unused --app=prismatic_web
```

**Process**:
1. List all deps declared in `mix.exs`
2. Scan source files for actual usage (imports, aliases, function calls)
3. Report deps declared but never referenced
4. Suggest removal candidates

### Version Conflict Analysis
```bash
/dep-audit --conflicts
```

Detects version conflicts between umbrella apps sharing the same dependency at different versions.

### Update Recommendations
```bash
/dep-audit --outdated --fix
```

**Process**:
1. Run `mix hex.outdated`
2. Categorize updates: patch (safe), minor (review), major (breaking)
3. With `--fix`: auto-update patch versions in `mix.exs`

## Key Commands

```bash
mix deps                    # List all dependencies
mix deps.tree               # Dependency tree
mix deps.unlock --all       # Unlock all deps
mix deps.get                # Fetch dependencies
mix deps.compile            # Compile deps
mix hex.outdated            # Check for updates
mix hex.audit               # Security audit
```

## Key Paths

- **Root deps**: `mix.exs` (shared dependencies)
- **App deps**: `apps/*/mix.exs` (per-app dependencies)
- **Lock file**: `mix.lock`
- **Hex cache**: `~/.hex/`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
