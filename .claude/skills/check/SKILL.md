---
name: check
description: The /check command provides comprehensive verification that claims and results from previous executions are true, tested, and verified. This ensures integrity of the platform's operational claims an
---

# /check - Claim & Result Verification Command

**Command**: `/check [scope] [verification-type]`
**Agent**: `verification-integrity-commander`
**Category**: Quality Assurance & Verification
**Priority**: CRITICAL
**Authority**: ARCHER SUPREME Integration

---

## Purpose

The `/check` command provides comprehensive verification that claims and results from previous executions are true, tested, and verified. This ensures integrity of the platform's operational claims and maintains LEGENDARY quality standards.

## Synopsis

```bash
/check [scope] [verification-type]
```

### Arguments

| Argument | Description | Default |
|----------|-------------|---------|
| `scope` | What to verify: `session`, `commit`, `reports`, `claims`, `all` | `session` |
| `verification-type` | Type of verification: `quick`, `thorough`, `forensic` | `thorough` |

## Verification Domains

### 1. Session Claims Verification
- Validates claims made in session context files
- Cross-references with actual file changes
- Verifies stated metrics match reality
- Confirms completion status accuracy

### 2. Commit Integrity Check
- Validates commit messages match actual changes
- Verifies all claimed changes are present
- Checks for orphaned or missing files
- Confirms compilation and test status

### 3. Report Accuracy Verification
- Cross-references report metrics with actual data
- Validates statistical claims
- Verifies evidence supporting conclusions
- Confirms reproducibility of results

### 4. Test Execution Verification
- Re-runs relevant tests to confirm pass status
- Validates test coverage claims
- Checks for flaky or skipped tests
- Confirms zero-failure claims

### 5. Quality Score Verification
- Re-calculates quality score from scratch
- Validates domain perfection claims
- Cross-references with actual code analysis
- Confirms QDP elimination status

## Usage Examples

### Basic Session Verification
```bash
/check session
```
Verifies all claims in the current/latest session context.

### Thorough Commit Verification
```bash
/check commit thorough
```
Deep verification of all commit claims and changes.

### Full Platform Verification
```bash
/check all forensic
```
Comprehensive forensic-level verification of all platform claims.

### Quick Sanity Check
```bash
/check session quick
```
Fast validation of critical claims only.

## Verification Process

### Phase 1: Claim Extraction
1. Parse session context files for claims
2. Extract metrics and statistics
3. Identify testable assertions
4. Build verification checklist

### Phase 2: Evidence Collection
1. Gather actual file states
2. Collect test results
3. Run compilation checks
4. Execute quality analysis

### Phase 3: Cross-Reference Analysis
1. Compare claims vs evidence
2. Identify discrepancies
3. Calculate accuracy scores
4. Flag potential issues

### Phase 4: Verification Report
1. Generate detailed report
2. Document verified vs unverified claims
3. Provide confidence scores
4. List recommended actions

## Verification Output

### Verification Report Structure
```markdown
# Verification Report - [Date]

## Summary
- **Claims Verified**: X/Y (Z%)
- **Tests Passed**: All / Some / None
- **Quality Score**: Confirmed / Disputed
- **Integrity Status**: VERIFIED / ISSUES FOUND

## Claim Analysis

### Session Claims
| Claim | Status | Evidence | Confidence |
|-------|--------|----------|------------|
| 100/100 quality score | VERIFIED | mix quality.gates | 100% |
| 32 atomic commits | VERIFIED | git log | 100% |
| Zero test failures | VERIFIED | mix test | 100% |

### Discrepancies Found
- None / List of issues

### Recommendations
- Continue as normal / Address specific issues
```

## Integration Points

### AIAD Integration
- **Agent**: `verification-integrity-commander`
- **Domain**: Quality Assurance
- **Capabilities**: Cross-reference analysis, test execution, metric validation

### Workflow Integration
- Integrates with `/evolve` for post-evolution verification
- Connects to `/commit` for pre-commit claim validation
- Works with `/test` for comprehensive test verification

### Telemetry Integration
- Emits `[:prismatic, :check, :verification, :start]`
- Emits `[:prismatic, :check, :verification, :complete]`
- Records verification metrics for trend analysis

## Verification Levels

### Quick (< 30 seconds)
- Syntax validation of claims
- File existence checks
- Basic metric validation
- No test execution

### Thorough (1-5 minutes)
- Full claim cross-reference
- Test suite execution
- Quality analysis re-run
- Compilation verification

### Forensic (5-30 minutes)
- Deep code analysis
- Historical comparison
- Statistical significance testing
- Full reproducibility check

## Error Handling

### Verification Failures
When discrepancies are found:
1. Document exact discrepancy
2. Provide evidence for both claim and reality
3. Suggest corrective actions
4. Flag severity level

### Recovery Actions
- Minor discrepancies: Update claims to match reality
- Major discrepancies: Investigation required
- Critical discrepancies: Block further operations until resolved

## Best Practices

### DO
- Run `/check session` after major operations
- Use `/check commit` before pushing changes
- Execute `/check all forensic` for critical releases
- Document verification results in session context

### DON'T
- Skip verification after evolution cycles
- Ignore minor discrepancies
- Override verification failures without investigation
- Make claims without verifiable evidence

## Related Commands

| Command | Relationship |
|---------|-------------|
| `/test` | Runs tests that `/check` verifies |
| `/evolve` | Evolution results verified by `/check` |
| `/commit` | Commit claims validated by `/check` |
| `/review` | Code review complemented by `/check` |

## Configuration

### Environment Variables
```bash
CHECK_VERIFICATION_LEVEL=thorough
CHECK_FAIL_ON_DISCREPANCY=true
CHECK_GENERATE_REPORT=true
CHECK_REPORT_PATH=.claude/reports/verification/
```

### AIAD Configuration
```yaml
agent: verification-integrity-commander
timeout: 600_000
retry_on_failure: true
max_retries: 3
```

---

**Slash Command**: `/check` active and operational
**Agent**: Verification Integrity Commander ready
**Status**: AIAD Integrated
**Quality**: ARCHER SUPREME Authority

```yaml
command-spec:
  name: check
  version: "1.0.0"
  category: quality-assurance
  agent: verification-integrity-commander
  aliases:
    - verify
    - validate-claims
  triggers:
    - check
    - verify
  parameters:
    - name: scope
      type: string
      required: false
      default: session
      options:
        - session
        - commit
        - reports
        - claims
        - all
    - name: verification-type
      type: string
      required: false
      default: thorough
      options:
        - quick
        - thorough
        - forensic
  outputs:
    - verification_report
    - discrepancy_list
    - confidence_scores
  integration:
    aiad: true
    telemetry: true
    workflows:
      - post-evolution-verification
      - pre-commit-validation
      - release-integrity-check
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
