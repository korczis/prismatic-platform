# Session Context Timestamp Enforcement Policy

**Policy ID**: SCTX  
**Version**: 1.0.0  
**Effective Date**: 2026-05-23  
**Last Updated**: 2026-05-23  
**Pillar**: HYGIENE (Repository Cleanliness)  
**Status**: ACTIVE (Pre-commit BLOCKING)

---

## Policy Statement

All files in `.claude/session-context/` directory with `.md` extension **MUST** follow strict timestamp-based naming conventions to ensure:

1. **Chronological ordering**: Filenames sort naturally by date
2. **Temporal clarity**: When decisions were made is immediately visible
3. **Automation compatibility**: Scripts can reliably parse and validate
4. **Zero ambiguity**: No duplicate slug names possible within same date

---

## Enforcement Mechanisms

### Pre-Commit Hook (BLOCKING)

**Hook**: `.githooks/pre-commit.d/75-session-context-timestamp-enforcement`  
**Trigger**: On every `git commit` that stages files in `.claude/session-context/`  
**Action**: Validates all staged `.md` files against naming format  
**Severity**: BLOCKING — commits rejected if violations found

**Validation Rules**:
1. Filename must end with `.md` extension
2. Must match one of two formats:
   - Primary: `YYYY-MM-DD-{slug}.md`
   - Secondary: `YYYY-MM-DD-HHMMSS-{slug}.md`
3. Date must be valid calendar date (ISO 8601)
4. Time (secondary) must be valid 24-hour UTC format
5. Slug must be kebab-case (lowercase, hyphens, alphanumeric)
6. No timestamp collisions (multiple files same timestamp)

**Error Output**:
```
❌ Session context naming violations detected

Invalid: .claude/session-context/bad-name.md
Suggested: .claude/session-context/2026-05-23-good-name.md

Required format: YYYY-MM-DD-{slug}.md
```

**Audit Logging**: All hook executions logged to `.trinity-hooks.log`

---

## Format Specifications

### Primary Format (RECOMMENDED)

```
YYYY-MM-DD-{slug}.md
```

**Example**: `2026-05-23-archer-supreme-validation.md`

**Components**:
- **YYYY-MM-DD**: ISO 8601 date (4-digit year, 2-digit month, 2-digit day)
- **slug**: Kebab-case identifier (2-8 words)
- **Extension**: `.md` (Markdown)

**Slug Rules**:
1. Lowercase alphanumeric characters only
2. Hyphens allowed between words
3. Must start and end with alphanumeric
4. Maximum 8 hyphen-separated segments
5. No underscores, spaces, or special characters

**Valid Examples**:
- `2026-05-23-session-context.md`
- `2026-05-22-archer-supreme-validation.md`
- `2026-05-22-ma-dd-final-delivery.md`

**Invalid Examples**:
- `2026-05-23-Session_Context.md` (uppercase + underscore)
- `2026-5-23-session-context.md` (single-digit month)
- `session-context-2026-05-23.md` (wrong order)

---

### Secondary Format (TIME-STAMPED)

```
YYYY-MM-DD-HHMMSS-{slug}.md
```

**Example**: `2026-05-23-140530-embodiment-phase2-iie.md` (14:05:30 UTC)

**Use Cases**:
- Multiple sessions on same calendar date
- Sub-daily precision needed
- Historical migration from embedded timestamps

**Time Component**:
- **HH**: Hours in 24-hour format (00-23)
- **MM**: Minutes (00-59)
- **SS**: Seconds (00-59)
- **Timezone**: Always UTC
- **Format**: No colons, compact 6-digit representation

**Valid Examples**:
- `2026-05-23-000000-midnight-session.md` (00:00:00 UTC)
- `2026-05-23-120000-noon-checkpoint.md` (12:00:00 UTC)
- `2026-05-23-235959-final-checkpoint.md` (23:59:59 UTC)

**Invalid Examples**:
- `2026-05-23-24-00-00-session.md` (hour out of range)
- `2026-05-23-125960-session.md` (invalid seconds)

---

## Tools & Automation

### Generators

| Tool | Purpose | Usage |
|------|---------|-------|
| `scripts/session_context_new.sh` | Create compliant files | `scripts/session_context_new.sh "mission desc"` |

**Features**:
- Automatic date detection (today UTC)
- Slug sanitization (auto-convert spaces, underscores, case)
- Multiple templates (full, minimal, quick)
- Auto-staging to git
- Dry-run preview mode

### Validators

| Tool | Purpose | Usage |
|------|---------|-------|
| `scripts/validate-session-context-names.sh` | Check compliance | `scripts/validate-session-context-names.sh` |

**Output**:
- Lists valid/invalid/exempt files
- Compliance percentage
- Actionable error messages
- Exit code 0 (pass) or 1 (fail)

### Fixers

| Tool | Purpose | Usage |
|------|---------|-------|
| `scripts/fix-session-context-names.sh` | Batch rename | `scripts/fix-session-context-names.sh` |

**Behavior**:
- Shows preview of all renames
- Interactive confirmation
- Uses `git mv` (preserves history)
- Detailed success/failure report

---

## Exemptions

The following files are **exempt** from timestamp requirements:

| File | Reason |
|------|--------|
| `README.md` | Directory index and discovery guide |
| `LATEST_SESSION.md` | Symlink to most recent session |
| `TIMESTAMP-RESOLUTION-INDEX.md` | Historic reference/migration log |
| `NAMING-DOCTRINE.md` | Policy documentation |

**Adding Exemptions**:
Requires explicit documentation and board review. New exemptions are **extremely rare** and must justify why they are not session context reports.

---

## Bypass Procedures

### Scenario 1: Filename Fix Required (RECOMMENDED)

**When**: Non-compliant file detected in pre-commit

**Procedure**:
```bash
# 1. Identify correct name
CORRECT_NAME=$(scripts/session_context_new.sh "mission" --dry-run)

# 2. Rename in git
git mv .claude/session-context/wrong.md .claude/session-context/$CORRECT_NAME

# 3. Recommit
git commit --amend --no-edit
```

**Audit Trail**: None (correct behavior)

---

### Scenario 2: Commit Message Bypass (EMERGENCY ONLY)

**When**: Unable to fix filename in current commit (very rare)

**Procedure**:
```bash
git commit -m "docs: session context

[HYGIENE:SESSION_CONTEXT]"
```

**Conditions**:
- Must include `[HYGIENE:SESSION_CONTEXT]` marker
- Logged in `.trinity-hooks.log`
- Tagged as "BYPASS-TAG" in audit log

**Policy**:
- Maximum 1 per engineer per month
- Requires follow-up fix commit
- Escalates to team lead if exceeded

---

### Scenario 3: Environment Variable Bypass (LAST RESORT)

**When**: Build system or automation cannot be modified

**Procedure**:
```bash
SESSION_CONTEXT_BYPASS=1 git commit -m "docs: session"
```

**Conditions**:
- Logged in `.trinity-hooks.log` as "BYPASS-ENV"
- Implies infrastructure problem
- Requires post-mortem and fix

**Policy**:
- Maximum 0 per month (implies broken process)
- Escalates to platform operations immediately

---

## Audit & Monitoring

### Log File

**Location**: `.trinity-hooks.log` (project root)

**Format**:
```
[TIMESTAMP] [LEVEL] [HOOK_NAME] MESSAGE
```

**Example Entries**:
```
[2026-05-23T14:05:30Z] INFO [session-context-timestamp-enforcement] Validation passed for 5 files
[2026-05-23T14:06:15Z] ERROR [session-context-timestamp-enforcement] Validation failed for files: bad-name.md
[2026-05-23T14:07:00Z] WARN [session-context-timestamp-enforcement] Enforcement bypassed via commit message tag
[2026-05-23T14:08:45Z] WARN [session-context-timestamp-enforcement] Enforcement bypassed via environment variable
```

### Monitoring Queries

**Find all bypasses**:
```bash
grep -E "BYPASS-(ENV|TAG)" .trinity-hooks.log | wc -l
```

**Find failures**:
```bash
grep "ERROR" .trinity-hooks.log | tail -10
```

**Compliance rate**:
```bash
scripts/validate-session-context-names.sh
```

---

## CI/CD Integration

### Pipeline Step

**Stage**: `validate` (early in pipeline)

**Command**:
```bash
scripts/validate-session-context-names.sh || {
    echo "Session context naming violations"
    exit 1
}
```

**Severity**: Non-blocking advisory (logs warnings, doesn't fail)

**Future**: May be upgraded to BLOCKING when all files are compliant

---

## Related Documentation

| Document | Purpose |
|----------|---------|
| [NAMING-DOCTRINE.md](./../claude/session-context/NAMING-DOCTRINE.md) | Complete naming guide |
| [README.md](./../claude/session-context/README.md) | Directory overview + tools |
| `.claude/session-context/TIMESTAMP-RESOLUTION-INDEX.md` | Migration history |
| `CLAUDE.md` Section 8 | Platform doctrine overview |

---

## FAQ

**Q: Can I use underscores in the slug?**  
A: No. Convert to hyphens: `archer_supreme` → `archer-supreme`

**Q: What if I have multiple sessions on the same date?**  
A: Use different slugs or add time component:
- `2026-05-23-session-1.md`
- `2026-05-23-140530-session.md`

**Q: How do I know which date to use?**  
A: Use the date when the session was logged/created (UTC). Use `date -u +"%Y-%m-%d"`.

**Q: Can exemptions be added?**  
A: Extremely rare. Requires explicit documentation and escalation.

**Q: What if the hook is broken?**  
A: Report to @korczis. Temporary bypass: `SESSION_CONTEXT_BYPASS=1 git commit`

---

## Compliance Targets

| Metric | Target | Current | Status |
|--------|--------|---------|--------|
| File Compliance | 100% | 89% (163/182) | ⚠️ In Progress |
| Hook Effectiveness | 100% blocking | Achieved | ✅ Pass |
| Tool Coverage | 3 tools | 4 tools | ✅ Exceed |
| Audit Logging | Complete | Complete | ✅ Pass |

---

## Revision History

| Version | Date | Change |
|---------|------|--------|
| 1.0.0 | 2026-05-23 | Initial policy: pre-commit BLOCKING enforcement, dual-format support, tools & automation |

---

**Policy Owner**: Platform HYGIENE Pillar  
**Next Review**: 2026-08-23 (quarterly)  
**Escalation**: korczis@gmail.com
