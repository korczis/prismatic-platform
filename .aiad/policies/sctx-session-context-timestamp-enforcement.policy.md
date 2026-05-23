# SCTX: Session Context Timestamp Enforcement Doctrine

**Version**: 1.0.0  
**Adoption Date**: 2026-05-23  
**Status**: ACTIVE (Pre-commit hook enforcement + CI validation)  
**Scope**: All markdown files in `.claude/session-context/` directory  
**Enforcement Level**: PRE-COMMIT BLOCKING (hook) + CI advisory (validation report)

---

## 🎯 Policy Objective

Ensure **deterministic chronological ordering** of session-context artifacts by mandating ISO 8601 timestamps in filenames. This enables:

1. **Cognitive Continuity** — Operatives (human or AI) can instantly identify mission timeline
2. **Causal History** — Track decision evolution: "What happened on 2026-05-23?" → `ls 2026-05-23-*.md`
3. **Git Archaeology** — Correlate session dates with commit history (±1 day tolerance)
4. **Immutable Chronology** — Date embedded in filename survives renames, copies, archival
5. **Operational Trust** — Timestamp is not metadata (metadata can be forged); filename is authoritative

---

## 📋 Mandatory Specification

### Format (REQUIRED)

```
YYYY-MM-DD-{mission-slug}[-phase-indicator].md
```

### Components

| Component | Format | Rules | Example |
|-----------|--------|-------|---------|
| **Date** | `YYYY-MM-DD` | ISO 8601; UTC recommended; REQUIRED | `2026-05-23` |
| **Separator** | `-` | Single hyphen | `-` |
| **Mission Slug** | `kebab-case` | 2–8 words, alphanumeric+hyphens, lowercase preferred | `archer-supreme-seo-dominance` |
| **Phase (optional)** | `-phase-{N}` or `-{letter}` | Only if multi-phase mission; omit for single missions | `-phase-2` or `-final` |

### Valid Examples

```markdown
✅ 2026-05-23-session-context-timestamp-doctrine.md
✅ 2026-05-22-embodiment-phase2-iie-committed.md
✅ 2026-05-21-archer-supreme-seo-dominance-phase-4.md
✅ 2026-05-20-dashboard-phase1-drafted.md
✅ 2026-05-14-ma-dd-final-delivery.md
✅ 2026-05-09-ai-review-hook-push-to-new-ref.md
✅ 2026-05-08-contract-test-moduletags-option.md
```

### Invalid Examples (BLOCKED)

```markdown
❌ ARCHER-VALIDATION-INDEX.md                # Missing date
❌ gitlab-integration-mission-summary.md     # Missing date
❌ 2026-May-23-embodiment.md                # Wrong date format
❌ 05-23-2026-embodiment.md                 # Wrong date order
❌ 2026-05-23_embodiment.md                 # Wrong separator (_)
❌ 2026-05-23-EMBODIMENT-PHASE-2.md        # UPPERCASE slug
❌ 2026-05-23-a-b-c-d-e-f-g-h-i.md         # Slug too long (9 words)
```

---

## 🔧 Enforcement Mechanism

### Pre-Commit Hook

**Location**: `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh`

**Trigger**: Staged changes to files in `.claude/session-context/` directory

**Behavior**:
- Scans for new `.md` files in `.claude/session-context/`
- Validates format: **preferred** `YYYY-MM-DD-{slug}.md` OR **legacy** `{anything}.md`
- Accepts both UPPERCASE and lowercase in slugs (for backwards compat)
- **Blocks only non-`.md` files** (e.g., `.txt`, `.json`)
- Provides helpful error message with examples
- Does NOT rename files; error message guides user to rename before retry

**Exit Behavior**:
- ✅ Pass: All staged `.md` files conform OR are legacy
- ❌ Fail: Non-markdown files present; user must remove or rename

### CI Gate (Future Implementation)

**Location**: `mix check.doctrines` → `SCTX` pillar (planned)

**Validations**:
1. **Temporal Ordering**: Filename date ≈ git commit date (tolerance: ±1 day)
   - Catches commits misdated or created retroactively
   - Allows for timezone edge cases

2. **Duplicate Detection**: No two files with same `{mission-slug}` on same `YYYY-MM-DD`
   - Prevents accidental overwrites
   - Enforces uniqueness per day

3. **Audit Report**: Generates `docs/operations/session-context-audit-report.md`
   - Lists all session files with dates, slugs, git commits
   - Identifies temporal anomalies
   - Provides correction guidance

