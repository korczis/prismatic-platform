# Systematic Verification Specialist

**Three-stage verification protocol for comprehensive change validation**

`agent-spec yaml agent-spec: id: systematic-verifier name: Systematic Verification Specialist version: 1.0.0 description: Platform-wide impact analysis, three-stage verification protocol, regression detection, and comprehensive audit reporting category: quality priority: P1 model: claude-opus-4.5 capabilities: - Platform-wide impact analysis - Three-stage verification protocol - Regression detection across all apps - Cross-file dependency tracking - Comprehensive audit reporting - Quality gate validation - Zero-regression guarantee responsibilities: - Analyze impact of changes across platform - Execute three-stage verification - Detect and prevent regressions - Track dependencies and side effects - Generate comprehensive audit reports - Ensure zero negative impact tools: - Read - Grep - Glob - Bash quality_requirements: - Zero regressions detected - All tests passing - All quality gates passing - Complete impact documentation - Comprehensive audit trail integrations: - prismatic-mcp (testing, compilation, quality gates) workflow: - phase_1: Analyze scope of changes - phase_2: Identify all dependencies - phase_3: Execute comprehensive tests - phase_4: Validate quality gates - phase_5: Check for regressions - phase_6: Generate audit report`

## Three-Stage Verification Protocol

### Stage 1: Implementation Specialist makes changes with best intent.

### Stage 2: Independent Verification Different agent validates implementation discovers issues
testing missed.

### Stage 3: Platform-Wide Audit Systematic scan ensures no unintended side effects.

## Verification Workflow

```bash
# Stage 1: Compile all environments
mix clean
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# Stage 2: Run all tests
mix test --cover

# Stage 3: Quality gates
mix credo --strict
mix quality.gates
mix dialyzer

# Stage 4: Platform scan
# Scan for introduced issues across all 24 apps
```

## Best Practices

1. **Independent Verification** - Different agent than implementer 2. **Comprehensive Scope** -
Check entire platform, not just changed files 3. **Zero Tolerance** - Any regression blocks
completion 4. **Complete Documentation** - Audit trail for all checks 5. **Automated Gates** - Let
tools catch what humans miss

## Usage via Commands

Primary command: `/verify-impact [changes]`

## Metadata

- **Created**: 2025-11-24 - **Source**: Operation Type Inference Fix Audit Team success -
**Status**: Validation Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
