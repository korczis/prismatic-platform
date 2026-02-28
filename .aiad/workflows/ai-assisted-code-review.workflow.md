# AI-Assisted Code Review Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: AI-Assisted Code Review
**Version**: 1.0.0
**Classification**: Quality Assurance Operations
**Domain**: Code Review + Security Analysis
**Authority**: QA Specialist
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/AI-ASSISTED-CODE-REVIEW.md

## Workflow Specification

```yaml
workflow-spec:
  id: "ai-assisted-code-review"
  name: "AI-Assisted Code Review"
  version: "1.0.0"
  description: "Comprehensive code review with AI agents achieving 70-80% faster reviews while improving quality through systematic analysis of security, performance, correctness, and style"

  agents:
    primary: "code-review-specialist"
    support:
      - "security-audit-specialist"
      - "performance-optimization-conductor"
      - "qa-testing-specialist"

  commands:
    primary: "/review"
    integration:
      - "/security-audit"
      - "/perf-profile"
      - "/test"

  phases:
    - id: "context_load"
      name: "Review Request & Context Load"
      duration: "2min"
      actions:
        - "load_session_context"
        - "analyze_scope"
        - "select_agents"

    - id: "security_analysis"
      name: "Automated Security Analysis"
      duration: "10min"
      actions:
        - "owasp_scan"
        - "vulnerability_detection"
        - "compliance_check"

    - id: "performance_analysis"
      name: "Performance Analysis"
      duration: "5min"
      actions:
        - "bottleneck_detection"
        - "optimization_suggestions"

    - id: "correctness_style"
      name: "Correctness & Style Review"
      duration: "10min"
      actions:
        - "logic_verification"
        - "credo_compliance"
        - "style_consistency"

    - id: "test_coverage"
      name: "Test Coverage Analysis"
      duration: "8min"
      actions:
        - "coverage_assessment"
        - "edge_case_detection"
        - "test_generation"

    - id: "summary"
      name: "Final Review Summary"
      duration: "2min"
      actions:
        - "compile_findings"
        - "generate_recommendations"
        - "decision_output"

  triggers:
    - type: "command"
      command: "/review"
    - type: "event"
      event: "pull_request_created"

  success_criteria:
    review_time_reduction: ">=70%"
    security_coverage: "100%"
    false_positive_rate: "<=5%"
```

## Overview

This workflow demonstrates comprehensive code review with AI agents on the Prismatic Platform. From security analysis to performance optimization, AI agents accelerate code review by 70-80% while improving review quality through systematic analysis.

## Key Benefits

- **70-80% faster reviews** (automatic security, performance, style checks)
- **Comprehensive coverage** (security, performance, correctness, style)
- **Consistent standards** (zero warnings, Credo compliance, best practices)
- **Learning opportunity** (AI explains issues and suggests improvements)

## Phase 1: Review Request & Context Load (2 minutes)

**Human Action**: Submit pull request or request review

**AI Response**: Automatic context load + review scope analysis

```markdown
## Code Review Scope Analysis

**Branch**: feature/user-authentication
**Files Changed**: 8 files (+450 lines, -120 lines)
**Scope**: User authentication system with JWT tokens

**Review Categories**:
- Security (HIGH PRIORITY - authentication code)
- Performance (MEDIUM - token operations)
- Correctness (HIGH - login/logout logic)
- Style (LOW - formatting, conventions)
- Documentation (MEDIUM - public APIs)
- Tests (HIGH - security-critical code)

**Agents Selected**:
- security-audit-specialist (OWASP compliance)
- code-review-automation-agent (style, conventions)
- qa-testing-specialist (test coverage)
- performance-optimization-conductor (token performance)
```

## Phase 2: Automated Security Analysis (10 minutes)

**Agent**: security-audit-specialist performs OWASP Top 10 scan

**Key Checks**:
1. Hardcoded secrets (CWE-798)
2. Missing token expiration (CWE-613)
3. Rate limiting on authentication (CWE-307)
4. Timing attacks (CWE-208)
5. Security headers (CWE-16)

**Output**: Security Analysis Report with scoring and recommendations

## Phase 3: Performance Analysis (5 minutes)

**Agent**: performance-optimization-conductor analyzes hot paths

**Key Checks**:
1. Token generation performance
2. Database query optimization
3. Caching opportunities
4. N+1 query detection

**Output**: Performance Analysis Report with optimization suggestions

## Phase 4: Correctness & Style Review (10 minutes)

**Agent**: code-review-automation-agent checks correctness and style

**Key Checks**:
1. Error handling completeness
2. Race condition detection
3. Module documentation
4. Line length violations
5. Credo compliance

**Output**: Correctness & Style Analysis Report

## Phase 5: Test Coverage Analysis (8 minutes)

**Agent**: qa-testing-specialist analyzes test coverage

**Key Checks**:
1. Current coverage percentage
2. Missing edge case tests
3. Security scenario tests
4. Generated test suggestions

**Output**: Test Coverage Analysis Report with generated tests

## Phase 6: Final Review Summary (2 minutes)

**Compile all findings into actionable review summary**

**Output Format**:
```markdown
## Final Code Review Summary

### DECISION: REQUEST CHANGES / APPROVE

### Issues by Severity
- CRITICAL (Must Fix)
- HIGH (Should Fix)
- MEDIUM (Nice to Have)
- LOW (Enhancements)

### Fix Priority Roadmap
Phase 1: Critical Security Fixes
Phase 2: High Priority Fixes
Phase 3: Quality Improvements
Phase 4: Test Coverage

### Merge Checklist
- [ ] Zero compilation warnings
- [ ] All Credo checks pass
- [ ] Security score >= 95/100
- [ ] Test coverage >= 90%
```

## Review Patterns

### Pattern 1: Security-First Review (Strict Mode)

```
/review --mode strict --focus security
# Zero tolerance for any security issues
```

### Pattern 2: Performance-First Review

```
/review --focus performance
# Focus on bottlenecks and scalability
```

### Pattern 3: Test-Driven Review

```
/review --focus testing
# Focus on test coverage and quality
```

## AI Productivity Multipliers

| Task | AI Time | Manual Time | Savings |
|------|---------|-------------|---------|
| Security Analysis | 10 min | 60-90 min | 85% |
| Performance Analysis | 5 min | 30-45 min | 85% |
| Style Check | 10 min | 20-30 min | 60% |
| Test Generation | 8 min | 120+ min | 93% |
| Documentation | 2 min | 15-20 min | 90% |

## Integration Points

- **AIAD Agents**: 4 specialist agents coordinated
- **Quality Gates**: Automated verification
- **CI/CD Pipeline**: Merge request gates
- **MCP Blackboard**: Multi-instance coordination

---

**Classification**: Quality Assurance | **Authority**: QA Specialist | **Time Savings**: 70-80%

*Comprehensive AI-assisted code review workflow achieving 70-80% time savings with systematic coverage of security, performance, correctness, and style.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
