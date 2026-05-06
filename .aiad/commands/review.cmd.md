
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/review`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /review - Command Specification

**Command**: `/review` **Agent**: `supreme-coordinator` **Category**: collaboration **Priority**:
normal

## Description

Comprehensive code review with multi-agent analysis, security assessment, and quality gates
enforcement

## Command Specification

`command-spec yaml command-spec: id: "review" name: "/review" version: "1.0.0" agent: "supreme-coordinator" invocation: prefix: "/" argument_hint: "[SCOPE] [FOCUS-AREA]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "collaboration" priority: "normal" source: ".claude/commands/review.md" migrated_at: "2025-11-13T20:11:36.360881Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **supreme-coordinator** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/review "apps/prismatic_web/lib/auth" "security"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🔍 /review - Comprehensive Code Review Command

| Attribute | Value | |-----------|-------| | **Classification** | COMPREHENSIVE CODE REVIEW | |
**Operational Authority** | Multi-Agent QA Council | | **Mission Type** | Comprehensive Code Review
| | **Auto-Routing** | INTELLIGENT QA EXPERT DISCOVERY | | **Output** | REVIEW REPORT + SECURITY +
PERFORMANCE + RECOMMENDATIONS |

Comprehensive multi-agent code review with security assessment, performance analysis, and actionable
improvement recommendations.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Scope** | $1 (file\|module\|component\|system\|all)
| | **Focus Area** | $2 (security\|performance\|quality\|compliance\|all) | | **Agent Discovery** |
AUTOMATIC (QA + domain experts) | | **Review Depth** | COMPREHENSIVE (code, architecture, security,
performance) | | **Output Format** | Reports, scores, recommendations, action plans |

## Command Workflow

```
USER INPUT: /review "storage-adapter" "security"
    ↓
PHASE 1: SCOPE ANALYSIS & AGENT DISCOVERY
    ├── Parse review scope and focus area
    ├── Identify affected code areas
    ├── Discover relevant QA experts
    ├── Select optimal review team
    └── Initialize review workspace
    ↓
PHASE 2: MULTI-DIMENSIONAL CODE ANALYSIS
    ├── Static code analysis (Credo, Dialyzer)
    ├── Security vulnerability scanning (Sobelow)
    ├── Performance pattern analysis
    ├── Architecture consistency check
    └── Best practices compliance
    ↓
PHASE 3: EXPERT REVIEW COORDINATION
    ├── QA Review Specialist: Code quality assessment
    ├── Security Expert: Vulnerability analysis
    ├── Performance Engineer: Performance review
    ├── Domain Specialist: Domain-specific patterns
    └── Consolidate findings
    ↓
PHASE 4: QUALITY SCORING & PRIORITIZATION
    ├── Calculate quality scores
    ├── Prioritize issues by severity
    ├── Generate improvement roadmap
    ├── Estimate effort requirements
    └── Risk assessment
    ↓
PHASE 5: REPORT GENERATION & RECOMMENDATIONS
    ├── Comprehensive review report
    ├── Security assessment summary
    ├── Performance optimization plan
    ├── Actionable improvement tasks
    └── Quality tracking dashboard
```

## Review Scope Specifications

### File-Level Review

```typescript
interface FileReview {
  target: string;           // Specific file path
  analysis: {
    syntax: boolean;        // Code syntax and style
    patterns: boolean;      // Design patterns usage
    security: boolean;      // Security vulnerabilities
    performance: boolean;   // Performance implications
    testing: boolean;       // Test coverage and quality
  };
  depth: 'surface' | 'deep' | 'comprehensive';
}
```

### Module-Level Review

```typescript
interface ModuleReview {
  target: string;           // Module or namespace
  analysis: {
    architecture: boolean;  // Module architecture
    interfaces: boolean;    // API design and contracts
    dependencies: boolean;  // Dependency management
    cohesion: boolean;      // Module cohesion
    coupling: boolean;      // Inter-module coupling
  };
  scope: 'module' | 'related-modules' | 'ecosystem';
}
```

### System-Level Review

```typescript
interface SystemReview {
  target: string;           // System or application
  analysis: {
    architecture: boolean;  // Overall system architecture
    scalability: boolean;   // Scalability patterns
    security: boolean;      // System security posture
    reliability: boolean;   // Error handling and resilience
    maintainability: boolean; // Code maintainability
  };
  depth: 'overview' | 'detailed' | 'comprehensive';
}
```

