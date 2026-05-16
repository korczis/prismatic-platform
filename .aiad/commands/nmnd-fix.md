# /nmnd-fix - NO MERCY, NO DOUBTS Auto-Fix Command

**Version**: 1.0.0
**Created**: 2026-03-02
**Authority**: SUPREME COMMAND
**Doctrine**: NO MERCY, NO DOUBTS

---

## Purpose

Automatically fixes NO MERCY, NO DOUBTS enforcement violations across the AIAD ecosystem. Adds missing enforcement blocks, updates doctrine versions, and ensures 100% compliance.

---

```command-spec yaml
command-spec:
  id: "nmnd-fix"
  name: "/nmnd-fix"
  version: "1.0.0"
  category: "enforcement"
  priority: "P0"

  description: |
    Auto-fixes NO MERCY, NO DOUBTS doctrine violations:
    - Adds missing enforcement blocks to AIAD components
    - Updates outdated doctrine versions to 2.0.0
    - Adds missing compliance: mandatory flags
    - Reports all changes made

  parameters:
    - name: "scope"
      type: "string"
      required: false
      default: "all"
      options: ["all", "agents", "commands", "workflows", "fragments", "policies"]
      description: "Component scope to fix"

    - name: "dry-run"
      type: "boolean"
      required: false
      default: false
      description: "Show what would be fixed without making changes"

    - name: "backup"
      type: "boolean"
      required: false
      default: true
      description: "Create backups before modifying files"

    - name: "verbose"
      type: "boolean"
      required: false
      default: false
      description: "Show detailed fix information"

  execution:
    steps:
      - "Scan all AIAD components for violations"
      - "Categorize violations by type"
      - "Create backups if enabled"
      - "Apply fixes to each component"
      - "Verify fixes were applied correctly"
      - "Report changes made"

  output:
    format: "markdown"
    sections:
      - "Fix Summary"
      - "Changes Made"
      - "Verification Results"
      - "Remaining Issues (if any)"

  quality_gates:
    - "All fixable violations addressed"
    - "Backups created for modified files"
    - "Post-fix verification passes"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage

```bash
# Auto-fix all violations
/nmnd-fix

# Dry run - show what would be fixed
/nmnd-fix --dry-run

# Fix only agents
/nmnd-fix --scope agents

# Fix with verbose output
/nmnd-fix --verbose

# Fix without creating backups (use with caution)
/nmnd-fix --backup=false
```

---

## Fix Types

### 1. Missing Enforcement Block

**Before**:
```yaml
# agent-spec or command-spec without enforcement
agent-spec:
  id: "example-agent"
  # ... other fields
```

**After**:
```yaml
agent-spec:
  id: "example-agent"
  # ... other fields

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### 2. Outdated Doctrine Version

**Before**:
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "1.0.0"
  compliance: mandatory
```

**After**:
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

### 3. Missing Compliance Flag

**Before**:
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
```

**After**:
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Expected Output

```markdown
# NO MERCY, NO DOUBTS - Fix Report

## Summary
- **Components Scanned**: 650+
- **Violations Found**: 3
- **Violations Fixed**: 3
- **Backups Created**: 3

## Changes Made

| File | Fix Type | Status |
|------|----------|--------|
| agents/old-agent.agent.md | Added enforcement block | FIXED |
| commands/legacy.cmd.md | Updated doctrine version | FIXED |
| workflows/test.wf.md | Added compliance flag | FIXED |

## Verification

/nmnd-status --scope all
Compliance Rate: 100%

## Backup Location

.aiad/backups/nmnd-fix-2026-03-02T12:00:00/
```

---

## Safety Measures

1. **Backup Creation**: All modified files backed up before changes
2. **Dry Run Mode**: Preview changes without applying
3. **Verification**: Post-fix compliance check automatically runs
4. **Rollback Support**: Backups enable easy rollback if needed

---

## Integration

### With CI/CD

```yaml
quality_check:
  - name: "NMND Auto-Fix"
    command: "/nmnd-fix --dry-run"
    on_violations: "fail"
```

### With Pre-Commit

```bash
# Add to .githooks/pre-commit
/nmnd-status
if [ $? -ne 0 ]; then
  echo "NMND violations detected. Run /nmnd-fix to resolve."
  exit 1
fi
```

---

## Related Documentation

- [/nmnd-status](./nmnd-status.cmd.md) - Check compliance status
- [/nmnd](./nmnd.cmd.md) - Quick status alias
- [Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)
- [Policy](.aiad/policies/no-mercy-no-doubts-enforcement.policy.md)

---

**NO MERCY. NO DOUBTS. NO EXCEPTIONS.**

*Fix without compromise. Enforce without hesitation.*

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
