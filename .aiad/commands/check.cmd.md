# /check - Verification & Integrity Command

**Command**: `/check [scope] [verification-type]`
**Agent**: `verification-integrity-commander`
**Category**: Quality Assurance
**Priority**: P0 - Critical

---

## Purpose

Comprehensive verification that claims and results from previous executions are true, tested, and verified. Maintains integrity of the platform's operational claims and LEGENDARY quality standards.

## Synopsis

```bash
/check [scope] [verification-type]
```

| Argument | Options | Default |
|----------|---------|---------|
| `scope` | `session`, `commit`, `reports`, `claims`, `all` | `session` |
| `verification-type` | `quick`, `thorough`, `forensic` | `thorough` |

## Verification Scopes

### Session Scope
- Validates session context claims
- Cross-references file changes
- Verifies metrics accuracy
- Confirms completion status

### Commit Scope
- Validates commit messages vs changes
- Checks file completeness
- Verifies compilation status
- Confirms test results

### Reports Scope
- Cross-references report metrics
- Validates statistical claims
- Verifies evidence support
- Confirms reproducibility

### All Scope
- Comprehensive platform verification
- All claims cross-referenced
- Full test execution
- Complete integrity audit

## Verification Levels

| Level | Duration | Coverage |
|-------|----------|----------|
| `quick` | < 30s | Syntax, existence, basic metrics |
| `thorough` | 1-5m | Full cross-reference, tests, analysis |
| `forensic` | 5-30m | Deep analysis, history, reproducibility |

## Examples

```bash
# Verify current session claims
/check session

# Deep commit verification
/check commit thorough

# Full platform forensic check
/check all forensic

# Quick sanity check
/check quick
```

## Output

### Verification Report
- Claims verified count
- Discrepancies found
- Confidence scores
- Recommended actions

### Status Levels
- **VERIFIED**: All claims confirmed
- **PARTIAL**: Some discrepancies found
- **FAILED**: Significant integrity issues

## Integration

- **AIAD**: Full integration with `/evolve`, `/commit`, `/test`
- **Telemetry**: Events for monitoring and alerting
- **Workflows**: Post-evolution, pre-commit, release checks

---

```yaml
command-spec:
  name: check
  version: "1.0.0"
  category: quality-assurance
  agent: verification-integrity-commander
  aliases:
    - verify
    - validate
  parameters:
    - name: scope
      type: string
      default: session
      options: [session, commit, reports, claims, all]
    - name: verification-type
      type: string
      default: thorough
      options: [quick, thorough, forensic]
  outputs:
    - verification_report
    - confidence_scores
  integration:
    aiad: true
    telemetry: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
