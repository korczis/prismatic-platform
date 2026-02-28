# Elixir Quality Gates

**Version**: 1.0.0
**Enforcement**: Automated (Pre-commit + CI/CD)
**Last Updated**: 2025-11-11

---

## 🎯 Overview

Quality gates are **automated checks** that enforce best practices and prevent common issues from entering the codebase.

**Philosophy**: Shift-left → Catch issues at development time, not production time

---

## 🚦 Gate Levels

### Level 1: Pre-Commit (Local)
**Trigger**: Before every `git commit`
**Speed**: < 5 seconds
**Purpose**: Catch obvious violations immediately

### Level 2: CI Pipeline (Remote)
**Trigger**: On every `git push`
**Speed**: < 2 minutes
**Purpose**: Comprehensive validation

### Level 3: Merge Gate (Blocking)
**Trigger**: Before merging to main
**Speed**: < 5 minutes
**Purpose**: Final quality assurance

---

## 📋 Required Checks

### 1. Compilation (MANDATORY)

```bash
# Development environment
mix compile --warnings-as-errors --force

# Test environment
MIX_ENV=test mix compile --warnings-as-errors

# Production environment
MIX_ENV=prod mix compile --warnings-as-errors
```

**Enforcement**: BLOCKING
**Zero warnings tolerated**

### 2. Code Style (MANDATORY)

```bash
# Credo strict mode
mix credo --strict

# Format check
mix format --check-formatted
```

**Enforcement**: BLOCKING

### 3. Static Analysis (MANDATORY)

```bash
# Memory safety (String.to_atom)
mix quality.memory_safety

# Timing patterns (Process.sleep)
mix quality.timing_patterns

# Guard functions (non-BIF calls)
mix quality.guard_functions

# TODO management
mix quality.todo_triage
```

**Enforcement**: BLOCKING

### 4. Tests (MANDATORY)

```bash
# All tests must pass
mix test

# Coverage threshold (optional)
mix test --cover --export-coverage default
mix test.coverage
```

**Enforcement**: BLOCKING
**Minimum Coverage**: 80% (configurable)

### 5. Dialyzer (RECOMMENDED)

```bash
# Type checking
mix dialyzer --format dialyxir
```

**Enforcement**: WARNING
**Goal**: Zero warnings

---

## 🔧 Configuration

### `.githooks/pre-commit`

```bash
#!/bin/bash
set -e

echo "🔍 Running Elixir quality gates..."

# Get staged Elixir files
STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep '\.exs\?$' || true)

if [ -z "$STAGED_FILES" ]; then
  echo "✓ No Elixir files staged"
  exit 0
fi

# Memory safety check
echo "Checking memory safety (String.to_atom)..."
if echo "$STAGED_FILES" | xargs grep -n "String\.to_atom(" | grep -v "^test/\|^config/"; then
  echo "❌ VIOLATION: String.to_atom found in production code"
  echo "Use String.to_existing_atom/1 with whitelist instead"
  exit 1
fi

# Timing pattern check
echo "Checking timing patterns (Process.sleep)..."
if echo "$STAGED_FILES" | xargs grep -n "Process\.sleep\|:timer\.sleep" | grep "^lib/"; then
  echo "❌ VIOLATION: Process.sleep found in lib/"
  echo "Use Process.send_after/3 or proper schedulers instead"
  exit 1
fi

# Guard function check
echo "Checking guard functions..."
if echo "$STAGED_FILES" | xargs grep -n "when.*Decimal\.\|when.*MyModule\."; then
  echo "⚠️  WARNING: Potential function call in guard detected"
  echo "Verify only BIFs are used in guard clauses"
fi

# TODO format check
echo "Checking TODO format..."
if echo "$STAGED_FILES" | xargs grep -n "# TODO[^(]" | grep "^lib/"; then
  echo "❌ VIOLATION: TODO without ticket reference found"
  echo "Format: # TODO(TICKET-123): Description [priority:level]"
  exit 1
fi

# Quick compilation check
echo "Running quick compilation check..."
mix compile --warnings-as-errors --force || {
  echo "❌ COMPILATION FAILED: Fix warnings before committing"
  exit 1
}

# Format check
echo "Checking code formatting..."
mix format --check-formatted || {
  echo "❌ FORMAT CHECK FAILED: Run 'mix format' to fix"
  exit 1
}

echo "✅ All quality gates passed"
exit 0
```

### `.gitlab-ci.yml`

```yaml
elixir_quality_gates:
  stage: test
  image: elixir:1.19
  cache:
    key: $CI_COMMIT_REF_SLUG
    paths:
      - deps/
      - _build/
  before_script:
    - mix local.hex --force
    - mix local.rebar --force
    - mix deps.get
  script:
    # Compilation checks
    - mix compile --warnings-as-errors --force
    - MIX_ENV=test mix compile --warnings-as-errors
    - MIX_ENV=prod mix compile --warnings-as-errors

    # Code style
    - mix credo --strict
    - mix format --check-formatted

    # Static analysis
    - mix quality.gates

    # Tests
    - mix test

    # Dialyzer (non-blocking)
    - mix dialyzer || echo "⚠️  Dialyzer warnings detected"
  allow_failure: false  # BLOCKING
```

---

## 📊 Quality Score Calculation

```
Quality Score = 100 - (
  (memory_violations × 10) +
  (timing_violations × 5) +
  (guard_violations × 8) +
  (todo_violations × 2) +
  (compilation_warnings × 3) +
  (credo_violations × 1)
)

Target: ≥ 95/100 (Excellent)
Minimum: ≥ 80/100 (Acceptable)
```

---

## 🎯 Violation Response

### Pre-Commit Failure
1. ❌ Commit blocked
2. Review violation message
3. Fix the issue
4. Run `git add <files>`
5. Retry `git commit`

### CI Pipeline Failure
1. ❌ Pipeline marked as failed
2. Download quality report artifacts
3. Review violations
4. Fix all issues
5. Push fixes

### Merge Gate Failure
1. ❌ Merge request blocked
2. Cannot override (even with approval)
3. Must fix violations to proceed

---

## 🧪 Testing Quality Gates

```bash
# Test pre-commit hook
./test/quality-gates/test-precommit.sh

# Test CI pipeline locally
gitlab-runner exec docker elixir_quality_gates

# Test individual gates
mix quality.memory_safety
mix quality.timing_patterns
mix quality.guard_functions
mix quality.todo_triage
```

---

## 📈 Monitoring & Metrics

**Dashboard**: http://localhost:4000/admin/quality-metrics

**Tracked Metrics**:
- Violation count over time
- Quality score trend
- Gate pass/fail rate
- Mean time to fix violations
- Coverage percentage

**Alerts**:
- Slack: Quality score drops below 90
- Email: Critical violations detected
- PagerDuty: Production quality incidents

---

## 🔒 Whitelisting

### Memory Safety Whitelist

```elixir
# config/quality_gates_whitelist.exs
config :quality_gates, :atom_whitelist, [
  "config/**/*.exs",
  "test/support/**/*.ex",
  "priv/repo/migrations/**/*.exs"
]
```

### Timing Patterns Whitelist

```elixir
config :quality_gates, :sleep_whitelist, [
  "test/**/*_test.exs"
]
```

---

## 📚 Further Reading

- [Best Practices](./best-practices.md)
- [Antipatterns](./antipatterns/)
- [CI/CD Integration](./../docs/CI-CD-INTEGRATION.md)

---

**Enforcement**: MANDATORY
**Exceptions**: Require approval from 2+ senior engineers
**Review Cycle**: Quarterly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
