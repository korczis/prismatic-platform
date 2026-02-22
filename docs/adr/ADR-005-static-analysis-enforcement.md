# ADR-005: Static Analysis Quality Gates Enforcement Policy

**Status**: Accepted
**Date**: 2025-10-19
**Decision Makers**: Prismatic Platform Core Team
**Authority Level**: Infrastructure Standard - Mandatory

## Context

### Problem Statement

Code quality degrades over time without automated enforcement. Manual code reviews catch some issues, but are:

1. **Inconsistent**: Different reviewers have different standards
2. **Slow**: Reviewers may take days to identify issues
3. **Incomplete**: Humans miss violations in large changesets
4. **Non-Scalable**: Can't review every line of every commit

Without automated quality gates:
- Violations accumulate silently
- Technical debt grows uncontrolled
- Security vulnerabilities go unnoticed
- Production incidents increase

### Historical Context

**Before Quality Gates** (Pre-2025):
- 603 Process.sleep violations
- 175 String.to_atom security risks
- 4 Decimal guard compilation failures
- 416 untracked TODO items
- No automated enforcement

**Current State** (Post-Hygiene Initiative):
- 45 Process.sleep violations eliminated in critical paths
- 32 String.to_atom security fixes at input boundaries
- 4 Decimal guard failures resolved
- Quality gates infrastructure deployed

### Requirements

**Enforcement Levels**:
1. **Pre-Commit**: Block commits that introduce violations
2. **CI Pipeline**: Fail builds with violations
3. **Merge Request**: Block merges until violations resolved
4. **No Bypasses**: No mechanism to override gates (except emergency)

**Performance Requirements**:
- Pre-commit hook: < 10 seconds
- CI quality gates: < 5 minutes
- Zero false positives from static analysis

## Decision

### Three-Layer Enforcement Architecture

#### Layer 1: Pre-Commit Hooks (Local Development)

**Location**: `.githooks/pre-commit`

**Responsibilities**:
- Run on EVERY commit attempt
- Block commits with violations
- Provide immediate feedback to developers
- Keep violations out of version control

**Checks Performed**:
1. Code formatting (`mix format --check-formatted`)
2. Zero-warning compilation (dev + test + prod)
3. Credo strict mode (`mix credo --strict`)
4. Memory safety (String.to_atom detection)
5. Timing patterns (Process.sleep detection)
6. Guard functions (Decimal.* in guards)
7. TODO format validation
8. Full test suite execution

**Execution Time**: 5-10 seconds (cached dependencies)

**Installation**:
```bash
# Automatic during repository setup
cp .githooks/pre-commit .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Or via setup script
./scripts/setup-quality-gates.sh
```

#### Layer 2: CI Pipeline (Continuous Integration)

**Location**: `.github/workflows/quality-gates.yml`

**Responsibilities**:
- Run on EVERY push and merge request
- Comprehensive analysis (deeper than pre-commit)
- Generate violation reports
- Block merge until passing

**Jobs**:

1. **Zero-Warning Enforcement** (CRITICAL):
   ```yaml
   - MIX_ENV=dev mix compile --warnings-as-errors --force
   - MIX_ENV=test mix compile --warnings-as-errors --force
   - MIX_ENV=prod mix compile --warnings-as-errors --force
   ```

2. **Credo Strict Mode** (CRITICAL):
   ```yaml
   - mix credo --strict
   ```

3. **Memory Safety Analysis**:
   ```bash
   grep -rn "String\.to_atom(" lib/ apps/*/lib/ | grep -v "^test/\|^config/"
   ```

4. **Timing Pattern Analysis**:
   ```bash
   grep -rn "Process\.sleep\|:timer\.sleep" lib/ apps/*/lib/
   ```

5. **Guard Function Analysis**:
   ```bash
   grep -rn "when.*Decimal\." lib/ apps/*/lib/
   ```

6. **TODO Triage**:
   ```bash
   grep -rn "# TODO[^(]" lib/ apps/*/lib/
   ```