## Agent Discovery Algorithm

### Review-Specific Agent Selection

```typescript
interface ReviewAgentDiscovery {
  // Phase 1: Core QA Team (Always Included)
  selectCoreTeam(): QATeam {
    return {
      lead: 'qa-review-specialist',        // Always lead reviewer
      security: 'security-specialist',     // Security assessment
      performance: 'backend-performance-engineer', // Performance review
      testing: 'qa-testing-specialist'     // Test quality review
    };
  }

  // Phase 2: Domain Specialists (Context-Dependent)
  selectDomainExperts(scope: ReviewScope): DomainExperts {
    const experts = [];

    if (scope.includes('storage')) {
      experts.push('storage-architecture-expert');
    }
    if (scope.includes('liveview') || scope.includes('web')) {
      experts.push('phoenix-liveview-specialist');
    }
    if (scope.includes('database') || scope.includes('ecto')) {
      experts.push('database-core-specialist');
    }
    if (scope.includes('elixir') || scope.includes('otp')) {
      experts.push('elixir-core-specialist');
    }

    return experts;
  }

  // Phase 3: Focus Area Specialists (Focus-Dependent)
  selectFocusExperts(focus: FocusArea): FocusExperts {
    switch (focus) {
      case 'security':
        return ['security-specialist', 'penetration-testing-specialist'];
      case 'performance':
        return ['backend-performance-engineer', 'performance-optimization-conductor'];
      case 'compliance':
        return ['regulatory-compliance-risk-specialist'];
      case 'architecture':
        return ['prismatic-guru', 'storage-architecture-expert'];
      default:
        return [];
    }
  }
}
```

## Multi-Agent Review Process

### 1. Code Quality Assessment (qa-review-specialist)

```elixir
# Review focus areas:
quality_assessment = %{
  code_style: check_mix_format_compliance(),
  documentation: assess_documentation_coverage(),
  naming: evaluate_naming_conventions(),
  complexity: measure_cognitive_complexity(),
  patterns: validate_design_patterns(),
  maintainability: calculate_maintainability_index(),
  test_coverage: analyze_test_coverage(),
  technical_debt: identify_technical_debt()
}
```

### 2. Security Analysis (security-specialist)

```elixir
# Security assessment areas:
security_analysis = %{
  vulnerabilities: scan_known_vulnerabilities(),
  input_validation: check_input_sanitization(),
  authentication: review_auth_mechanisms(),
  authorization: validate_access_controls(),
  data_protection: assess_data_encryption(),
  secrets_management: check_secrets_handling(),
  injection_attacks: scan_injection_vectors(),
  owasp_compliance: validate_owasp_top_10()
}
```

### 3. Performance Analysis (backend-performance-engineer)

```elixir
# Performance assessment areas:
performance_analysis = %{
  algorithmic_complexity: analyze_big_o_complexity(),
  memory_usage: assess_memory_patterns(),
  database_queries: review_query_efficiency(),
  caching_strategy: evaluate_caching_usage(),
  concurrency: analyze_concurrent_operations(),
  bottlenecks: identify_potential_bottlenecks(),
  resource_utilization: check_resource_efficiency(),
  scalability: assess_scaling_characteristics()
}
```

## Review Output Format

### Comprehensive Review Report

