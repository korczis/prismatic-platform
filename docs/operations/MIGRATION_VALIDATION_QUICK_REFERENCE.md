# Session Context Migration — Quick Reference Guide

**Date**: 2026-05-22  
**Version**: 1.0  
**For**: Rapid navigation of validation design

---

## Document Index

### 1. Executive Summary (Start Here)
**File**: `MIGRATION_VALIDATION_SUMMARY.md` (5 min read)

**Covers**:
- Overall validation strategy
- 5 critical risk areas + mitigations
- 3 decision gates (pre-migration, post-migration, merge)
- Timeline & resources
- Success metrics

**Read When**: You need 10,000-foot overview

---

### 2. Main Validation Framework
**File**: `SESSION_CONTEXT_MIGRATION_VALIDATION.md` (20 min read)

**Covers**:
- **Sections 1-3**: Pre-migration audit (file integrity, timestamps, links)
- **Sections 4-6**: Content quality & git history preservation
- **Sections 7-10**: Doctrine compliance & post-migration verification
- **Sections 11-15**: Validation framework, scripts, metrics

**Read When**: You need detailed validation methodology

---

### 3. Step-by-Step Procedures
**File**: `MIGRATION_VALIDATION_PROCEDURES.md` (15 min read)

**Covers**:
- **Procedures 1-5**: Pre-migration checks (with bash commands)
- **Procedures 6-11**: Post-migration verification
- **Procedures 12-14**: Doctrine compliance validation
- **Procedures 15-16**: Rollback procedures

**Read When**: You're executing validation (copy-paste bash commands)

---

### 4. Doctrine Integration Details
**File**: `MIGRATION_DOCTRINE_INTEGRATION.md` (15 min read)

**Covers**:
- **Part A**: 22-pillar doctrine compliance matrix
- **Part B**: 8 custom validation rules for critical pillars
- **Part C**: Pre-commit hook integration
- **Part D**: CI/mix check.doctrines integration
- **Part E-F**: Success criteria & escalation procedures

**Read When**: You need doctrine enforcement details

---

## Quick Command Reference

### Pre-Migration (Copy-Paste Commands)

```bash
# 1. File Integrity Scan
find .claude/session-context -type f ! -readable -ls
file .claude/session-context/*.md | grep -v "UTF-8\|ASCII"
find .claude/session-context -type f -size 0 -ls

# 2. Timestamp Extraction
ls -1 .claude/session-context/*.md | sed 's/.*\///;s/^\([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\).*/\1/' | sort -u | wc -l

# 3. Link Inventory
grep -roh "\[.*\](.*.md)" .claude/session-context/ | wc -l

# 4. Git Status
git status .claude/session-context/
git ls-files .claude/session-context/ | wc -l

# 5. MEMORY.md Links
grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | wc -l
```

---

### Post-Migration (Copy-Paste Commands)

```bash
# 1. File Presence
dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
find "$dest_dir" -type f | wc -l

# 2. MD5 Validation
for f in .claude/session-context/*.md; do
  filename=$(basename "$f")
  dest_file="$dest_dir/$filename"
  src_md5=$(md5sum "$f" | awk '{print $1}')
  dst_md5=$(md5sum "$dest_file" | awk '{print $1}')
  [[ "$src_md5" != "$dst_md5" ]] && echo "MISMATCH: $filename"
done

# 3. Link Revalidation
grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | while read link; do
  [[ ! -f "$dest_dir/$link" ]] && echo "BROKEN: $link"
done

# 4. Git Operations
git status memory/
git log memory/ --oneline | head -1
```

---

## Decision Tree

### Should I Start Migration?

```
┌─────────────────────────────────────────┐
│ Run Pre-Migration Validation            │
│ (MIGRATION_VALIDATION_PROCEDURES.md     │
│  Procedures 1-5)                        │
└─────────────────────────────────────────┘
                  │
        ┌─────────┴─────────┐
        │                   │
     ✅ PASS              ❌ FAIL
        │                   │
        ▼                   ▼
   🟢 GO                 Fix Issues
   (Proceed)            Re-run Validation
        │                   │
        │                   └──→ (back to start)
        │
   Perform Migration
        │
        ▼
┌─────────────────────────────────────────┐
│ Run Post-Migration Validation           │
│ (MIGRATION_VALIDATION_PROCEDURES.md     │
│  Procedures 6-11)                       │
└─────────────────────────────────────────┘
        │
    ┌───┴───────────┐
    │               │
 ✅ PASS          ❌ FAIL
    │               │
    ▼               ▼
 🟢 GO          Rollback
 (Merge)        (Procedure 16)
    │
    └──→ (Fix & Restart)
```

---

## Success Criteria Checklist

### Pre-Migration Gate ✅

- [ ] File Integrity: 0 errors
- [ ] Timestamps: 100% parseable
- [ ] Links: >95% valid
- [ ] Git History: Clean state
- [ ] MEMORY.md Links: >95% valid
- **Overall**: 🟢 **READY FOR MIGRATION**

### Post-Migration Gate ✅

- [ ] File Presence: 974/974
- [ ] Integrity: 0 corruption
- [ ] Link Revalidation: 0 broken
- [ ] MEMORY.md Load: Valid syntax
- [ ] Git Ops: All work
- [ ] Doctrine: 8/8 pillars pass
- **Overall**: 🟢 **SAFE TO COMMIT**

### Merge Gate ✅

- [ ] Pre-migration: ✅ PASS
- [ ] Post-migration: ✅ PASS
- [ ] Regression: ✅ PASS
- [ ] Doctrine: ✅ PASS
- **Overall**: 🟢 **READY FOR MERGE**

