---
name: test-sprint
description: Smart test execution - change detection, focused runs, coverage analysis, and test generation
argument-hint: [APP-OR-FILE] [--cover] [--only=unit|integration|e2e] [--generate] [--watch]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: dev-workflow
---

## Smart Test Execution for Prismatic Platform

Intelligent test runner optimized for the 99+ umbrella app architecture with 5,532 test files.

## Core Operations

### Change-Based Testing
```bash
# Run tests only for changed files (git diff detection)
/test-sprint

# Test specific app
/test-sprint prismatic_web

# Test specific file
/test-sprint apps/prismatic_core/test/prismatic_core_test.exs
```

**Process**:
1. Detect changed files via `git diff --name-only HEAD`
2. Map changed `.ex` files to their corresponding `_test.exs` files
3. Run only affected tests with `mix test <paths>`
4. Report coverage delta if `--cover` flag set

### Coverage Analysis
```bash
/test-sprint --cover --app=prismatic_perimeter
```

**Output**: Per-module coverage with uncovered lines highlighted, overall app coverage percentage.

### Test Generation
```bash
/test-sprint --generate apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex
```

**Process**:
1. Read the source module
2. Identify all public functions and their specs
3. Generate test file with Arrange-Act-Assert pattern
4. Include edge cases, error conditions, property-based tests
5. Verify generated tests compile and pass

### Watch Mode
```bash
/test-sprint --watch --app=prismatic_core
```

Monitors file changes and re-runs affected tests automatically.

## Key Paths

- **Test files**: `apps/*/test/**/*_test.exs`
- **Test helpers**: `apps/*/test/test_helper.exs`
- **Support files**: `apps/*/test/support/**/*.ex`
- **Contract tests**: `use PrismaticStorage.AdapterContractTest`

## Commands Reference

```bash
mix test                                    # All tests
mix test apps/prismatic_web/               # Single app
mix test --cover                           # With coverage
mix test --only liveview                   # Tagged tests
mix test --failed                          # Re-run failures
mix test --stale                           # Only stale tests
mix test --max-failures 1                  # Stop on first failure
```

## Quality Gates Integration

Tests must pass before any commit (enforced by `.githooks/pre-commit`). Coverage target: 80%+ on business logic.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
