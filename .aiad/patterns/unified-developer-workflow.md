# Unified Developer Workflow Pattern

**Pattern ID**: `unified-developer-workflow`
**Category**: CI/CD | Developer Experience
**Version**: 1.0.0
**Created**: 2025-11-29

## Pattern Description

A canonical command structure ensuring zero divergence between local development, git hooks, and CI/CD pipelines.

## Core Principle

**Single Source of Truth**: Mix aliases in `mix.exs` define all commands. Everything else wraps them.

## Command Hierarchy

```
┌─────────────────┐
│   mix.exs       │  ← Canonical source
│   (aliases)     │
└────────┬────────┘
         │
    ┌────┴────┐
    ▼         ▼
┌────────┐ ┌────────┐
│Justfile│ │Git Hooks│
└────┬───┘ └────┬───┘
     │          │
     └────┬─────┘
          ▼
    ┌──────────┐
    │ GitLab CI│
    └──────────┘
```

## Canonical Commands

| Command | Time | Purpose |
|---------|------|---------|
| `check.fast` | ~30s | Quick feedback while coding |
| `check.precommit` | ~2-3min | Pre-commit validation |
| `check.ci` | ~5-10min | Full CI-equivalent locally |
| `check.strict` | ~10-15min | All environments + dialyzer |

## Implementation Pattern

### Mix Alias (Source of Truth)
```elixir
defp aliases do
  [
    "check.precommit": [
      "format --check-formatted",
      "compile --warnings-as-errors --force",
      "credo --strict",
      "test"
    ]
  ]
end
```

### Justfile Wrapper
```just
[group('canonical')]
precommit:
    mix check.precommit
```

### Git Hook Delegate
```bash
#!/bin/bash
mix check.precommit
```

### GitLab CI Job
```yaml
quality:check:
  script:
    - mix check.precommit
```

## Benefits

1. **Zero Divergence** - Same commands everywhere
2. **Easy Maintenance** - Change once in mix.exs
3. **Predictable** - Local matches CI
4. **Discoverable** - `just --list` shows all commands

## Anti-Patterns

- ❌ Raw commands in CI that differ from local
- ❌ Git hooks with custom logic not in mix aliases
- ❌ Justfile recipes that don't wrap mix aliases
- ❌ Multiple definitions of same check logic

## Enforcement

This pattern is enforced by:
- **Agent**: `cicd-guardrails-enforcer`
- **Command**: `/guardrails check`
- **Pattern**: `gitlab-ci-validation.md`

### Enforcement Triggers
1. **Manual**: Run `/guardrails check` before major CI/CD changes
2. **Automatic**: Pre-commit hooks validate canonical command usage
3. **CI**: GitLab CI jobs verify alignment on every push

## GitHub Actions Policy

GitHub Actions is **secondary** to GitLab CI:
- Only smoke tests permitted
- Must not duplicate GitLab CI jobs
- Use canonical commands where applicable
- Deprecated workflows moved to `.github/workflows/deprecated/`

## Related Documents

- [Tooling & CI Overview](../../docs/TOOLING_AND_CI_OVERVIEW.md)
- [CLI Cheatsheet](../../docs/CLI-CHEATSHEET.md)
- [GitLab CI Overview](../../docs/GITLAB-CI-OVERVIEW.md)

## Related AIAD Entities

- **Agent**: `cicd-guardrails-enforcer` - Enforcement agent
- **Command**: `/guardrails` - Enforcement command
- **Command**: `/cicd-unified` - Workflow management
- **Pattern**: `gitlab-ci-validation.md` - CI validation checklist

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