---

## Critical Risk Alerts

### 🚨 Risk 1: Broken Links (Highest)

**Watch For**: Any link validation failure

**Action**:
1. Identify broken links (validate-links.sh output)
2. Check if file was renamed during migration
3. Update MEMORY.md path if needed
4. Re-run validation
5. Cannot merge with broken links

---

### 🚨 Risk 2: Git History Loss

**Watch For**: Missing commits in post-migration git log

**Action**:
1. Check git log (git log memory/ --oneline)
2. Verify files moved via `git mv`, not copy
3. If lost, invoke rollback (Procedure 16)
4. Restart migration with proper git workflow

---

### 🚨 Risk 3: Data Corruption

**Watch For**: SHA256 mismatches in post-migration

**Action**:
1. Identify corrupted files (SHA256 mismatch)
2. Check for encoding/line ending issues
3. Restore from backup (tar xzf backup)
4. Restart migration with verified transfer method

---

### 🚨 Risk 4: MEMORY.md Breakage

**Watch For**: Markdown parsing errors or missing links

**Action**:
1. Parse MEMORY.md (python3 markdown parser)
2. Identify broken links
3. Update link paths (session-context/ → memory/)
4. Re-validate all links

---

### 🚨 Risk 5: Doctrine Violations

**Watch For**: Pre-commit or CI gate failures

**Action**:
1. Check hook output (SEAL, HYGIENE, NMND, NLLB)
2. Fix violations (remove secrets, temp files, broken links)
3. Re-run pre-commit validation
4. Cannot commit with doctrine violations

---

## Rollback Decision Matrix

| Scenario | Action | Time | Data Loss |
|----------|--------|------|-----------|
| Pre-migration validation fails | Fix & retry | 1 hour | None |
| Migration fails mid-transfer | Rollback (Proc 16) | 10 min | None |
| Post-migration validation fails | Rollback (Proc 16) | 10 min | None |
| Doctrine violations post-merge | Revert commit | 5 min | None |

**Always safe** — Backup exists, git history preserved

---

## Automation Scripts

### Available Scripts (After Implementation)

```bash
# Run entire validation suite (recommended)
./scripts/validate-migration/validate-complete.sh

# Run specific phases
./scripts/validate-migration/validate-pre-migration.sh
./scripts/validate-migration/validate-post-migration.sh

# Focus on critical validations
./scripts/validate-migration/validate-links.sh
./scripts/validate-migration/validate-doctrine-compliance.sh

# With options
./scripts/validate-migration/validate-complete.sh --verbose
./scripts/validate-migration/validate-complete.sh --fix-links
./scripts/validate-migration/validate-complete.sh --report=json
```

---

## Key Contacts & Escalation

| Role | Action | Contact |
|------|--------|---------|
| **Validation Design** | Questions about design | Claude Code |
| **Script Implementation** | Help implementing validation | Claude Code |
| **Doctrine Enforcement** | Bypass requests, exceptions | Tomáš Korcak (maintainer) |
| **Git Issues** | History loss, recovery | Git + TEAM doctrine |
| **Emergency Rollback** | Fast restore needed | Use Procedure 16 |

---

## Timeline Summary

| Phase | Duration | Gate |
|-------|----------|------|
| Implement scripts | 2-4 hours | — |
| Pre-migration validation | 15-30 min | 🟢 MUST PASS |
| Execute migration | 30-60 min | Tool-dependent |
| Post-migration validation | 15-30 min | 🟢 MUST PASS |
| Fix issues (if any) | 30-60 min | Conditional |
| Final tests | 15-30 min | 🟢 MUST PASS |
| Commit & push | 5-10 min | Pre-commit gates |
| **Total** | **3-5 hours** | **0 failures** |

---

## FAQ

### Q: What if pre-migration validation fails?
**A**: Fix the issues identified, re-run validation. Cannot proceed without passing.

### Q: What if post-migration has broken links?
**A**: Invoke rollback (Procedure 16), fix link issues, restart migration.

### Q: Can I bypass doctrine checks?
**A**: No for SEAL, NLLB, HYGIENE, NMND. Limited bypass with maintainer approval for CZE, GITL.

### Q: How long does validation take?
**A**: 2-4 hours total (including implementation). Automated once scripts exist.

### Q: What if the migration fails halfway?
**A**: Rollback is fast (10 min) with immutable backup. No data loss.

### Q: Can I migrate without validation?
**A**: No. Pre-commit hooks + CI gates enforce all validation. Cannot merge without passing.

---

## Document Legend

| Icon | Meaning |
|------|---------|
| ✅ | Must pass (blocking) |
| 🟢 | Go ahead (decision point) |
| ❌ | Stop (do not proceed) |
| 🚨 | Critical risk area |
| 📋 | Reference information |
| 🔧 | Tool/script needed |
| ⚠️ | Warning/caution |

---

**Version**: 1.0  
**Date**: 2026-05-22  
**Status**: Ready for Quick Reference

---

## Next Step

**Choose Your Path**:

1. **Quick Overview** → Read MIGRATION_VALIDATION_SUMMARY.md (5 min)
2. **Understand Framework** → Read SESSION_CONTEXT_MIGRATION_VALIDATION.md (20 min)
3. **Execute Validation** → Read MIGRATION_VALIDATION_PROCEDURES.md + copy-paste commands (15 min + execution)
4. **Understand Doctrine** → Read MIGRATION_DOCTRINE_INTEGRATION.md (15 min)

**Recommended**: Start with Summary, then Procedures when ready to execute.
