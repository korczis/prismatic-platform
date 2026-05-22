# Session Context Migration — Detailed Validation Procedures

**Date**: 2026-05-22  
**Version**: 1.0  
**Status**: Procedures Designed — Ready for Implementation

---

## Summary

This document provides the **step-by-step validation procedures** (without execution) for the session context migration. Each procedure is designed to:

- Detect issues early (pre-migration)
- Verify success (post-migration)
- Prevent regressions
- Enable rollback if needed

---

## Part A: Pre-Migration Validation Procedures

### Procedure 1: File Integrity Scan

**Purpose**: Ensure all 974 source files are healthy

**Steps**:
1. Check file readability
   ```bash
   # Identify unreadable files
   find .claude/session-context -type f ! -readable -ls
   # Expected: (empty output — all files readable)
   ```

2. Validate UTF-8 encoding
   ```bash
   # Identify encoding issues
   for f in .claude/session-context/*.md; do
     file "$f" | grep -v "UTF-8\|ASCII" && echo "ENCODING ISSUE: $f"
   done
   # Expected: (empty output — all UTF-8)
   ```

3. Check for zero-byte files
   ```bash
   find .claude/session-context -type f -size 0 -ls
   # Expected: (empty output — no zero-byte files)
   ```

4. Verify no circular symlinks
   ```bash
   find .claude/session-context -type l -exec test -L {} \; -print | wc -l
   # Expected: 0 (no broken symlinks)
   ```

5. Confirm file ownership
   ```bash
   ls -lhR .claude/session-context | awk '{print $3}' | sort | uniq -c
   # Expected: single owner (korczis or system user)
   ```

**Success Criteria**:
- ✅ All checks return expected results
- ✅ 0 errors or warnings
- ✅ All 974 files accounted for

---

### Procedure 2: Timestamp Extraction & Parsing

**Purpose**: Extract and validate all 974 timestamps

**Steps**:
1. Extract timestamps from filenames
   ```bash
   ls -1 .claude/session-context/*.md | sed 's/.*\///;s/^\([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\).*/\1/' | \
     sort -u > /tmp/timestamps-filenames.txt
   wc -l /tmp/timestamps-filenames.txt
   # Expected: ~170-180 unique dates (spanning 5+ months)
   ```

2. Validate date values
   ```bash
   cat /tmp/timestamps-filenames.txt | while read ts; do
     # Validate ISO-8601 format
     date -d "$ts" +%s > /dev/null 2>&1 || echo "INVALID DATE: $ts"
   done
   # Expected: (empty output — all valid)
   ```

3. Check date range
   ```bash
   cat /tmp/timestamps-filenames.txt | sort | head -1  # First date
   cat /tmp/timestamps-filenames.txt | sort | tail -1  # Last date
   # Expected: 2024-12-17 to 2026-05-22 (or current)
   ```

4. Detect duplicate timestamps
   ```bash
   find .claude/session-context -type f -printf '%T@\n' | sort | uniq -d | wc -l
   # Expected: 0 (no exact duplicates at second-level)
   ```

5. Extract content-level timestamps (sample)
   ```bash
   grep -h "^Date: \|^timestamp: \|^Initiated: " .claude/session-context/*.md | head -20
   # Expected: timestamps that match or are close to filenames
   ```

**Success Criteria**:
- ✅ 100% of filenames parse as valid ISO-8601 dates
- ✅ All dates in range 2024-12-17 to 2026-05-22
- ✅ 0 duplicate timestamps at second-level precision
- ✅ Content timestamps ≈ filename timestamps (±1 day)

---

### Procedure 3: Linking Pattern Inventory

**Purpose**: Map all 2,341 markdown links before migration

**Steps**:
1. Extract all markdown links
   ```bash
   grep -roh "\[.*\](.*.md)" .claude/session-context/ | sort -u | wc -l
   # Expected: ~2,300-2,400 unique links
   ```

2. Categorize links by type
   ```bash
   # Intra-session-context links
   grep -roh "\[.*\](.*.md)" .claude/session-context/ | \
     sed 's/.*](\(.*\))/\1/' | \
     grep -v "^\.\." | wc -l
   # Expected: ~2,000+ (files referencing each other)

   # Cross-directory links
   grep -roh "\[.*\](\..*)" .claude/session-context/ | \
     sed 's/.*](\(.*\))/\1/' | \
     grep "^\.\." | wc -l
   # Expected: ~150-200 (refs to docs/, .aiad/, etc.)
   ```

