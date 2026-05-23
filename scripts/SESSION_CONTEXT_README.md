# Session Context Timestamp Enforcement Tools

**Version**: 1.0.0  
**Created**: 2026-05-23  
**Purpose**: Collection of tools for session context file naming enforcement

---

## Quick Start

```bash
# 1. Create a new session context file
scripts/session_context_new.sh "your mission description"

# 2. Check compliance of all files
scripts/validate-session-context-names.sh

# 3. Batch fix non-compliant files
scripts/fix-session-context-names.sh

# 4. Run tests
scripts/test-session-context-enforcement.sh
```

---

## Tools Overview

### 1. `session_context_new.sh`

**Purpose**: Generate properly-named session context files  
**Version**: 2.0.0

**Usage**:
```bash
scripts/session_context_new.sh [OPTIONS] <mission-description>
```

**Options**:
- `--date YYYY-MM-DD` — Custom date (default: today)
- `--with-time` — Include HHMMSS timestamp
- `--template full|minimal|quick` — Template type (default: full)
- `--dry-run` — Preview without creating
- `--help` — Show help

**Examples**:
```bash
# Standard format (no time)
scripts/session_context_new.sh "archer supreme validation"
# Output: .claude/session-context/2026-05-23-archer-supreme-validation.md

# With time component
scripts/session_context_new.sh "dashboard phase 1" --with-time
# Output: .claude/session-context/2026-05-23-140530-dashboard-phase-1.md

# Custom date
scripts/session_context_new.sh "ma dd final" --date 2026-05-14

# Preview
scripts/session_context_new.sh "session" --dry-run
```

**Features**:
- ✅ Automatic slug generation (kebab-case)
- ✅ Date validation
- ✅ Multiple templates (full, minimal, quick)
- ✅ Auto-staging to git
- ✅ Interactive prompts

---

### 2. `validate-session-context-names.sh`

**Purpose**: Validate compliance of all session context files  
**Version**: 1.0.0

**Usage**:
```bash
scripts/validate-session-context-names.sh [OPTIONS]
```

**Options**:
- `--help` — Show help
- `--strict` — Fail on exemptions (recommended for CI)

**Output**:
```
✓ 2026-05-23-archer-supreme-validation.md
✓ 2026-05-23-dashboard-phase-1.md
✗ bad-name.md
⊘ README.md (exempt)

Total files:     182
Valid:           163
Invalid:         17
Exempt:          2
Compliance:      89%
```

**Exit Codes**:
- `0` — All files pass validation
- `1` — One or more violations found

**Use Cases**:
- Manual compliance check
- CI/CD pipeline validation
- Pre-deployment verification

---

### 3. `fix-session-context-names.sh`

**Purpose**: Batch rename non-compliant files  
**Version**: 1.0.0

**Usage**:
```bash
scripts/fix-session-context-names.sh
```

**Behavior**:
1. Shows preview of all renames
2. Asks for confirmation
3. Uses `git mv` (preserves history)
4. Reports results

**Example Output**:
```
Files to fix (8):

→ old-session-name.md
  2026-05-23-old-session-name.md

→ UPPERCASE-NAME.md
  2026-05-23-uppercase-name.md

Proceed with renaming? (yes/no)
yes

Renaming files...
✓ old-session-name.md → 2026-05-23-old-session-name.md
✓ UPPERCASE-NAME.md → 2026-05-23-uppercase-name.md

Fixed: 2
Skipped: 0

Next step: /commit
```

**Safety Features**:
- ✅ Interactive confirmation before making changes
- ✅ Prevents overwriting existing files
- ✅ Uses `git mv` for history preservation
- ✅ Detailed error reporting

---

### 4. `test-session-context-enforcement.sh`

**Purpose**: Test suite for validation rules  
**Version**: 1.0.0

**Usage**:
```bash
scripts/test-session-context-enforcement.sh
```

**Coverage**:
- Hook syntax validation (bash -n)
- Generator syntax validation
- Validator syntax validation
- Date format validation
- Slug format validation
- Primary format validation (YYYY-MM-DD-{slug})
- Secondary format validation (YYYY-MM-DD-HHMMSS-{slug})
- Invalid format rejection
- Time format validation
- Exemptions detection

**Expected Output**:
```
Total Tests:  15
Passed:       15
Failed:       0

✅ All tests passed!
```

---

## Formats Supported

### Primary Format (Recommended)

```
YYYY-MM-DD-{slug}.md
```

**Example**: `2026-05-23-archer-supreme-validation.md`

**Rules**:
- Date: ISO 8601 (YYYY-MM-DD)
- Slug: kebab-case (lowercase, max 8 words)
- Extension: `.md`

### Secondary Format (Time-Stamped)