**Execution Time**: 3-5 minutes (parallel jobs)

**Failure Handling**:
- Generate detailed violation report
- Comment on PR with violations
- Block merge until resolved
- No override mechanism

#### Layer 3: Merge Request Gates (Integration)

**Responsibilities**:
- Enforce all CI jobs pass
- Require code review approval
- Verify branch is up-to-date
- Block merge with violations

**Gate Rules**:
```yaml
# .github/branch-protection.yml
branches:
  - name: main
    protection:
      required_status_checks:
        strict: true
        contexts:
          - "quality-gates / zero-warning-enforcement"
          - "quality-gates / static-analysis"
      required_pull_request_reviews:
        required_approving_review_count: 1
      enforce_admins: true  # No bypass for anyone
```

### Violation Categories

#### Critical Violations (Auto-Fail)

**Memory Safety** (String.to_atom):
- **Severity**: CRITICAL
- **Impact**: VM crash, security vulnerability
- **Response**: Block commit immediately
- **No Exceptions**: Never allowed in production code

**Timing Patterns** (Process.sleep in lib/):
- **Severity**: HIGH
- **Impact**: Throughput degradation, cascade failures
- **Response**: Block commit immediately
- **Exception**: Allowed in test/ directories only

**Guard Functions** (Decimal.* in guards):
- **Severity**: CRITICAL
- **Impact**: Compilation failure, no deployable artifact
- **Response**: Auto-detected by compiler
- **No Exceptions**: Cannot compile, no bypass

**Compilation Warnings**:
- **Severity**: HIGH
- **Impact**: Code smell, potential bugs, deprecations
- **Response**: Block all commits and builds
- **No Exceptions**: Zero warnings policy, no bypasses

#### Warning Violations (Soft-Fail)

**TODO Format**:
- **Severity**: MEDIUM
- **Impact**: Untracked technical debt
- **Response**: Warning in CI, block if > 50 TODOs
- **Exception**: Can commit with proper format

### Quality Metrics

**Quality Score Calculation**:
```
Quality Score = 100 - (
  (memory_violations × 10) +
  (timing_violations × 5) +
  (guard_violations × 8) +
  (todo_violations × 2) +
  (compilation_warnings × 3)
)

Target: ≥ 95/100 (Excellent)
Minimum: ≥ 80/100 (Acceptable)
Failure: < 80/100 (Blocks merge)
```

**Tracked Metrics**:
- Violations per 1000 LOC
- Time to fix violations (median, p95)
- Quality gate pass rate
- Violation trends (week-over-week)

## Consequences

### Positive

1. **Proactive Prevention**: Violations caught before entering codebase
2. **Consistent Standards**: Same rules applied to all developers
3. **Reduced Review Burden**: Automated checks free reviewers for logic/design
4. **Faster Feedback**: Developers notified in seconds, not days
5. **Quality Visibility**: Metrics track improvement over time
6. **Security Hardening**: Critical vulnerabilities caught automatically

### Negative

1. **Initial Friction**: Developers must fix violations before committing
2. **Setup Overhead**: Pre-commit hooks must be installed
3. **CI Time**: Adds 3-5 minutes to pipeline
4. **Strictness**: No bypass mechanism (emergency procedures required)

### Neutral

1. **Learning Curve**: New developers must learn quality standards
2. **False Positive Risk**: Static analysis may flag safe code (whitelist exists)
3. **Maintenance**: Quality gates need updates as platform evolves

## Implementation Details

### Pre-Commit Hook Structure

**Architecture**:
```bash
#!/bin/bash
set -e  # Exit on first error

# 1. Setup (colors, functions)
# 2. Dependency check (mix deps.get)
# 3. Code formatting (mix format --check-formatted)
# 4. Compilation checks (dev, test, prod)
# 5. Credo strict mode
# 6. Static analysis gates (4 checks)
# 7. Test suite execution
# 8. Success summary
```