```markdown
# 🔍 Code Review Report: [Component Name]

## Executive Summary
- **Overall Quality Score**: 8.7/10 (Excellent)
- **Security Rating**: 9.2/10 (Very Secure)
- **Performance Score**: 7.8/10 (Good)
- **Critical Issues**: 0
- **High Priority Issues**: 2
- **Medium Priority Issues**: 8
- **Low Priority Issues**: 15

## Review Scope
- **Target**: apps/prismatic_storage_ets/
- **Focus Area**: Security & Performance
- **Files Reviewed**: 12
- **Lines of Code**: 2,847
- **Test Coverage**: 94.3%

## Agent Contributions
### QA Review Specialist (Lead)
- Code quality assessment
- Design pattern validation
- Technical debt identification

### Security Specialist
- Vulnerability scanning
- OWASP Top 10 compliance
- Security pattern validation

### Backend Performance Engineer
- Performance bottleneck analysis
- Memory usage assessment
- Optimization recommendations

### Elixir Core Specialist
- OTP pattern compliance
- Functional programming practices
- Elixir-specific optimizations

## Findings Summary

### Critical Issues (0)
*No critical issues found.*

### High Priority Issues (2)
1. **Potential Memory Leak in Cache Cleanup**
   - **Location**: `lib/ets_adapter.ex:156`
   - **Severity**: High
   - **Impact**: Memory consumption growth over time
   - **Recommendation**: Implement periodic cleanup process
   - **Effort**: 2-4 hours

2. **Unvalidated Input in Query Handler**
   - **Location**: `lib/query_builder.ex:89`
   - **Severity**: High
   - **Impact**: Potential injection attack vector
   - **Recommendation**: Add input validation and sanitization
   - **Effort**: 1-2 hours

### Medium Priority Issues (8)
[Detailed list of medium priority issues...]

### Low Priority Issues (15)
[Detailed list of low priority issues...]

## Quality Metrics

### Code Quality (8.7/10)
- **Style Compliance**: 98% (mix format passing)
- **Documentation Coverage**: 89%
- **Naming Conventions**: 94% compliance
- **Complexity Score**: 2.3 (Low complexity)
- **Design Patterns**: Appropriate usage

### Security Assessment (9.2/10)
- **Vulnerability Scan**: Clean (0 known vulnerabilities)
- **Input Validation**: 95% coverage
- **Authentication**: Robust implementation
- **Authorization**: Proper access controls
- **Data Protection**: Strong encryption usage
- **OWASP Compliance**: 9/10 categories compliant

### Performance Analysis (7.8/10)
- **Algorithmic Efficiency**: Good (O(log n) average)
- **Memory Usage**: Moderate (room for optimization)
- **Database Patterns**: Efficient queries
- **Caching Strategy**: Well implemented
- **Concurrency**: Safe concurrent operations

## Improvement Roadmap

### Immediate Actions (Next Sprint)
1. Fix high priority security issue in query handler
2. Implement memory cleanup process
3. Add missing input validations

### Short Term (Next 2 Sprints)
1. Optimize memory usage patterns
2. Enhance error handling coverage
3. Improve documentation completeness
4. Add performance monitoring

### Long Term (Next Quarter)
1. Refactor complex functions
2. Implement advanced caching strategies
3. Add comprehensive integration tests
4. Performance optimization initiative

## Automated Tool Results

### Static Analysis (Credo)
```

Enabled checks: 89, Total issues: 12 Priority categories: Consistency: 8 issues Design: 3 issues
Readability: 1 issue

```

### Type Analysis (Dialyzer)
```

No discrepancies found. Type coverage: 96.7%

```

### Security Scan (Sobelow)
```

Scanned: 12 files High confidence: 0 findings Medium confidence: 1 finding Low confidence: 2
findings

```

### Test Coverage
```

Total Coverage: 94.3% Line Coverage: 94.3% (2,684/2,847 lines) Function Coverage: 97.8% (178/182
functions) Branch Coverage: 89.7% (312/348 branches)

```

## Recommendations by Category

### Security Hardening
- Implement input validation framework
- Add rate limiting to public endpoints
- Enhance logging for security events
- Regular dependency vulnerability scanning

### Performance Optimization
- Implement lazy loading for large datasets
- Add connection pooling optimization
- Cache frequently accessed data
- Monitor and profile memory usage

### Code Quality Improvements
- Extract complex functions into smaller units
- Add comprehensive error handling
- Improve test coverage for edge cases
- Enhance documentation with examples

### Architecture Enhancements
- Consider implementing circuit breaker pattern
- Add health check endpoints
- Implement distributed tracing
- Design graceful degradation strategies

## Next Steps

### Immediate (This Week)
- [ ] Fix high priority security vulnerability
- [ ] Implement memory cleanup process
- [ ] Review and approve medium priority fixes

### Short Term (Next 2 Weeks)
- [ ] Performance optimization implementation
- [ ] Enhanced error handling
- [ ] Documentation improvements
- [ ] Additional security hardening

### Follow-up Review
- **Recommended Timeline**: 2 weeks after fixes
- **Focus Areas**: Verify fixes, performance impact
- **Success Criteria**: All high priority issues resolved

## Quality Gates Status

✅ **Code Style**: PASS (mix format compliant)
✅ **Security Scan**: PASS (no critical vulnerabilities)
✅ **Type Safety**: PASS (Dialyzer clean)
⚠️ **Performance**: WARNING (memory optimization needed)
✅ **Test Coverage**: PASS (>90% coverage)
✅ **Documentation**: PASS (>85% coverage)

## Contact & Support

For questions about this review:
- **Lead Reviewer**: qa-review-specialist
- **Security Contact**: security-specialist
- **Performance Contact**: backend-performance-engineer
- **Escalation**: prismatic-supreme-commander
```

