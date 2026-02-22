# AI-Assisted Debugging Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: AI-Assisted Debugging
**Version**: 1.0.0
**Classification**: Crisis Response Operations
**Domain**: Bug Resolution + Root Cause Analysis
**Authority**: Platform Command
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/AI-ASSISTED-DEBUGGING.md

## Workflow Specification

```yaml
workflow-spec:
  id: "ai-assisted-debugging"
  name: "AI-Assisted Debugging"
  version: "1.0.0"
  description: "Collaborative debugging with AI agents achieving 60-80% faster bug resolution through stack trace analysis, root cause identification, and comprehensive fix implementation"

  agents:
    primary: "debugging-specialist"
    support:
      - "database-core-specialist"
      - "qa-testing-specialist"
      - "log-analysis-specialist"

  commands:
    primary: "/debug"
    integration:
      - "/fix"
      - "/investigate"
      - "/test"

  phases:
    - id: "triage"
      name: "Bug Triage & Context Load"
      duration: "3min"
      actions:
        - "load_context"
        - "categorize_bug"
        - "estimate_severity"

    - id: "analysis"
      name: "Stack Trace Analysis"
      duration: "5min"
      actions:
        - "parse_stack_trace"
        - "identify_root_cause"
        - "create_fix_plan"

    - id: "implementation"
      name: "Implement Fix with Safety"
      duration: "20min"
      actions:
        - "fix_primary_bug"
        - "add_validation"
        - "safety_checks"

    - id: "testing"
      name: "Comprehensive Testing"
      duration: "15min"
      actions:
        - "regression_tests"
        - "edge_case_tests"
        - "coverage_verification"

    - id: "documentation"
      name: "Root Cause Documentation"
      duration: "5min"
      actions:
        - "create_bug_report"
        - "lessons_learned"
        - "prevention_measures"

    - id: "deployment"
      name: "Quality Gates & Deployment"
      duration: "5min"
      actions:
        - "quality_verification"
        - "create_commit"
        - "prepare_deployment"

  triggers:
    - type: "command"
      command: "/debug"
    - type: "event"
      event: "error_reported"

  success_criteria:
    resolution_time: "60-80% faster"
    regression_coverage: "100%"
    root_cause_identified: true
```

## Overview

This workflow demonstrates collaborative debugging with AI agents on the Prismatic Platform. From stack trace analysis to root cause identification and fix implementation, AI agents accelerate bug resolution by 60-80%.

## Key Benefits

- **60-80% faster bug resolution** (stack trace -> fix -> test)
- **Root cause analysis** (not just symptom fixing)
- **Comprehensive test coverage** (prevent regression)
- **Quality-gated fixes** (zero warnings, Credo compliance)

## Phase 1: Bug Triage & Context Load (3 minutes)

**Human Action**: Report bug with details

```
Bug Report:
- URL: /admin/users?page=5&filter=active
- Error: Ecto.NoResultsError on line 234
- Frequency: Happens on pages beyond page 3
- Impact: Admin dashboard unusable, P1 severity
```

**AI Response**: Automatic context load + bug triage

```markdown
## Bug Triage Analysis

**Severity**: P1 (High) - Admin dashboard unusable
**Category**: Ecto query error (pagination issue)
**Estimated Time**: 30-45 minutes
**Agents Required**: database-core-specialist + qa-testing-specialist

**Initial Hypothesis**:
- Pagination query expects results but gets empty set
- Likely cause: Offset/limit calculation error
```

## Phase 2: Stack Trace Analysis (5 minutes)

**Human Action**: Provide full stack trace

**AI Analysis**: Root cause identification

```markdown
## Root Cause Analysis - IDENTIFIED

**Problem**: `Repo.one!/1` used instead of `Repo.all/1`

**Code (INCORRECT)**:
```elixir
users = query |> Repo.one!()  # Expects EXACTLY 1 result
```

**Why It Fails**:
- Pages 1-4: Returns 10 results each -> Works
- Page 5: Returns 2 results -> Repo.one! expects 1, throws error

**Fix Required**:
```elixir
users = query |> Repo.all()  # Returns list (empty or populated)
```

**Additional Issues Found**:
1. No validation for page number
2. No handling for empty results
3. Missing test coverage for pagination
```

