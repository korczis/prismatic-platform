# /quality-unified - Unified Quality Control Center

**Command**: `/quality-unified`
**Version**: 1.0.0
**Agent**: quality-unified-supreme
**Authority**: SUPREME COMMAND + NO MERCY NO DOUBTS
**Classification**: QUALITY INFRASTRUCTURE

## Command Specification

```yaml
command-spec:
  id: quality-unified
  name: Unified Quality Control Center
  version: 1.0.0
  description: One command for all quality checks - fast feedback for development, strict gates for CI

  agent: quality-unified-supreme
  authority: supreme_command
  classification: quality_infrastructure

  invocations:
    - /quality
    - /quality-unified
    - mix quality.quick
    - mix quality.full
    - ./scripts/quality.sh

  parameters:
    - name: mode
      type: enum
      required: false
      default: smart
      values: [quick, full, pre-commit, ci, smart]
      description: |
        quick: Fast checks (~5s) - format, compile, hygiene
        full: All checks (~2min) - including dialyzer, tests
        pre-commit: Moderate checks for git hooks
        ci: Full checks with machine-readable output
        smart: Auto-detect context (CI vs dev vs git hook)

    - name: verbose
      type: boolean
      required: false
      default: false
      description: Show detailed output

    - name: json
      type: boolean
      required: false
      default: false
      description: Output JSON for tooling integration

    - name: fail_fast
      type: boolean
      required: false
      default: false
      description: Stop on first failure

    - name: parallel
      type: boolean
      required: false
      default: false
      description: Run independent checks in parallel

  capabilities:
    - smart_context_detection
    - unified_quality_interface
    - progressive_check_depth
    - ci_integration
    - pre_commit_integration

  performance_targets:
    quick_mode: 5s
    full_mode: 120s
    pre_commit_mode: 15s
    ci_mode: 180s

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Core Mission

**UNIFY** all quality checks under a single interface with intelligent mode selection based on context. Provides fast feedback for development, strict gates for CI, and seamless git hook integration.

## Usage Examples

### Development Workflow

```bash
# Fast iteration (5 seconds)
/quality-unified quick
mix quality.quick
./scripts/quality.sh quick

# Before pushing (2 minutes)
/quality-unified full
mix quality.full
./scripts/quality.sh full

# Smart mode (auto-detects context)
/quality-unified
mix quality
./scripts/quality.sh
```

### CI/CD Integration

```bash
# CI mode with JSON output
/quality-unified ci --json
./scripts/quality.sh ci --json

# Fail-fast for quick CI feedback
/quality-unified ci --fail-fast
```

### Git Hooks

```bash
# Pre-commit mode
/quality-unified pre-commit
./scripts/quality.sh pre-commit
```

## Check Matrix

| Check | quick | full | pre-commit | ci |
|-------|:-----:|:----:|:----------:|:--:|
| format | ✓ | ✓ | ✓ | ✓ |
| compile | ✓ | ✓ | ✓ | ✓ |
| hygiene | ✓ | ✓ | ✓ | ✓ |
| credo | - | ✓ | ✓ | ✓ |
| tests | - | ✓ | - | ✓ |
| dialyzer | - | ✓ | - | ✓ |
| sobelow | - | ✓ | - | ✓ |
| deps_audit | - | - | - | ✓ |

## Integration Points

### Mix Tasks

```elixir
# Quick quality check
mix quality.quick

# Full quality check
mix quality.full

# All quality gates
mix quality.gates
```

### Shell Scripts

```bash
# Execute directly
./scripts/quality.sh [mode] [options]

# Via scripts discovery
./scripts/scripts.sh run quality [mode]
```

### Git Hooks

```bash
# Pre-commit hook (.git/hooks/pre-commit)
#!/bin/bash
exec ./scripts/quality.sh pre-commit
```

### CI Pipeline

```yaml
# .gitlab-ci.yml
quality:
  script:
    - ./scripts/quality.sh ci --json > quality-report.json
  artifacts:
    reports:
      metrics: quality-report.json
```

## Smart Mode Detection

When running in `smart` mode (default), the command automatically detects context:

1. **CI Environment**: `$CI == true` → ci mode
2. **Git Hook**: `$GIT_HOOKS == true` or `$GIT_EXEC_PATH` set → pre-commit mode
3. **Development**: Otherwise → quick mode

## Exit Codes

- **0**: All checks passed
- **1**: One or more checks failed

## NO MERCY NO DOUBTS Enforcement

All quality checks are enforced without exceptions:
- Zero compilation warnings (warnings-as-errors)
- Credo strict mode
- Hygiene scan strict mode
- No skip flags in production contexts

---

**Authority**: ARCHER SUPREME | **Domain**: Quality Infrastructure | **Mission**: Unified Quality Excellence

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
