# Mandatory Regression Tests - Enforcement Policy

**Policy ID**: `regression-tests-mandatory-v1`
**Version**: 1.0.0
**Status**: MANDATORY
**Authority**: ABSOLUTE SUPREME
**Last Updated**: 2026-01-30
**Sig Nihl Classification**: L3 (Publicly Shareable)
**Bypass**: NONE - NO EXCEPTIONS

---

## Policy Statement

EVERY bug fix operation MUST include regression tests that prevent the bug from recurring.
This policy is:
- **NON-BYPASSABLE**: No mechanism exists to skip this requirement
- **ALWAYS ACTIVE**: Enforced on every session, every fix, every commit
- **ABSOLUTE**: No exceptions, no overrides, no "later"
- **MANDATORY REPORTING**: User must be informed of test creation

---

## Protocol Requirements

### Before Fixing

1. **Identify root cause** of the bug
2. **Document failure mode** (how the bug manifests)
3. **Plan regression test** that would have caught this bug

### During Fixing

1. **Create regression test(s)** first
2. **Verify test FAILS** with unfixed code (validates test correctness)
3. **Apply the fix** to the codebase
4. **Verify test PASSES** with fixed code (validates fix works)

### After Fixing

1. **Generate report** in mandatory format
2. **Inform user** of test creation
3. **Document** in commit message

---

## Mandatory Report Format

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description of the bug]
Root Cause: [what caused the bug]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

---

## Enforcement Levels

| Violation | Consequence | Recovery |
|-----------|-------------|----------|
| Bug fix without regression test | ❌ BLOCKED | Create test before proceeding |
| Test doesn't fail before fix | ❌ INVALID | Test must prove it catches the bug |
| Test doesn't pass after fix | ❌ INCOMPLETE | Fix is not complete |
| Missing report to user | ⚠️ WARNING | Generate and deliver report |
| Attempted bypass | ❌ REJECTED | Protocol is non-bypassable |

---

## Scope

### Affected Operations

| Operation | Enforcement |
|-----------|-------------|
| Bug fixes | MANDATORY |
| Hotfixes | MANDATORY |
| Error corrections | MANDATORY |
| Quality violations fixes | MANDATORY |
| Any code change fixing unexpected behavior | MANDATORY |

### Exclusions

| Operation | Status |
|-----------|--------|
| New features (no existing bug) | Not applicable |
| Refactoring (no behavior change) | Not applicable |
| Documentation-only changes | Not applicable |

---

## Integration Points

### AIAD Compliance Block

```yaml
enforcement:
  policy: "regression-tests-mandatory"
  version: "1.0.0"
  compliance: mandatory
  bypass: none
  report_required: true
```

### Pre-Commit Hook Integration

This policy integrates with:
- `.githooks/pre-commit-quality-protection`
- Quality Floor Guardian
- CI/CD pipeline quality gates

---

## Rationale

> *"A bug fixed without a regression test is a bug waiting to return."*

Regression tests:
1. **Prevent recurrence** of the same bug
2. **Document** the bug for future reference
3. **Validate** that the fix actually works
4. **Build confidence** in the codebase over time
5. **Create living documentation** of past issues

---

## Authority Chain

- **Created by**: ARCHER SUPREME / Platform Evolution
- **Enforced by**: All agents, Quality Floor Guardian, CI/CD
- **Overridden by**: NONE (no override mechanism exists)

---

**This policy is effective immediately and applies to all platform operations.**

*Last Updated: 2026-01-30*

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