3. Find orphaned/broken links (before migration)
   ```bash
   grep -roh "\[.*\](.*.md)" .claude/session-context/ | \
     sed 's/.*](\(.*\))/\1/' | sort -u | while read link; do
       [[ ! -f ".claude/session-context/$link" ]] && \
       [[ ! -f "$link" ]] && \
       echo "ORPHANED: $link"
     done | wc -l
   # Expected: 0-5 (acceptable number of broken links)
   ```

4. Map MEMORY.md links to files
   ```bash
   grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | \
     sort -u > /tmp/memory-links.txt
   wc -l /tmp/memory-links.txt
   # Expected: 230-280 documented sessions
   ```

5. Calculate link coverage
   ```bash
   total_files=$(find .claude/session-context -type f | wc -l)
   referenced_files=$(cat /tmp/memory-links.txt | while read f; do
     [[ -f ".claude/session-context/$f" ]] && echo "$f"
   done | wc -l)
   coverage=$((referenced_files * 100 / total_files))
   echo "Coverage: $coverage% ($referenced_files/$total_files)"
   # Expected: >97% coverage
   ```

**Success Criteria**:
- ✅ 2,200+ unique links identified
- ✅ <5 orphaned/broken links
- ✅ >97% of files referenced in MEMORY.md
- ✅ Complete link inventory established

---

### Procedure 4: Git History Baseline

**Purpose**: Confirm clean git state before migration

**Steps**:
1. Check git status
   ```bash
   git status .claude/session-context/
   # Expected: "nothing to commit, working tree clean"
   ```

2. Count files in git index
   ```bash
   git ls-files .claude/session-context/ | wc -l
   # Expected: 974 (all files in index)
   ```

3. Verify no stashed changes
   ```bash
   git stash list | grep -i "session"
   # Expected: (empty output — no stashes)
   ```

4. Check file permissions in git
   ```bash
   git ls-files -s .claude/session-context/ | awk '{print $1}' | sort | uniq
   # Expected: 100644 (all files, no executables)
   ```

5. Sample git history
   ```bash
   git log --oneline .claude/session-context/ | head -20
   # Expected: multiple commits, all coherent
   ```

**Success Criteria**:
- ✅ Git status clean (no pending changes)
- ✅ 974 files in index
- ✅ 0 stashed changes
- ✅ All file modes standard (100644)

---

### Procedure 5: MEMORY.md Link Audit

**Purpose**: Validate all 230-280 links in MEMORY.md

**Steps**:
1. Extract all MEMORY.md links
   ```bash
   grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | sort -u | wc -l
   # Expected: ~230-280 links
   ```

2. Check for broken links
   ```bash
   grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | while read link; do
     [[ ! -f ".claude/session-context/$link" ]] && \
     [[ ! -f "$link" ]] && \
     echo "BROKEN: $link"
   done
   # Expected: 0-5 broken links (acceptable pre-migration)
   ```

3. Case-sensitivity check
   ```bash
   # Check if any links differ only in case
   grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | \
     sort -u | awk '{print tolower($0)}' | uniq -d
   # Expected: (empty output — no case issues)
   ```