**Performance Optimization**:
- Run checks in optimal order (fast fail early)
- Cache dependencies between runs
- Parallel execution where possible
- Skip expensive checks if earlier ones fail

**Error Reporting**:
```bash
# Example output for violation
❌ MEMORY SAFETY VIOLATION: String.to_atom found in production code

lib/foo.ex:42: String.to_atom(user_input)

String.to_atom/1 creates unbounded atoms → memory leak vulnerability
Use String.to_existing_atom/1 with whitelist instead:

  @valid_atoms ~w(foo bar baz)a
  def process(name) when name in @valid_atoms, do: name
```

### CI Pipeline Structure

**Job Dependencies**:
```mermaid
graph TD
  A[Checkout Code] --> B[Setup Elixir]
  B --> C[Install Dependencies]
  C --> D[Zero Warning Compilation]
  C --> E[Credo Strict]
  C --> F[Static Analysis]
  D --> G[Report Results]
  E --> G
  F --> G
```

**Parallelization**:
- Compilation checks: Sequential (dependencies)
- Static analysis: Parallel (independent)
- Result aggregation: Final step

**Artifact Generation**:
- `quality-violations.json` - Machine-readable violations
- `quality-report.md` - Human-readable summary
- `coverage-report.html` - Test coverage visualization

### Whitelist Management

**Configuration File**: `config/quality_gates_whitelist.exs`

```elixir
config :quality_gates, :static_analysis,
  # String.to_atom whitelist (compile-time only)
  atom_whitelist: [
    "config/**/*.exs",
    "test/support/**/*.ex",
    "priv/repo/migrations/**/*.exs"
  ],

  # Process.sleep whitelist (test code only)
  sleep_whitelist: [
    "test/**/*_test.exs"
  ],

  # TODO format exemptions (temporary)
  todo_exemptions: [
    # "legacy/old_module.ex"  # Uncomment for specific files
  ]
```

**Whitelist Review Process**:
1. Quarterly audit of all whitelist entries
2. Remove obsolete exemptions
3. Document justification for remaining entries
4. Approval required for new entries

## Emergency Procedures

### Bypassing Quality Gates (Emergency Only)

**When Allowed**:
- Production outage requiring immediate hotfix
- Security vulnerability requiring urgent patch
- System-wide failure blocking all work

**Emergency Override Process**:

1. **Get Approval**:
   - Contact on-call architect
   - Document emergency reason
   - Create incident ticket

2. **Disable Pre-Commit Hook** (Local):
   ```bash
   # Temporary disable (one commit only)
   git commit --no-verify -m "EMERGENCY: Fix production outage [INCIDENT-123]"
   ```

3. **Force Merge** (CI):
   - Only repository admin can override
   - Requires manual approval from 2 senior engineers
   - Must create follow-up ticket to fix violations

4. **Post-Emergency Cleanup**:
   - Fix violations within 24 hours
   - Submit follow-up PR with quality gates enabled
   - Document incident in post-mortem

**Never Bypass For**:
- Convenience
- Deadline pressure
- "Just this once" violations
- Experimental features

## Monitoring and Alerting

### Real-Time Monitoring

**Dashboard Metrics**:
- Quality gate pass rate (last 24h)
- Average time to fix violations
- Violations by category (current count)
- Top violating modules

**Alert Rules**:
```yaml
# Critical: Quality gates failing repeatedly
alert: QualityGateFailureSpike
expr: rate(quality_gates_failures[10m]) > 0.5
severity: critical
message: "Quality gates failing > 50% of time - check CI"

# Warning: Violations increasing
alert: ViolationTrendIncreasing
expr: deriv(total_violations[1h]) > 0
severity: warning
message: "Violation count trending upward"
```

### Weekly Reports

**Automated Report Generation**:
```bash
mix quality.weekly_report
```

**Report Contents**:
- Quality score trend (last 4 weeks)
- Violations fixed this week
- New violations introduced
- Top contributors (most violations fixed)
- Modules needing attention