```
YYYY-MM-DD-HHMMSS-{slug}.md
```

**Example**: `2026-05-23-140530-archer-supreme-validation.md`

**Rules**:
- Date: ISO 8601 (YYYY-MM-DD)
- Time: 24-hour UTC (HHMMSS)
- Slug: kebab-case
- Extension: `.md`

---

## Naming Rules

### Slug Rules

1. **Lowercase only**: `archer-supreme` not `ARCHER-SUPREME`
2. **Kebab-case**: `archer-supreme` not `archer_supreme`
3. **Alphanumeric + hyphens**: No special characters
4. **Start/end with alphanumeric**: No leading/trailing hyphens
5. **Max 8 segments**: `word1-word2-word3-...-word8`

### Valid Examples

```
✅ 2026-05-23-archer-supreme-validation.md
✅ 2026-05-23-dashboard-phase-1.md
✅ 2026-05-23-ma-dd-final-delivery.md
✅ 2026-05-23-140530-embodiment-phase2-iie.md
```

### Invalid Examples

```
❌ 2026-05-23-UPPERCASE.md (uppercase)
❌ 2026-05-23-under_score.md (underscore)
❌ bad-name.md (no date)
❌ archer-supreme-2026-05-23.md (wrong order)
```

---

## Pre-Commit Hook Integration

The hook `.githooks/pre-commit.d/75-session-context-timestamp-enforcement` runs automatically and:

- ✅ Validates all staged files
- ❌ Rejects non-compliant names
- 📝 Suggests corrections
- 🔍 Checks for collisions
- 📋 Logs all bypasses

**When you commit a bad file**:
```
❌ Session context naming violations detected

Invalid: .claude/session-context/bad-name.md
Suggested: .claude/session-context/2026-05-23-good-name.md

Quick fix:
  git mv .claude/session-context/bad-name.md \
         .claude/session-context/2026-05-23-good-name.md
```

---

## Troubleshooting

### "File already exists" Error

```bash
# When running: scripts/session_context_new.sh "desc"
# Error: File already exists: .claude/session-context/2026-05-23-desc.md

# Solution: Use different slug or add --with-time
scripts/session_context_new.sh "desc v2"
scripts/session_context_new.sh "desc" --with-time
```

### Hook Blocks Commit

```bash
# When committing: error: Session context naming violations detected

# Solution 1 (recommended): Fix the filename
git mv .claude/session-context/bad.md .claude/session-context/2026-05-23-good.md
git commit --amend --no-edit

# Solution 2: Use bypass (emergency only)
[HYGIENE:SESSION_CONTEXT] in commit message
SESSION_CONTEXT_BYPASS=1 git commit
```

### Files Not Showing in Validator

```bash
# When running: scripts/validate-session-context-names.sh

# Solution: Files must be in .claude/session-context/
# Check location:
ls -la .claude/session-context/*.md | head

# Add to session-context if in wrong location:
mv ./*.md .claude/session-context/
```

---

## CI/CD Integration

### Pipeline Configuration

```bash
# In CI/CD job:
scripts/validate-session-context-names.sh || {
    echo "Session context naming violations detected"
    exit 1
}
```

### Expected Behavior

- ✅ Pass: No violations found, exit code 0
- ❌ Fail: Violations found, exit code 1, detailed error messages

---

## Performance

| Operation | Time | Notes |
|-----------|------|-------|
| Create file | <1s | Includes git add |
| Validate 180 files | <500ms | Fast regex matching |
| Batch fix 10 files | <2s | Interactive confirmation |
| Run test suite | <1s | 15 tests, all pass |

---

## References

- **Complete Doctrine**: [.claude/session-context/NAMING-DOCTRINE.md](./../.claude/session-context/NAMING-DOCTRINE.md)
- **Policy**: [.aiad/policies/session-context-timestamp-enforcement.policy.md](./../.aiad/policies/session-context-timestamp-enforcement.policy.md)
- **Directory Guide**: [.claude/session-context/README.md](./../.claude/session-context/README.md)
- **Hook Source**: [.githooks/pre-commit.d/75-session-context-timestamp-enforcement](./../.githooks/pre-commit.d/75-session-context-timestamp-enforcement)

---

## Support

**Issues or questions?**

1. Check the FAQ in [NAMING-DOCTRINE.md](./../.claude/session-context/NAMING-DOCTRINE.md)
2. Review [README.md](./../.claude/session-context/README.md) for examples
3. Run `--help` on any tool for detailed usage
4. Check `.trinity-hooks.log` for hook audit trail

---

**Version**: 1.0.0  
**Last Updated**: 2026-05-23  
**Maintained by**: Platform HYGIENE Pillar  
**Status**: ✅ Production Ready