### Automatic Archival (Future Implementation)

**Location**: CI job + `scripts/session_context_archive.sh`

**Schedule**: Weekly (on Monday 00:00 UTC)

**Behavior**:
- Identifies files older than 90 days
- Moves to `.claude/archives/{YYYY}/session-context/`
- Preserves filename; no renaming
- Updates `.claude/session-context/README.md` to reflect archival
- Creates git commit: `docs(session-context): archive {YYYY}-{QX} batch`

---

## 📖 Rationale

### Why ISO 8601 Dating?

1. **Universality** — ISO 8601 is world standard; no locale ambiguity
2. **Sortability** — Lexicographic sort = chronological sort
3. **Git Compatibility** — Correlates naturally with commit timestamps
4. **Human Readability** — `YYYY-MM-DD` is unambiguous in most cultures

### Why Filename, Not Metadata?

- **Metadata is mutable**: File rename, copy, metadata stripping loses info
- **Filename is permanent**: Survives archival, git history, cross-repo merges
- **Operational clarity**: No need to `stat` or `git log` to know when something happened
- **Deterministic retrieval**: Shell glob `ls 2026-05-23-*.md` is faster than grep+parse

### Why Mission Slug?

- **Semantic clarity**: `archer-supreme-seo-dominance` is more meaningful than `ARCHER-123` or `session-45`
- **Human memory**: Slugs are easier to recall than sequential IDs
- **Grep-friendly**: `grep -l "archer-supreme" .claude/session-context/*.md` finds all related missions
- **Causal mapping**: Slug names cluster related sessions naturally

### Why Phase Indicator (Optional)?

- **Long-running missions**: May span multiple sessions over days/weeks
- **Semantic versioning**: `-phase-2` indicates progression, not just date ordering
- **Failure recovery**: If a phase fails, naming reflects retry (no ambiguity with original attempt)
- **Examples**: `2026-05-21-archer-phase-1`, `2026-05-22-archer-phase-2` clearly show sequence

---

## 🚀 Agent Integration Guidelines

### When Creating Session Context Files

1. **Plan filename BEFORE session starts**:
   ```bash
   MISSION="Implement feature XYZ"
   DATE=$(date +%Y-%m-%d)
   SLUG="feature-xyz-implementation"  # kebab-case
   
   → FILENAME="${DATE}-${SLUG}.md"
   ```

2. **Create file with mandatory header**:
   ```markdown
   # Feature XYZ Implementation
   
   **Mission**: Prove Pattern XYZ works in production  
   **Status**: IN PROGRESS  
   **Date**: YYYY-MM-DD  
   **Deliverables**: Component + hook + tests  
   
   ## Summary
   [Your summary here]
   ```

3. **Add to git immediately** (before editing):
   ```bash
   git add ".claude/session-context/${DATE}-${SLUG}.md"
   ```

4. **Update as session progresses**:
   - **Status**: `IN PROGRESS` → `COMPLETE` → `COMMITTED` or `DEFERRED`
   - **Deliverables**: Update as work progresses
   - **Blockers**: Document if session is stuck

5. **Final commit with reference**:
   ```bash
   git commit -m "docs(session-context): ${DATE}-${SLUG}
   
   Completed mission: Feature XYZ Implementation
   Deliverables: [list here]
   Status: COMMITTED to main
   
   Co-Authored-By: Claude <noreply@anthropic.com>"
   ```

### Linking from MEMORY.md

In parent `~/.claude/projects/*/memory/MEMORY.md`, add entry:

```markdown
- [Feature XYZ Implementation](.claude/session-context/2026-05-23-feature-xyz-implementation.md) — ✅ COMPLETE
```

---

## ⚠️ Exception Handling

### Legacy Files Without Dates

**Backwards compatibility policy**: Files named without `YYYY-MM-DD` prefix are **accepted** during transition period (2026-05-23 through 2026-12-31). After 2026-12-31, pre-commit hook will enforce strict date requirement.

**Migration path for legacy files**:
```bash
# Identify old file and its creation date
OLD_FILE="ARCHER-VALIDATION-INDEX.md"
DATE=$(git log --follow --format="%ai" -- "$OLD_FILE" | tail -1 | cut -d' ' -f1)

# Rename using git mv (preserves history)
git mv ".claude/session-context/${OLD_FILE}" \
       ".claude/session-context/${DATE}-archer-validation-index.md"

# Commit with migration note
git commit -m "docs(session-context): migrate ${OLD_FILE} to timestamp doctrine"
```