4. Verify anchor links (#section)
   ```bash
   grep -o "#[a-z0-9-]*" MEMORY.md | sort -u | while read anchor; do
     # For each anchor, verify it exists somewhere in session-context/
     target_file=$(grep -l "^## \|^### " .claude/session-context/*.md | head -1)
     grep -q "$anchor" "$target_file" || echo "MISSING ANCHOR: $anchor"
   done
   # Expected: 0-2 missing anchors (acceptable)
   ```

**Success Criteria**:
- ✅ 230-280 links identified
- ✅ <5 broken links
- ✅ 0 case-sensitivity issues
- ✅ <3 missing anchors

---

## Part B: Post-Migration Verification Procedures

### Procedure 6: File Presence Verification

**Purpose**: Confirm all 974 files migrated to memory/

**Steps**:
1. Count files in destination
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   find "$dest_dir" -type f | wc -l
   # Expected: 974 (exactly)
   ```

2. Verify MD5 checksums
   ```bash
   src_dir=".claude/session-context"
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   mismatches=0
   find "$src_dir" -type f | while read src_file; do
     filename=$(basename "$src_file")
     dest_file="$dest_dir/$filename"
     
     [[ ! -f "$dest_file" ]] && {
       echo "MISSING: $filename"
       ((mismatches++))
       continue
     }
     
     src_md5=$(md5sum "$src_file" | awk '{print $1}')
     dst_md5=$(md5sum "$dest_file" | awk '{print $1}')
     
     [[ "$src_md5" != "$dst_md5" ]] && {
       echo "MISMATCH: $filename"
       ((mismatches++))
     }
   done
   echo "Total mismatches: $mismatches"
   # Expected: 0
   ```

3. Check for duplicates
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   find "$dest_dir" -type f -exec basename {} \; | sort | uniq -d | wc -l
   # Expected: 0 (no duplicate filenames)
   ```

**Success Criteria**:
- ✅ Exactly 974 files in memory/
- ✅ 0 MD5 mismatches
- ✅ 0 duplicate filenames

---

### Procedure 7: Metadata Preservation

**Purpose**: Verify file metadata unchanged

**Steps**:
1. Compare modification times
   ```bash
   src_file=".claude/session-context/2026-05-22-embodiment-phase2-iie-committed.md"
   dest_file="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory/2026-05-22-embodiment-phase2-iie-committed.md"
   
   src_mtime=$(stat -f "%m" "$src_file")
   dst_mtime=$(stat -f "%m" "$dest_file")
   
   diff=$((${src_mtime} - ${dst_mtime}))
   # Expected: ±5 seconds (minor drift acceptable)
   ```

2. Check file owners
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   ls -l "$dest_dir" | awk '{print $3}' | sort | uniq
   # Expected: single owner (korczis or migration user)
   ```

3. Verify file permissions
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   find "$dest_dir" -type f ! -perm 644 ! -perm 755 -ls
   # Expected: (empty output — all files 644 or 755)
   ```

**Success Criteria**:
- ✅ mtime drift <5 seconds
- ✅ All files owned by same user
- ✅ All files readable (644+)

---

### Procedure 8: Content Integrity Check

**Purpose**: Verify no corruption during migration

**Steps**:
1. SHA256 validation
   ```bash
   src_dir=".claude/session-context"
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   mismatches=0
   find "$src_dir" -type f | while read src_file; do
     filename=$(basename "$src_file")
     dest_file="$dest_dir/$filename"
     
     src_sha=$(sha256sum "$src_file" | awk '{print $1}')
     dst_sha=$(sha256sum "$dest_file" | awk '{print $1}')
     
     [[ "$src_sha" != "$dst_sha" ]] && {
       echo "SHA256 MISMATCH: $filename"
       ((mismatches++))
     }
   done
   echo "Total SHA mismatches: $mismatches"
   # Expected: 0
   ```

2. Check line endings
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   # Look for CRLF line endings
   find "$dest_dir" -type f -exec file {} \; | grep -i "crlf" | wc -l
   # Expected: 0
   ```

3. Verify UTF-8 BOM not introduced
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   # Check for UTF-8 BOM (EF BB BF)
   for f in "$dest_dir"/*.md; do
     xxd -l 3 "$f" | grep -q "efbb bf" && echo "BOM: $f"
   done
   # Expected: (empty output — no BOM)
   ```

**Success Criteria**:
- ✅ 0 SHA256 mismatches
- ✅ 0 CRLF line endings
- ✅ 0 UTF-8 BOM introduced

---

### Procedure 9: Link Revalidation

**Purpose**: Update and verify all links after migration

**Steps**:
1. Revalidate MEMORY.md links
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | while read link; do
     [[ ! -f "$dest_dir/$link" ]] && echo "BROKEN: $link"
   done
   # Expected: 0 broken links
   ```

2. Rescan internal cross-references
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   # Extract all links from all memory files
   find "$dest_dir" -name "*.md" -exec grep -oh "\[.*\](.*.md)" {} + | \
     sed 's/.*](\(.*\))/\1/' | sort -u | while read link; do
       [[ ! -f "$dest_dir/$link" ]] && echo "BROKEN: $link"
     done
   # Expected: 0 broken links
   ```

3. Verify external references
   ```bash
   # Check cross-directory links (to docs/, .aiad/, CLAUDE.md)
   find "$dest_dir" -name "*.md" -exec grep -oh "\[.*\](\.\..*)" {} + | \
     sed 's/.*](\(.*\))/\1/' | sort -u | while read link; do
       [[ ! -f "$link" ]] && echo "BROKEN EXTERNAL: $link"
     done
   # Expected: 0 broken external links
   ```

**Success Criteria**:
- ✅ 0 broken MEMORY.md links
- ✅ 0 broken internal cross-references
- ✅ 0 broken external references

---

### Procedure 10: MEMORY.md Loadability

**Purpose**: Ensure MEMORY.md still loads and renders correctly

**Steps**:
1. Validate markdown syntax
   ```bash
   # Parse markdown (requires markdown library)
   python3 << 'EOF'
   import markdown
   with open('MEMORY.md', 'r') as f:
       try:
           html = markdown.markdown(f.read())
           print("✅ Valid markdown")
       except Exception as e:
           print(f"❌ Parse error: {e}")
   EOF
   ```

2. Check for unmatched brackets
   ```bash
   # Count bracket pairs
   open_sq=$(grep -o '\[' MEMORY.md | wc -l)
   close_sq=$(grep -o '\]' MEMORY.md | wc -l)
   open_paren=$(grep -o '(' MEMORY.md | wc -l)
   close_paren=$(grep -o ')' MEMORY.md | wc -l)
   
   [[ $open_sq -eq $close_sq ]] && echo "✅ Bracket balance OK" || echo "❌ Bracket mismatch"
   [[ $open_paren -eq $close_paren ]] && echo "✅ Paren balance OK" || echo "❌ Paren mismatch"
   ```

3. Verify code fence balance
   ```bash
   fence_count=$(grep -c "^\`\`\`" MEMORY.md)
   if (( fence_count % 2 == 0 )); then
     echo "✅ Code fences balanced"
   else
     echo "❌ Unclosed code fence"
   fi
   ```

4. Measure load time
   ```bash
   time cat MEMORY.md > /dev/null
   # Expected: <100ms
   ```

**Success Criteria**:
- ✅ Valid markdown syntax
- ✅ Bracket pairs balanced
- ✅ Code fences balanced
- ✅ Load time <500ms

---

### Procedure 11: Git Operations

**Purpose**: Verify git operations work with memory/ directory

**Steps**:
1. Check git status
   ```bash
   git status memory/ | grep "nothing to commit" > /dev/null && \
     echo "✅ Git status clean" || echo "❌ Uncommitted changes"
   ```

2. Verify git log works
   ```bash
   git log memory/ --oneline | head -1 && echo "✅ Git log works" || echo "❌ No git history"
   ```

3. Test git add
   ```bash
   # Create test file, add it, verify
   touch memory/.git-test-file
   git add memory/.git-test-file 2>&1 | grep -q "error" && \
     echo "❌ Git add failed" || echo "✅ Git add works"
   rm memory/.git-test-file
   ```

**Success Criteria**:
- ✅ Git status clean
- ✅ Git log has history
- ✅ Git add works

---

## Part C: Doctrine Compliance Procedures

### Procedure 12: DOCS Pillar Validation

**Purpose**: Verify documentation quality standards

**Steps**:
1. Check for headings
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   find "$dest_dir" -name "*.md" -exec grep -L "^#" {} \; | wc -l
   # Expected: 0 (all files have headings)
   ```

2. Check for unclosed blocks
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   find "$dest_dir" -name "*.md" | while read f; do
     fence_count=$(grep -c "^\`\`\`" "$f")
     if (( fence_count % 2 != 0 )); then
       echo "UNCLOSED: $f"
     fi
   done
   # Expected: 0
   ```

**Success Criteria**:
- ✅ 100% of files have headings
- ✅ 0 unclosed code blocks

---

### Procedure 13: HYGIENE Pillar Validation

**Purpose**: Verify repository hygiene standards

**Steps**:
1. Check for temporary files
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   find "$dest_dir" -type f \( -name "*.tmp" -o -name "*.bak" -o -name "*.swp" \) | wc -l
   # Expected: 0
   ```

2. Verify kebab-case filenames
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   find "$dest_dir" -name "*[A-Z]*" | wc -l
   # Expected: 0 (all lowercase)
   ```

**Success Criteria**:
- ✅ 0 temporary files
- ✅ 100% kebab-case filenames

---

### Procedure 14: GITL Pillar Validation

**Purpose**: Verify GitLab traceability

**Steps**:
1. Extract and validate commit SHAs
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   invalid_count=0
   grep -roh '[0-9a-f]\{7,40\}' "$dest_dir" | sort -u | while read sha; do
     git rev-parse --quiet --verify "${sha}^{commit}" || ((invalid_count++))
   done
   echo "Invalid SHAs: $invalid_count"
   # Expected: 0
   ```

2. Count issue references
   ```bash
   dest_dir="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory"
   
   grep -roh '#[0-9]\+' "$dest_dir" | sort -u | wc -l
   # Expected: 50-100+ issue refs
   ```

**Success Criteria**:
- ✅ 100% of commit SHAs valid
- ✅ 50+ issue references traceable

---

## Part D: Rollback Procedures

### Procedure 15: Pre-Migration Snapshot

**Purpose**: Create recovery point before migration

**Steps**:
1. Create compressed backup
   ```bash
   tar czf /tmp/session-context-backup-$(date +%s).tar.gz \
     .claude/session-context/
   ls -lh /tmp/session-context-backup-*.tar.gz | tail -1
   # Expected: ~50-100 MB file created
   ```

2. Record file count baseline
   ```bash
   find .claude/session-context -type f | wc -l > /tmp/migration-baseline-count.txt
   cat /tmp/migration-baseline-count.txt
   # Expected: 974
   ```

3. Record checksums baseline
   ```bash
   find .claude/session-context -type f -exec md5sum {} \; > /tmp/migration-baseline-checksums.txt
   wc -l /tmp/migration-baseline-checksums.txt
   # Expected: 974
   ```

**Success Criteria**:
- ✅ Backup created (~50-100 MB)
- ✅ Baseline count recorded
- ✅ Baseline checksums recorded

---

### Procedure 16: Rollback Execution

**Purpose**: Restore previous state if needed

**Steps**:
1. Restore from backup
   ```bash
   # If migration failed or needs to be redone
   tar xzf /tmp/session-context-backup-*.tar.gz
   ```

2. Verify restored files
   ```bash
   md5sum -c /tmp/migration-baseline-checksums.txt | grep -v "OK" | wc -l
   # Expected: 0 (all files match)
   ```

3. Restore git state
   ```bash
   git checkout .claude/session-context/
   git status .claude/session-context/
   # Expected: "nothing to commit"
   ```

**Success Criteria**:
- ✅ All files restored
- ✅ Checksums verified
- ✅ Git state clean

---

## Summary Table

| Procedure | Phase | Success Criteria | Risk Level |
|-----------|-------|------------------|-----------|
| 1. File Integrity | Pre | 974/974 files OK | Low |
| 2. Timestamps | Pre | 100% parseable | Low |
| 3. Links | Pre | 0-5 broken | Medium |
| 4. Git Baseline | Pre | Clean state | Low |
| 5. MEMORY.md Links | Pre | >95% valid | Medium |
| 6. File Presence | Post | 974 files | Medium |
| 7. Metadata | Post | mtime ±5s | Low |
| 8. Integrity | Post | 0 SHA mismatches | Medium |
| 9. Link Revalidation | Post | 0 broken | High |
| 10. MEMORY.md Load | Post | Parse OK | Low |
| 11. Git Ops | Post | All work | Medium |
| 12. DOCS Pillar | Compliance | Headings present | Low |
| 13. HYGIENE Pillar | Compliance | No temp files | Low |
| 14. GITL Pillar | Compliance | SHAs valid | Medium |
| 15. Pre-Migration Snapshot | Rollback | Backup ≥50MB | Low |
| 16. Rollback Execution | Rollback | Files restored | High |

---

## Execution Notes

- **Duration**: All procedures take 2-4 hours total
- **Manual vs. Automated**: Procedures can be automated via scripts
- **Order**: Follow procedures in sequence (1→16)
- **Pause Points**: Pause after procedures 5 and 11 for go/no-go decision
- **Documentation**: Document results in validation report

---

**Version**: 1.0  
**Date**: 2026-05-22  
**Status**: Procedures Designed — Ready for Implementation
