# Advanced Quality Enforcement

Comprehensive skill for maintaining and enforcing the platform's PERFECT 100/100 quality score through advanced protocols, automated enforcement, and zero-tolerance quality management.

## Core Knowledge

The platform maintains PERFECT quality across 13 domains with zero tolerance for degradation:
- **Quality Score**: 100/100 (PERFECT) - No violations tolerated
- **13 Quality Domains**: Each domain must maintain zero violations
- **Automated Enforcement**: Pre-commit hooks, quality gates, and continuous monitoring
- **Regression Prevention**: Mandatory regression tests for all bug fixes
- **NO MERCY Doctrine**: Zero tolerance for incomplete implementations

## Quality Domains (13 Total - All Zero Violations)

### Compilation and Static Analysis
```bash
# Domain 1: Dialyzer - 0 violations
mix dialyzer --halt-exit-status --format short

# Domain 2: Credo - 0 violations
mix credo --strict --format json

# Domain 3: Compilation - 0 violations
mix compile --warnings-as-errors --force
```

### Code Quality and Safety
```bash
# Domain 4: DateTime Precision - 0 violations
mix quality.check --datetime-precision --strict

# Domain 5: Guard Functions - 0 violations
mix quality.check --guard-functions --compliance

# Domain 6: @impl Coverage - 0 violations
mix quality.check --impl-coverage --callbacks
```

### Memory and Performance
```bash
# Domain 7: Memory Safety - 0 violations
mix quality.check --memory-safety --unsafe-access

# Domain 8: Performance - 0 violations
mix quality.check --performance --patterns --optimization

# Domain 9: Timing Patterns - 0 violations
mix quality.check --timing-patterns --sleep-usage
```

### Test Coverage and Documentation
```bash
# Domain 10: Regression Prevention - 0 violations
mix quality.check --regression-tests --bug-fixes

# Domain 11: TODO Management - 0 violations
mix quality.check --todo-management --placeholders

# Domain 12: Typespec Coverage - 0 violations
mix quality.check --typespec-coverage --public-functions

# Domain 13: Unsafe Map Access - 0 violations
mix quality.check --unsafe-map-access --patterns
```

## Advanced Quality Commands

### Comprehensive Quality Gates
```bash
# Full quality validation (all 13 domains)
mix quality.gates --comprehensive --strict

# Quality gates with detailed reporting
mix quality.gates --report --domains --violations --trends

# Emergency quality recovery
mix quality.emergency --recover --perfect-score --zero-violations
```

### Quality DNA Management
```bash
# Quality DNA status across all apps
find apps/ -name "current-state.json" | wc -l  # Should be 106+ apps

# Quality DNA analysis and tracking
mix quality.dna --analyze --trends --enforcement-level
mix quality.dna --monitor --score 100 --perfect-maintenance
```

### Automated Quality Enforcement
```bash
# Pre-commit quality validation (5 phases)
.githooks/pre-commit --all-phases --quality-strict

# Continuous quality monitoring
mix quality.monitor --continuous --alert-degradation --auto-fix
```

## Quality Enforcement Protocols

### NO MERCY Doctrine Implementation
```bash
# Zero tolerance enforcement
mix nmnd.enforce --zero-incomplete --zero-shortcuts --zero-violations

# NMND compliance check
mix nmnd.check --doctrine-compliance --implementation-completeness
```

### Regression Test Protocol (MANDATORY)
```bash
# Every bug fix MUST include regression test
# 1. BEFORE fixing: identify root cause
mix test --failing-test-case "bug_reproduction_test"

# 2. CREATE regression test that catches the bug
mix test --create-regression-test --bug-case "description"

# 3. VERIFY test fails with unfixed code
mix test --verify-failure --regression-test

# 4. APPLY the fix
# [implement fix]

# 5. VERIFY test passes with fixed code
mix test --verify-success --regression-test --bug-fixed
```

## Pre-Commit Quality Integration