## Phase 3: Implement Fix with Safety Checks (20 minutes)

**Agent**: database-core-specialist

**Fix Implementation**:
1. Change `Repo.one!()` -> `Repo.all()`
2. Add page validation (bounds checking)
3. Add `count_users/1` function for total pages
4. Handle empty results gracefully

**Safety Checks**:
```bash
mix compile --warnings-as-errors  # 0 warnings
mix credo --strict  # All checks pass
```

## Phase 4: Comprehensive Testing (15 minutes)

**Agent**: qa-testing-specialist generates regression tests

**Test Categories**:
1. **Pagination Edge Cases** (8 tests)
   - Page 1 loads correctly
   - Last page with partial results (BUG FIX TEST)
   - Out-of-bounds page redirects
   - Invalid page handling

2. **New Function Tests** (3 tests)
   - count_users/1 without filters
   - count_users/1 with status filter
   - count_users/1 with no matches

**Coverage**: 100% for pagination logic

## Phase 5: Root Cause Documentation (5 minutes)

**Create Bug Report**: `.claude/bugs/YYYY-MM-DD-<description>.md`

```markdown
# Bug Report - [Title]

**Severity**: P1
**Status**: RESOLVED
**Resolution Time**: 35 minutes

## Summary
[What happened]

## Root Cause
[Why it happened]

## Fix
[What was changed]

## Prevention
[How to prevent recurrence]

## Test Coverage
[Tests added]
```

## Phase 6: Quality Gates & Deployment (5 minutes)

**Verification**:
```bash
mix compile --warnings-as-errors --force  # dev
MIX_ENV=test mix compile --warnings-as-errors  # test
MIX_ENV=prod mix compile --warnings-as-errors  # prod
mix credo --strict
mix quality.gates
mix test
mix phx.server  # Server starts without errors
```

**Commit Creation**:
```bash
git commit -m "fix(scope): description

Root Cause: [explanation]
Changes: [list]
Tests: [count] new tests added

Co-Authored-By: Claude <noreply@anthropic.com>"
```

## Advanced Debugging Patterns

### Pattern 1: Production Log Analysis

```
Human: "Here are production error logs [paste]"
AI: [analyzes patterns, frequency, affected users]
```

### Pattern 2: Distributed Tracing

```
Human: "Analyze this trace ID: abc123"
AI: [identifies bottlenecks, query times, N+1 patterns]
```

### Pattern 3: Performance Regression Detection

```
Human: "Response times increased 3x after deployment"
AI: [git bisect analysis, identifies culprit commit]
```

### Pattern 4: Race Condition Analysis

```
Human: "Bug only happens 1 in 10 times"
AI: [concurrency analysis, atomic operation suggestions]
```

## AI Productivity Multipliers

| Task | AI Time | Manual Time | Savings |
|------|---------|-------------|---------|
| Stack Trace Analysis | 5 min | 20-30 min | 80% |
| Root Cause Identification | Instant | 30-60 min | 95% |
| Fix Implementation | 20 min | 45-60 min | 60% |
| Test Generation | AI-generated | 60+ min | 90% |
| Documentation | Auto-generated | 20+ min | 85% |

**Total Time Savings**: 60-70% compared to manual debugging

## Troubleshooting

### Can't Reproduce Locally

```
/debug --analyze-environment
# Identifies production vs development differences
```

### Intermittent Bug

```
/debug --race-condition-analysis
# Analyzes concurrency patterns
```

### Performance Regression

```
/debug --git-bisect
# Finds culprit commit through bisection
```

## Integration Points

- **AIAD Agents**: 4 specialist agents coordinated
- **Quality Gates**: Mandatory verification
- **Session Context**: Bug report saved for future
- **Regression Prevention**: Tests prevent recurrence

---

**Classification**: Crisis Response | **Authority**: Platform Command | **Time Savings**: 60-80%

*Collaborative AI-assisted debugging workflow achieving 60-80% faster bug resolution with comprehensive root cause analysis and regression prevention.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