## Usage Examples

### Example 1: Security-Focused Review

```bash
/review "apps/prismatic_web/lib/auth" "security"

# Output:
🔍 REVIEW TEAM ASSEMBLED
Lead: qa-review-specialist
Security: security-specialist
Domain: phoenix-liveview-specialist
Testing: qa-testing-specialist

📋 SECURITY-FOCUSED REVIEW INITIATED
Target: Authentication module
Focus: Security vulnerabilities and patterns
Scope: 8 files, 1,247 lines of code

[Comprehensive security assessment with OWASP compliance check]
```

### Example 2: Performance Review

```bash
/review "lib/storage/query_optimizer.ex" "performance"

# Output:
🔍 PERFORMANCE REVIEW INITIATED
Lead: qa-review-specialist
Performance: backend-performance-engineer
Domain: storage-architecture-expert

📊 PERFORMANCE ANALYSIS RESULTS
Algorithmic Complexity: O(n log n) - Acceptable
Memory Usage: 15.7MB average - Optimization recommended
Query Efficiency: 98.5% optimal - Excellent

[Detailed performance optimization recommendations]
```

### Example 3: Comprehensive System Review

```bash
/review "apps/prismatic" "all"

# Output:
🔍 COMPREHENSIVE SYSTEM REVIEW
Team: 8 agents deployed
Scope: Entire application (47 files)
Analysis: Quality + Security + Performance + Architecture

📈 REVIEW PROGRESS
Phase 1: Static Analysis ✅ Complete
Phase 2: Security Scan ✅ Complete
Phase 3: Performance Analysis ⏳ In Progress
Phase 4: Expert Review ⏳ Pending
Phase 5: Report Generation ⏳ Pending

[Multi-dimensional analysis with comprehensive report]
```

## Integration with Development Workflow

### Pre-Commit Review

```bash
# .git/hooks/pre-commit
#!/bin/bash
if [ -n "$(git diff --cached --name-only)" ]; then
  /review "$(git diff --cached --name-only)" "quality"
fi
```

### CI/CD Integration

```yaml
# .github/workflows/code-review.yml
name: Automated Code Review
on: [pull_request]
jobs:
  review:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Code Review
        run: /review "changed-files" "security"
```

### IDE Integration

```bash
# VS Code task.json
{
  "label": "Code Review",
  "type": "shell",
  "command": "/review",
  "args": ["${file}", "quality"],
  "group": "build"
}
```

## Quality Assurance Framework

### Review Quality Gates

```
GATE 1: SCOPE VALIDATION
├── Valid review target identified
├── Appropriate focus area selected
├── Agent team assembly complete
└── PASS/FAIL

GATE 2: ANALYSIS COMPLETENESS
├── Static analysis executed
├── Security scan completed
├── Performance assessment done
├── Expert review finished
└── PASS/FAIL

GATE 3: FINDING VALIDATION
├── Issues properly categorized
├── Severity levels assigned
├── Recommendations actionable
├── Effort estimates provided
└── PASS/FAIL

GATE 4: REPORT QUALITY
├── Comprehensive coverage
├── Clear recommendations
├── Actionable next steps
├── Quality metrics included
└── PASS/FAIL

ALL GATES MUST PASS FOR COMPLETE REVIEW
```

### Success Metrics - **Review Coverage**: 100% of requested scope - **Issue Detection**: >95% of
actual issues found - **False Positive Rate**: <5% of reported issues - **Actionability**: >90% of
recommendations implementable - **Time to Value**: Review complete within estimated duration

---

**SUPREME COMMAND NOTE**: This review command enforces enterprise-grade code quality through
comprehensive multi-agent analysis. All reviews include mandatory security assessment and
performance evaluation to maintain platform integrity and operational excellence.

---

**Migration Information**: - **Source**: .claude/commands/review.md - **Migrated**:
2025-11-13T20:11:36.362324Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
