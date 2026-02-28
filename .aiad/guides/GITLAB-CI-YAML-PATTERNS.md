# GitLab CI YAML Patterns Guide

**Version**: 1.0.0
**Created**: 2026-01-21
**Status**: Production Ready
**Enforcement**: MANDATORY for all CI/CD configurations

---

## Overview

This guide documents mandatory patterns for GitLab CI YAML configurations to avoid the **10-level nesting limit** error and ensure CI/CD pipeline reliability.

---

## The Problem

GitLab CI has a strict 10-level nesting limit for script configurations. Exceeding this limit causes:

```
jobs:<job-name>:script config should be a string or a nested array of strings up to 10 levels deep
```

### Common Offenders

1. **YAML Literal Block Scalars** (`- |`)
2. **YAML Folded Scalars** (`- >-`)
3. **Shell Heredocs** (`<< EOF`)
4. **Multi-line command continuations**

---

## Mandatory Patterns

### Pattern 1: Single-Line Commands

**REQUIRED** for all simple commands:

```yaml
# CORRECT
script:
  - ./scripts/deploy.sh --env production --notify

# FORBIDDEN
script:
  - |
    ./scripts/deploy.sh \
      --env production \
      --notify
```

### Pattern 2: Inline Shell Conditionals

**REQUIRED** for conditional logic:

```yaml
# CORRECT
script:
  - 'if [ -z "$VAR" ]; then echo "Error"; exit 1; fi'

# FORBIDDEN
script:
  - |
    if [ -z "$VAR" ]; then
      echo "Error"
      exit 1
    fi
```

### Pattern 3: Single-Line JSON Generation

**REQUIRED** for JSON output:

```yaml
# CORRECT
script:
  - 'echo "{\"key\":\"value\",\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}" > output.json'

# FORBIDDEN
script:
  - |
    cat > output.json << EOF
    {
      "key": "value",
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
    EOF
```

### Pattern 4: External Scripts for Complex Logic

**REQUIRED** for any logic > 3 lines:

```yaml
# CORRECT
script:
  - python3 ./scripts/complex-task.py

# FORBIDDEN
script:
  - |
    python3 << 'EOF'
    import os
    import json
    # ... complex logic ...
    EOF
```

---

## Quick Reference Table

| Scenario | Pattern | Example |
|----------|---------|---------|
| Simple command | Direct | `- ./script.sh` |
| With arguments | Single line | `- ./script.sh --arg1 val1 --arg2 val2` |
| Conditional | Inline | `- 'if [ cond ]; then cmd; fi'` |
| Multiple cmds | Semicolon | `- 'cmd1; cmd2; cmd3'` |
| JSON output | Escaped | `- 'echo "{\"k\":\"v\"}" > f.json'` |
| Complex logic | External | `- python3 ./scripts/task.py` |
| Variable set | Direct | `- VAR=$(command)` |

---

## Forbidden Patterns

### NEVER Use in GitLab CI YAML:

1. **Literal Block Scalar**
```yaml
# FORBIDDEN
- |
  multiline
  content
```

2. **Folded Scalar**
```yaml
# FORBIDDEN
- >-
  folded
  content
```

3. **Shell Heredoc**
```yaml
# FORBIDDEN
- |
  cat << EOF
  content
  EOF
```

4. **Python/Ruby Heredoc**
```yaml
# FORBIDDEN
- |
  python3 << 'PYEOF'
  code
  PYEOF
```

---

## Migration Guide

### Step 1: Identify Literal Blocks

```bash
grep -rn "^\s*- |" .gitlab-ci/*.yml
```

### Step 2: Convert to Single-Line

For each match:
1. Remove the `|` or `>-`
2. Combine lines with `;` or `&&`
3. Wrap in single quotes if contains special characters

### Step 3: Extract Complex Logic

If command is > 80 characters or > 3 logical operations:
1. Create external script in `scripts/`
2. Reference script in CI: `- ./scripts/task.sh`

### Step 4: Validate

```bash
# Local validation
python3 -c "import yaml; yaml.safe_load(open('.gitlab-ci/file.yml'))"

# GitLab validation (requires glab CLI)
glab ci lint
```

---

## CI Validation Pre-Commit Hook

Add to `.githooks/pre-commit`:

```bash
# Check for YAML literal blocks in CI files
if grep -rn "^\s*- |" .gitlab-ci/*.yml 2>/dev/null; then
  echo "ERROR: YAML literal blocks found in CI files"
  echo "See: .aiad/guides/GITLAB-CI-YAML-PATTERNS.md"
  exit 1
fi
```

---

## Agent Integration

### ci-yaml-validator Agent

```yaml
agent-id: ci-yaml-validator
capabilities:
  - Detect YAML literal blocks in CI files
  - Suggest single-line conversions
  - Extract complex logic to scripts
  - Validate CI configuration

triggers:
  - File change in .gitlab-ci/
  - Pre-commit hook
  - /ci-lint command
```

---

## Enforcement

| Level | Scope | Action |
|-------|-------|--------|
| **E1** | Warning | Literal block in non-critical job |
| **E2** | Block | Literal block in critical job |
| **E3** | Reject | Pipeline validation failure |

---

## Related Documentation

- [GitLab CI/CD YAML Reference](https://docs.gitlab.com/ee/ci/yaml/)
- [Session Context](/.claude/session-context/2026-01-21-gitlab-ci-yaml-nesting-fix-session.md)
- [AIAD Standard](/.aiad/README.md)

---

*Part of AIAD - AI-Assisted Development Standard*
*Enforced by NO MERCY, NO DOUBTS doctrine*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