### 5-Phase Pre-Commit Hook (v5.0+)
```bash
# Phase 1: Zero Warnings Enforcement (STRICT)
mix compile --warnings-as-errors --force

# Phase 2: DX Quality Enforcement (STRICT)
mix credo --strict
mix dialyzer --halt-exit-status

# Phase 3: Session Hygiene Enforcement (PLAT-103)
.githooks/session-hygiene-enforcer.sh --check --warn-only

# Phase 4: Comprehensive Quality Gates (STRICT)
mix quality.gates --all-domains --zero-tolerance

# Phase 5: Custom Project Enforcement (PLAT-XXX)
# Project-specific quality validations
```

### Quality Gate Bypass Prevention
```bash
# NEVER allow --no-verify bypasses
git commit --no-verify  # ❌ FORBIDDEN

# Quality gates are NON-BYPASSABLE
mix quality.gates --enforce --no-bypass --mandatory
```

## Advanced Quality Patterns

### Anti-Pattern Detection and Prevention
```bash
# Detect and prevent quality anti-patterns
mix quality.anti-patterns --detect --prevent --fix

# Common anti-patterns to catch:
# - length(list) > 0 (use list != [] or pattern match)
# - Process.sleep in production code
# - Missing @spec on public functions
# - Unsafe map.field access (use Map.get/3)
# - Missing @impl true on callbacks
```

### Performance Quality Standards
```bash
# Performance targets (ABSOLUTE LIMITS):
# Page Load: < 250ms
# Server Render: < 100ms
# LiveView Mount: < 150ms
# Health Check: < 10ms

mix quality.performance --validate-targets --strict-limits
```

## Quality Metrics and Tracking

### Quality Score Tracking
```bash
# Current quality metrics (PERFECT 100/100)
mix quality.metrics --score --domains --trends

# Quality progression tracking
mix quality.track --historical --improvements --regressions

# Quality dashboard
mix quality.dashboard --real-time --alerts --status
```

### Quality DNA Analysis
```bash
# Platform-wide quality DNA analysis
find apps/ -name "current-state.json" -exec cat {} \; | jq '.quality_score'

# Quality DNA evolution tracking
mix quality.dna --evolution --patterns --intelligence

# Quality enforcement effectiveness
mix quality.effectiveness --enforcement --prevention --recovery
```

## Emergency Quality Protocols

### Quality Degradation Response
```bash
# Emergency quality recovery procedures
mix quality.emergency --immediate --perfect-score-recovery

# Quality incident management
mix quality.incident --classify --severity --response-plan

# Rollback to last known PERFECT state
mix quality.rollback --perfect-state --preserve-changes --selective
```

### Quality Alert System
```bash
# Real-time quality monitoring and alerting
mix quality.alerts --monitor --degradation --immediate-response

# Quality violation escalation
mix quality.escalation --severity-high --cosmic-clearance
```

## Quality Automation Infrastructure

### Automated Quality Fixes
```bash
# Auto-fix common quality violations
mix quality.auto-fix --safe-patterns --preserve-functionality

# Intelligent quality suggestions
mix quality.suggest --improvements --optimizations --best-practices
```

### Quality Intelligence
```bash
# Quality pattern analysis across codebase
mix quality.intelligence --pattern-analysis --predictive

# Quality forecasting and trend analysis
mix quality.forecast --trends --risk-analysis --prevention
```

## Rules and Constraints

- **PERFECT 100/100 mandatory**: No degradation below perfect score tolerated
- **Zero violations policy**: All 13 quality domains must maintain zero violations
- **Regression test requirement**: Every bug fix must include regression test
- **Pre-commit enforcement**: All quality gates must pass before commit
- **NO MERCY doctrine**: Zero tolerance for incomplete implementations or shortcuts

## Anti-Patterns to Avoid

- Committing code without running full quality gates
- Using --no-verify to bypass quality enforcement
- Skipping regression tests for "simple" bug fixes
- Tolerating any quality violations as "acceptable technical debt"
- Manual quality checks instead of automated enforcement

## Related Skills

- `archer-supreme-operations.md` - Mission-critical quality enforcement
- `plat-project-management.md` - Quality integration in PLAT projects
- `platform-evolution-operations.md` - Quality preservation during evolution
- `session-context-management.md` - Quality improvement session tracking