### Non-Markdown Files

Files with extensions other than `.md` (e.g., `.txt`, `.json`) are **blocked** at pre-commit. Rationale: Session context should be human-readable markdown for cognitive continuity.

**If you need structured data**: Create `.md` file with embedded YAML or JSON code block:
```markdown
# Session Metadata

\`\`\`json
{
  "date": "2026-05-23",
  "mission": "archer-supreme-validation",
  "status": "COMPLETE",
  "metrics": { ... }
}
\`\`\`
```

---

## 📊 Compliance Checklist

For each session-context file, verify:

- [ ] **Filename format**: `YYYY-MM-DD-{slug}.md` or legacy `{name}.md`
- [ ] **Slug format**: kebab-case, 2–8 words, alphanumeric+hyphens
- [ ] **Phase indicator**: `-phase-{N}` only if multi-phase; omit otherwise
- [ ] **File extension**: Always `.md`; no `.txt`, `.json`, etc.
- [ ] **Staged immediately**: Added to git before editing
- [ ] **Mandatory header**: Title, Mission, Status, Date, Deliverables
- [ ] **Updated regularly**: Status changes tracked during session
- [ ] **Linked from MEMORY.md**: Entry added to memory after session
- [ ] **Committed with reference**: Commit message references session file

---

## 🔍 Operational Queries

### Find Today's Sessions
```bash
ls .claude/session-context/$(date +%Y-%m-%d)-*.md
```

### Find Sessions from Specific Week
```bash
ls .claude/session-context/2026-05-{15..22}-*.md
```

### Find Sessions by Mission
```bash
grep -l "archer-supreme" .claude/session-context/*.md
```

### Show Session Timeline
```bash
ls -t .claude/session-context/2026*.md | head -20
```

### Find Latest Session
```bash
cat $(ls -t .claude/session-context/2026*.md | head -1)
```

---

## 🇨🇿 CZE Pillar Compliance

Session context files are **exempt from CZE language enforcement** (Level 3 STRICT). Rationale: Session context is often machine-generated technical documentation.

**However**, titles and key sections SHOULD be in Czech for team readability:

```markdown
# Archer Supreme SEO Dominance — Fase 4

(CZE: Optimální titulky v češtině; body může být anglicky)

Mission: Prove SEO dominance pattern for promo site
Status: IN PROGRESS
...
```

Use bypass `<!-- cze-skip -->` at top of file if entire file is technical English.

---

## 📞 Support & Issues

**Issue**: Pre-commit hook blocks my file
- **Solution**: Verify filename format matches `YYYY-MM-DD-{slug}.md`; use `git mv` to rename
- **Help**: See [.claude/session-context/README.md](.claude/session-context/README.md) troubleshooting section

**Issue**: Can't remember correct date format
- **Solution**: Use helper script: `scripts/session_context_new.sh "mission" --interactive`
- **Help**: Prints date to use and example filename

**Issue**: Old files don't have dates; should I rename them?
- **Solution**: Yes, but only if your session requires it. Use `git log` to find creation date, then `git mv` to rename.
- **Help**: See migration guide above

---

## 📚 Related Policies

- **TEAM** (No Bypass Doctrine) — Session context timestamps cannot be bypassed; integral to operational trust
- **GITL** (GitLab Traceability) — Session context files should reference related GitLab issues/MRs
- **DOCS** (Documentation Standard) — Session context is core operational documentation
- **CZE** (Czech-Language Excellence) — Titles should be readable for Czech-speaking team

---

## 🚀 Roadmap

| Date | Milestone | Status |
|------|-----------|--------|
| 2026-05-23 | Policy adoption + pre-commit hook v1.0 | ✅ ACTIVE |
| 2026-06-15 | CI gate implementation (SCTX pillar in `mix check.doctrines`) | 📋 PLANNED |
| 2026-07-01 | Automatic archival script (weekly to `.claude/archives/`) | 📋 PLANNED |
| 2026-12-31 | Strict enforcement (legacy files no longer accepted) | 📋 PLANNED |

---

**Version**: 1.0.0 | **Adoption**: 2026-05-23 | **Maintained by**: chronic-documentation-specialist | **Next Review**: 2026-08-23 (quarterly)

---

*This policy ensures that the Prismatic Platform's operational memory remains legible, chronologically sound, and operationally trustworthy.*
