# AI Review System - Quick Start Guide

**Version**: 1.0.0
**Status**: Production Ready ✅
**Architecture**: Local Loop with Codex Integration

## 🚀 Quick Start

### 1. Basic Usage

```bash
# Review latest commit
just ai-review

# Review with override capability
just ai-review-override

# Test system (dry run)
just ai-review-test

# Show last review results
just ai-review-show
```

### 2. Failure Handling — read first

A failing AI review **blocks the commit**. The commit object is not created.
There is **no env-var bypass**. The legacy variables `SKIP_AI_REVIEW`,
`AI_REVIEW_BYPASS`, and `EMERGENCY_PUSH` are **deprecated** (contract §5.4) —
they are ignored, logged to `.aiad/audit/deprecated_bypass.jsonl`, and have no
effect on the gate.

Resolution: read the report at `.aiad/reports/commit-gate/latest.md`, fix the
flagged violations, then commit again.

### 3. Override Mechanism (rare, audited)

Overrides exist for documented emergencies only. The override is rejected
unless **all** of the following hold (contract §5):

1. Env var `AIAD_ALLOW_COMMIT_OVERRIDE=1` is set.
2. The commit message contains four trailers:
   - `AIAD-Override: <ticket-or-incident-id>`
   - `AIAD-Override-Reason: <≥ 12-char human reason>`
   - `AIAD-Override-Approver: <name and email>`
   - `AIAD-Override-Scope: <comma-separated gate ids>`
3. The current branch is not `main`, `master`, `release/*`, `prod/*`, nor any
   branch listed in `.aiad/policies/protected-branches.txt`.
4. The scope does not include any of: `seal`, `secrets`, `nmnd`, `tach`,
   `team`, `zero`, `perf`.

Accepted overrides are appended to `.aiad/audit/overrides.jsonl`.

## 📋 Review Results

### PASS ✅
```
✅ REVIEW PASSED
Summary: No critical issues found
Decision: ✅ Merge allowed
```

### WARNING ⚠️
```
⚠️ REVIEW WARNING
Summary: Minor maintainability concerns
P2 findings: 2
Decision: ✅ Merge allowed (with warnings)
```

### FAIL ❌
```
❌ REVIEW FAILED
Summary: Critical security issue found
P0/P1 blockers: 1
Decision: ❌ Merge blocked
```

## 🛠️ Management Commands

```bash
# System validation
just ai-review-validate

# Usage statistics
just ai-review-stats

# Export findings
just ai-review-export csv findings.csv
just ai-review-export markdown report.md
```

## 🔧 Configuration

### Environment Variables

```bash
# API Configuration
export ANTHROPIC_API_KEY="***REMOVED***"

# Review Control
export DEBUG="1"                    # Debug logging
export AIAD_GATE_AI_TIMEOUT="90"    # Per-gate timeout (seconds; default 90)
export AIAD_GATE_DOCTRINE_TIMEOUT="180"  # Doctrine layer timeout
```

**Deprecated** (contract §5.4, ignored by hooks, logged on use):

```bash
SKIP_AI_REVIEW=1     # Deprecated — no effect
AI_REVIEW_BYPASS=1   # Deprecated — no effect
EMERGENCY_PUSH=1     # Deprecated — no effect
```

### Git Integration

The system integrates with git hooks via the canonical gate runner
`scripts/hooks/aiad-commit-gate.sh`:

- **pre-commit**: PRIMARY enforcement (`.githooks/pre-commit.d/03-ai-review-gate`).
  Runs the canonical gate. Blocks the commit on FAIL/ERROR/MISSING/TIMEOUT.
- **post-commit**: Sentinel only (`.githooks/post-commit-ai-review`).
  Detects commits created without a passing-gate marker and records an
  enforcement breach to `.aiad/audit/enforcement-breach.jsonl`.
- **pre-push**: Defence in depth (`.githooks/pre-push-aiad-gate-marker` +
  `.githooks/pre-push-ai-review`). Refuses to push commits that lack an
  `AIAD-Gate:` trailer or a corresponding entry in the audit ledger.

## 🚨 Blocker Taxonomy

| Severity | Type | Action | Examples |
|----------|------|--------|----------|
| **P0** | Correctness/Security | **HARD BLOCK** | Logic errors, SQL injection, auth bypass |
| **P1** | Regression/Tests | **HARD BLOCK** | Breaking changes, missing tests |
| **P2** | Maintainability | **WARNING ONLY** | Complex code, missing docs |

## 💡 Best Practices

### ✅ Do's
- Run `just ai-review-test` before important commits
- Address P0/P1 issues immediately
- Use override mechanism sparingly with clear justification
- Review P2 findings for code quality improvements

### ❌ Don'ts
- Don't abuse emergency bypass
- Don't ignore security findings
- Don't override without justification
- Don't disable AI review in production

## 🔍 Troubleshooting

### Common Issues

#### "Claude CLI call failed"
```bash
# Check API configuration
echo $ANTHROPIC_API_KEY
just ai-review-validate

# Use mock mode for testing
just ai-review-mock
```

#### "Review failed to complete"
```bash
# Enable debug mode
export DEBUG=1
just ai-review-test

# Check logs
tail -f .cache/ai_review/review.log
```

#### "Unknown argument: HEAD"
```bash
# Use commit hash instead
git log --oneline -5
just ai-review abc1234
```

### Support Commands

```bash
# Full system test
scripts/tests/test_ai_review_system.sh

# Component validation
just ai-review-validate

# Debug information
just ai-review-stats
```

## 📊 Export & Reporting

### CSV Export
```bash
just ai-review-export csv findings.csv
# Output: Severity,Category,File,Line,Message,Suggestion
```

### Markdown Report
```bash
just ai-review-export markdown report.md
# Output: Structured markdown report
```

### JSON Data
```bash
just ai-review-show
# Shows formatted JSON with color coding
```

## 🔐 Security Features

- ✅ API key protection (no logging)
- ✅ Time-limited overrides (5 minutes)
- ✅ Audit trail for all overrides
- ✅ Single-use override consumption
- ✅ Local processing only

## 📈 Performance

- **Review Time**: 10-60 seconds (depending on diff size)
- **Local Processing**: < 1 second
- **Parser Output**: < 0.5 seconds
- **Git Hook Overhead**: < 2 seconds

## 🧪 Testing

Run comprehensive test suite:
```bash
# Full test suite
scripts/tests/test_ai_review_system.sh

# Specific test category
scripts/tests/test_ai_review_system.sh --test json_parser

# List available tests
scripts/tests/test_ai_review_system.sh --list
```

## 📚 Architecture

For detailed architecture documentation, see:
- [Local Loop Architecture](LOCAL_LOOP_ARCHITECTURE.md)
- [Component Documentation](../../scripts/ai_review.sh) (inline comments)
- [Test Suite](../../scripts/tests/test_ai_review_system.sh)

## 🎯 Success Metrics

**95% Test Suite Pass Rate** ✅
**Zero False Positives in P0/P1** ✅
**Sub-60s Review Time** ✅
**Production Integration** ✅

---

**Built for**: Prismatic Platform
**Maintained by**: Tomáš Korcak (korczis)
**License**: GHL