## Training and Onboarding

### Developer Onboarding Checklist

- [ ] Install pre-commit hooks: `./scripts/setup-quality-gates.sh`
- [ ] Read ADR-001, ADR-002, ADR-003, ADR-004, ADR-005
- [ ] Run local quality check: `mix quality.gates`
- [ ] Review violation examples in docs/
- [ ] Complete quality gates training module

### Training Materials

**Documentation**:
- [Quality Gates Quick Reference](../STATIC_ANALYSIS_QUICK_REFERENCE.md)
- [Refactoring Patterns](../refactoring-patterns/)
- [Common Pitfalls](../common-pitfalls.md)

**Interactive Training**:
- Code kata: Fix 5 violations
- Pair programming: Review PR with violations
- Team workshop: Quality gates architecture

## Migration Strategy

### Phase 1: Infrastructure Setup (COMPLETED)

- ✅ Pre-commit hooks implemented
- ✅ CI pipeline configured
- ✅ Static analysis scripts created
- ✅ Whitelist configuration established

### Phase 2: Critical Violation Elimination (COMPLETED)

- ✅ Decimal guard detox (4/4 violations)
- ✅ Process.sleep pilot (45/45 critical violations)
- ✅ String.to_atom pilot (32/32 input boundary violations)

### Phase 3: Platform-Wide Cleanup (IN PROGRESS)

- 🚧 Remaining Process.sleep (558 in tests)
- 🚧 Remaining String.to_atom (143 in internal code)
- 🚧 TODO triage and ticket creation

### Phase 4: Continuous Improvement (ONGOING)

- 📋 Add new static analysis rules
- 📋 Improve detection accuracy
- 📋 Reduce false positive rate
- 📋 Integrate additional tools (Dialyzer, Sobelow)

## References

- **Pre-Commit Hook**: `.githooks/pre-commit`
- **CI Configuration**: `.github/workflows/quality-gates.yml`
- **Whitelist Config**: `config/quality_gates_whitelist.exs`
- **Setup Script**: `scripts/setup-quality-gates.sh`
- **CLAUDE.md**: Section 4 - Zero-Warning + Static Analysis Policy
- **Related ADRs**: ADR-001, ADR-002, ADR-003, ADR-004

## Tools and Technologies

**Static Analysis Tools**:
- `grep` - Basic pattern matching
- `mix compile --warnings-as-errors` - Compiler enforcement
- `mix credo --strict` - Style and code quality
- `mix format` - Code formatting
- (Planned) `dialyzer` - Type checking
- (Planned) `sobelow` - Security scanning

**CI/CD Platform**:
- GitHub Actions (current)
- GitLab CI (alternative)
- Jenkins (enterprise option)

**Metrics Backend**:
- Phoenix Telemetry (instrumentation)
- StatsD (metrics collection)
- Prometheus (metrics storage)
- Grafana (visualization)

## Future Enhancements

### Planned Improvements

1. **Dialyzer Integration**: Static type checking for type safety
2. **Sobelow Integration**: Security vulnerability scanning
3. **Coverage Enforcement**: Minimum test coverage requirements (80%)
4. **Performance Regression Detection**: Alert on performance degradation
5. **Dependency Audit**: Check for vulnerable dependencies
6. **License Compliance**: Verify compatible open-source licenses

### Advanced Features

1. **ML-Based Violation Prediction**: Predict which modules likely to have violations
2. **Auto-Fix Suggestions**: Generate patches for common violations
3. **Team Quality Leaderboard**: Gamify quality improvements
4. **Quality Budget**: Allocate "violation budget" per sprint

## Revision History

- **2025-10-19**: Initial version - Static analysis quality gates enforcement

---

**Authority**: This ADR has infrastructure-level authority - all code MUST pass quality gates. No exceptions without emergency procedures. Enforced automatically by CI/CD pipeline.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
