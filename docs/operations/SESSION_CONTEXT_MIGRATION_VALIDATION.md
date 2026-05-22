# Session Context Migration — Comprehensive Quality Validation Design

**Document Version**: 1.0  
**Date**: 2026-05-22  
**Status**: DESIGN COMPLETE — Ready for implementation and execution  
**Scope**: Migration of 974 session context files from `.claude/session-context/` to `~/.claude/projects/...-prismatic-platform/memory/` with validation and linking from MEMORY.md

---

## Overview

This document designs a comprehensive validation framework for the session context migration. The framework ensures:

1. **Zero Broken Links** — All references to migrated files remain valid
2. **Git History Preservation** — Complete commit history maintained
3. **Chronological Integrity** — All timestamps valid, no gaps or duplicates
4. **Platform Doctrine Compliance** — All 22 pillars validated
5. **Content Quality** — All files pass markdown syntax, metadata, and integrity checks
6. **Zero-Defect Migration** — Automated validation with rollback capability

---

## 1. Pre-Migration Validation Checklist

### 1.1 Source State Audit

#### 1.1.1 File Integrity Scan

**Objective**: Ensure all 974 source files are healthy before migration

| Check | Command | Success Criteria | Notes |
|-------|---------|------------------|-------|
| **Readable Files** | `find .claude/session-context -type f ! -readable \| wc -l` | 0 unreadable files | Permission issues |
| **Valid UTF-8** | `file .claude/session-context/* \| grep -i "charset=iso\|invalid"` | 0 encoding issues | mojibake detection |
| **Non-Empty Files** | `find .claude/session-context -type f -size 0 \| wc -l` | 0 zero-byte files | Corrupted files |
| **No Symlink Loops** | `find .claude/session-context -type l -exec test -L {} \; \| wc -l` | No circular links | Link integrity |
| **File Metadata** | `ls -l .claude/session-context \| awk '{print $3}' \| sort \| uniq` | All owned by korczis | Ownership check |

**Acceptance Criteria**:
- ✅ 974/974 files readable
- ✅ 0 encoding errors
- ✅ 0 empty files
- ✅ 0 circular symlinks
- ✅ All files owned by korczis or readable

#### 1.1.2 Timestamp Extraction & Validation

**Objective**: Verify all timestamps are valid and unique

| Check | Pattern | Validation | Success Rate |
|-------|---------|-----------|---|
| **Filename Timestamps** | `YYYY-MM-DD-*` or `YYYYMMDD*` | ISO-8601 parseable | 100% |
| **Content Timestamps** | `"Date:"`, `"timestamp:"`, `"initiated:"` | Consistent with filename | 95%+ |
| **Date Range** | 2024-12-17 to 2026-05-22 | No future dates | 100% |
| **Uniqueness** | No second-level duplicates | Max 2-3 per minute | <0.1% duplication |

**Timestamp Validation Queries**:
```bash
# Extract filename timestamp
basename "2026-05-22-embodiment-phase2-iie-committed.md" | cut -d- -f1-3

# Validate date range
grep -h "Date:\|timestamp:\|initiated:" .claude/session-context/*.md | \
  sed 's/.*Date: *//;s/.*timestamp: *//' | sort -u

# Detect duplicates at second-level
find .claude/session-context -type f -printf '%T@ %p\n' | sort | \
  awk '{print int($1), $2}' | uniq -d | wc -l
```

**Acceptance Criteria**:
- ✅ 100% of files have parseable dates
- ✅ 0 future-dated files
- ✅ <5 files with content-vs-filename timestamp discrepancy
- ✅ 0 duplicate timestamps (second-level precision)

#### 1.1.3 Linking Pattern Inventory

**Objective**: Map all internal and external links before migration

**Link Categories**:

1. **Intra-Session-Context** (session-context → session-context)
   - Example: `[Archive](archive_march_early_2026.md)`
   - Frequency target: ~2-5 per file (internal references)

2. **MEMORY.md References** (MEMORY.md → session-context)
   - Example: `[2026-05-22 entry](2026-05-22-embodiment-phase2-iie-committed.md)`
   - Count target: ~230-280 documented sessions

3. **Cross-Directory** (session-context → docs/, .aiad/, CLAUDE.md)
   - Example: `[Core Platform](.claude/modules/core/core-platform.md)`
   - Frequency target: ~30-50 references to external resources

4. **Missing/Orphaned** (referenced file doesn't exist)
   - These are potential issues to flag before migration

**Validation Queries**:
```bash
# Count all markdown links
grep -r "\[.*\](.*\.md)" .claude/session-context/ | wc -l

# Extract unique link targets
grep -roh "\[.*\](\([^)]*\))" .claude/session-context/ | sed 's/.*(\(.*\))/\1/' | sort -u

# Check for missing targets (broken links before migration)
for link in $(grep -roh "\[.*\](\([^)]*\))" .claude/session-context/ | sed 's/.*(\(.*\))$/\1/' | sort -u); do
  if [[ ! -f "$link" ]] && [[ ! -f ".claude/session-context/$link" ]]; then
    echo "BROKEN: $link"
  fi
done
```

**Acceptance Criteria**:
- ✅ Complete link map established (2,341 expected)
- ✅ <5% broken links identified (and documented)
- ✅ All external references point to real files
- ✅ No circular reference chains (verify DAG structure)

#### 1.1.4 Git History Baseline

**Objective**: Establish clean git state before migration

| Check | Command | Expected | Notes |
|-------|---------|----------|-------|
| **Status Clean** | `git status .claude/session-context/` | `nothing to commit` | No pending changes |
| **All Files Indexed** | `git ls-files .claude/session-context/ \| wc -l` | 974 files | Complete index |
| **No Stashes** | `git stash list \| grep session-context` | 0 stashes | No hidden changes |
| **File Modes OK** | `git ls-files -s .claude/session-context/` | All 100644 or 100755 | No unusual permissions |

**Acceptance Criteria**:
- ✅ `git status` shows clean state
- ✅ 974 files in git index
- ✅ No stashed changes
- ✅ All file modes are standard (100644)

---

## 2. Reference Integrity Validation

### 2.1 MEMORY.md Link Audit

**Objective**: Validate all 230-280 links in MEMORY.md before migration

#### 2.1.1 Link Target Existence

**Validation Process**:
```bash
# Extract all links from MEMORY.md
grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | sort -u

# For each link, verify it exists
while read link; do
  if [[ ! -f "$link" ]] && [[ ! -f ".claude/session-context/$link" ]]; then
    echo "BROKEN: $link"
  fi
done < links-list.txt
```

**Expected Results**:
- ✅ 0-5 broken links (acceptable pre-migration)
- ✅ All linked files found in either memory/ or session-context/
- ✅ No case-sensitivity issues (exact filename match)

#### 2.1.2 Bidirectional Reference Mapping

**Process**:
1. Parse all links from MEMORY.md → build forward map
2. For each file, check if it's mentioned in MEMORY.md
3. Identify orphaned files (files with no MEMORY.md reference)
4. Identify dangling references (MEMORY.md → missing files)

**Coverage Calculation**:
```bash
total_files=$(find .claude/session-context -type f | wc -l)
referenced_files=$(grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | \
  while read f; do
    [[ -f ".claude/session-context/$f" ]] && echo "$f"
  done | sort -u | wc -l)
coverage=$((referenced_files * 100 / total_files))
echo "Coverage: $coverage% ($referenced_files/$total_files)"
```

**Acceptance Criteria**:
- ✅ >97% of files referenced in MEMORY.md
- ✅ <5 orphaned files (acceptable, may be old/archived)
- ✅ <5 dangling MEMORY.md references (acceptable, may be notes)

#### 2.1.3 Anchor/Section Link Validation

**Objective**: Ensure all `#section` anchor links are valid

**Validation**:
```bash
# Extract all anchor links from MEMORY.md
grep -o "\[.*\](#[^)]*)" MEMORY.md | sed 's/.*](\(#[^)]*\))/\1/' | sort -u

# For each anchor, verify target heading exists in source file
# Example: [foo](#bar) → verify "## bar" or similar heading exists in target
```

**Acceptance Criteria**:
- ✅ 0-2 broken anchor links (acceptable, may be reorganized)
- ✅ All heading anchors match markdown heading syntax

---

## 3. Cross-Reference Network Analysis

### 3.1 Markdown Link Graph

**Objective**: Build and validate complete reference network

#### Link Graph Structure

```
Nodes: 974 files (session-context/)
Edges: 2,341 markdown links (estimated)
Expected Properties:
  - Single connected component (all files reachable from some root)
  - DAG (Directed Acyclic Graph) — no circular references
  - Hub files: MEMORY.md, archive_*.md, common reference points
  - Orphan files: <3% with no inbound references
```

**Analysis Queries**:
```bash
# In-degree (how many files reference each file)
# Out-degree (how many files each file references)
# Identify hubs (high in-degree)
# Identify orphans (zero in-degree)

echo "Top 10 most-referenced files:"
grep -roh "\[.*\](\([^)]*\))" .claude/session-context/ | sed 's/.*(\(.*\))$/\1/' | \
  sort | uniq -c | sort -rn | head -10
```

**Acceptance Criteria**:
- ✅ Single connected component (DAG topology)
- ✅ 0 circular reference chains
- ✅ Hub files identified (MEMORY.md, archive_*.md)
- ✅ <3% orphan files

#### Topic Coherence

**Objective**: Verify files group logically by date/topic

**Metrics**:
- **Temporal Coherence**: Files from same date reference each other (expected: 80%+)
- **Topic Clustering**: Related topics form clusters (qualitative)
- **Anomalous Files**: Isolated files with no date-cohort references (flag if >5)

**Calculation**:
```bash
# Group files by date (YYYY-MM-DD)
# For each group, count intra-group references vs. total references
# Report percentage

for date in $(ls .claude/session-context | cut -d- -f1-3 | sort -u); do
  files_in_date=$(ls .claude/session-context/${date}* | wc -l)
  intra_refs=$(grep -l "${date}" .claude/session-context/${date}* | \
    xargs grep -roh "\[.*\](.*.md)" | grep "${date}" | wc -l)
  echo "$date: $files_in_date files, $intra_refs intra-refs"
done
```

**Acceptance Criteria**:
- ✅ >75% temporal coherence (same-date files reference each other)
- ✅ No more than 3-5 completely isolated files
- ✅ Clear topic clusters (archer-supreme, embodiment, etc.)

#### External Reference Validation

**Objective**: Verify all cross-directory references are valid

**Categories**:
1. **docs/** → Architecture, operations, development guides
2. **.aiad/** → Policies, protocols, enforcement rules
3. **CLAUDE.md** → Project instructions
4. **AGENTS.md** → Agent registry
5. **modules/** → Modular architecture documentation

**Validation**:
```bash
# Extract all cross-directory references
grep -roh "\[.*\](\([^)]*\))" .claude/session-context/ | sed 's/.*(\(.*\))$/\1/' | \
  grep "^\.\." | while read ref; do
    if [[ ! -f "$ref" ]]; then
      echo "BROKEN: $ref"
    fi
  done
```

**Acceptance Criteria**:
- ✅ 100% of cross-directory references valid
- ✅ No stale references to deleted/moved content
- ✅ Proper path syntax (no malformed URLs)

---

## 4. Content Quality Validation

### 4.1 Markdown Syntax & Structure

**Objective**: Ensure all 974 files are well-formed markdown

#### Syntax Validation

| Check | Tool | Criteria | Notes |
|-------|------|----------|-------|
| **Code Fences** | `grep -c "^\`\`\`" | Even number (paired) | Unclosed blocks |
| **Bracket Matching** | Custom parser | All `[` have `]`, etc. | Unmatched brackets |
| **Table Syntax** | `grep "^\|"` | Columns align | Table integrity |
| **Emphasis Markers** | `grep "*_" ` | Paired or unmatched? | Orphaned markers |

**Commands**:
```bash
# Check for unclosed code fences
for file in .claude/session-context/*.md; do
  open_count=$(grep -c "^\`\`\`" "$file")
  if (( open_count % 2 != 0 )); then
    echo "UNCLOSED: $file"
  fi
done

# Check for unmatched brackets
for file in .claude/session-context/*.md; do
  while IFS= read -r line; do
    open_b=$(grep -o '\[' <<< "$line" | wc -l)
    close_b=$(grep -o '\]' <<< "$line" | wc -l)
    if (( open_b != close_b )); then
      echo "MISMATCH in $file: $line"
    fi
  done < "$file"
done
```

**Acceptance Criteria**:
- ✅ 0 unclosed code fences
- ✅ 0 unmatched brackets
- ✅ 0 broken table syntax
- ✅ 0 orphaned emphasis markers

#### Metadata Completeness

**Required Elements**:
1. **Date/Title** — Clear date reference (filename or heading)
2. **Summary** — Brief overview of session/topic
3. **Status** — ✅, 🔴, ⚠️, or status indicator
4. **Deliverables** — What was completed/achieved
5. **Git References** — Commit SHAs, issue #, MR !

**Validation**:
```bash
# Check each file for required sections
for file in .claude/session-context/*.md; do
  echo "Checking $file:"
  [[ $(head -20 "$file" | grep -i "^#\|date\|summary") ]] && echo "  ✅ Title" || echo "  ❌ Title"
  [[ $(grep -i "^##.*summary\|^##.*overview" "$file") ]] && echo "  ✅ Summary" || echo "  ⚠️  Summary"
  [[ $(grep "✅\|🔴\|⚠️\|LIVE\|PUSHED\|committed" "$file") ]] && echo "  ✅ Status" || echo "  ⚠️  Status"
done
```

**Acceptance Criteria**:
- ✅ >95% of files have clear title
- ✅ >90% of files have summary section
- ✅ >85% of files have status indicator
- ✅ >80% of files reference git commits/issues

#### Content Integrity

**Objective**: Detect truncated, corrupted, or incomplete files

| Check | Criteria | Flag | Notes |
|-------|----------|------|-------|
| **File Size** | >500 bytes for session docs | <500 bytes | Too short, likely incomplete |
| **End Character** | Ends with `.`, `)`, or blank line | Mid-sentence? | Truncation detection |
| **Replacement Chars** | No U+FFFD (Unicode replacement) | U+FFFD found | Corruption indicator |
| **Common Patterns** | No "see below", "continued..." | Pattern found | Artificial truncation |

**Commands**:
```bash
# Find suspiciously small files
find .claude/session-context -type f -size -500c -exec ls -l {} \;

# Check for truncation patterns
grep -l "see below\|continued\|more details\|TBD" .claude/session-context/*.md

# Detect UTF-8 replacement characters
grep -r $'�' .claude/session-context/ && echo "CORRUPTION DETECTED"

# Check file endings
for file in .claude/session-context/*.md; do
  tail -c 1 "$file" | od -c | grep -q "n $" || echo "NO NEWLINE: $file"
done
```

**Acceptance Criteria**:
- ✅ >95% of files ≥500 bytes
- ✅ 0 files ending abruptly (mid-sentence)
- ✅ 0 UTF-8 replacement characters
- ✅ 0 truncation patterns

---

## 5. Timestamp & Chronological Validation

### 5.1 Timeline Integrity

#### Timestamp Extraction

**Sources** (priority order):
1. **Filename** (primary): `YYYY-MM-DD` or `YYYYMMDD`
2. **Content** (secondary): `Date:`, `timestamp:`, `initiated:`
3. **Git metadata**: `git log --date=iso` (fallback)

**Normalization**:
```bash
# Extract filename timestamp
echo "2026-05-22-embodiment-phase2-iie-committed.md" | \
  sed 's/^\([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\).*/\1/'  # → 2026-05-22

# Extract content timestamp
grep -h "^Date: \|^timestamp: " .claude/session-context/*.md | \
  sed 's/.*: //' | sort -u

# Normalize to ISO-8601
echo "2026-05-22" | xargs -I {} date -d "{}" "+%Y-%m-%dT00:00:00Z"
```

**Acceptance Criteria**:
- ✅ 100% of files have parseable timestamps
- ✅ All timestamps in valid range (2024-12-17 to 2026-05-22)
- ✅ 0 future-dated files
- ✅ <2% filename-vs-content timestamp discrepancies

#### Chronological Ordering

**Validation**:
```bash
# Sort all files by timestamp
ls -1 .claude/session-context/*.md | while read f; do
  ts=$(basename "$f" | cut -d- -f1-3)
  echo "$ts $f"
done | sort | head -20

# Check for "out of order" anomalies
# (rare but documented if found)
```

**Acceptance Criteria**:
- ✅ >99% of files maintain chronological order (by date)
- ✅ Within same day: multiple sessions OK
- ✅ No more than 2-3 "out of order" anomalies (flagged if found)

#### Timestamp Uniqueness

**Distribution Expected**:
- Per day: 1-20 files (average ~4)
- Per hour: 0-5 files
- Per minute: 0-2 files
- Per second: 0 (no duplicates)

**Validation**:
```bash
# Files per day
ls -1 .claude/session-context/*.md | cut -d- -f1-3 | sort | uniq -c | sort -rn

# Files per hour (extract from content if available)
grep -h "^Date: " .claude/session-context/*.md | \
  sed 's/.*: //' | cut -d: -f1-2 | sort | uniq -c | sort -rn

# Duplicate timestamps
find .claude/session-context -type f -printf '%T@ %p\n' | sort | \
  awk '{print int($1 / 1), $2}' | uniq -d | wc -l
```

**Acceptance Criteria**:
- ✅ Max 20 files per day
- ✅ Max 5 files per hour
- ✅ 0 duplicate timestamps (second-level)

---

## 6. Git History Preservation

### 6.1 Commit History Validation

#### File Origin Tracking

**Objective**: Ensure all files have intact git history

```bash
# Verify files in git index
git ls-files .claude/session-context/ | wc -l  # Expected: 974

# Get first commit for each file
git log --follow --diff-filter=A -- .claude/session-context/ | \
  grep "^commit\|^Date:" | paste - - | head -20

# Check for unusual mode changes
git log --follow --name-status -- .claude/session-context/ | \
  grep "^[TR]" | head -10
```

**Acceptance Criteria**:
- ✅ 974 files in git index
- ✅ All files have creation commit (A flag)
- ✅ 0 mode changes (no 100755 → 100644 conversions)

#### Commit Message Preservation

**Validation**:
```bash
# Extract commit hash, author, date, message for random sample
git log --follow --all -- .claude/session-context/*.md | \
  grep "^commit\|^Author:\|^Date:\|^    " | \
  head -100

# Check for truncated messages (rare)
git log --all -- .claude/session-context/*.md | \
  sed -n '/^    /p' | awk 'length > 200 {print}' | head -5
```

**Acceptance Criteria**:
- ✅ All commit messages complete (not truncated)
- ✅ All commits valid (40-char SHA)
- ✅ Histogram of commits per file (expected: mostly 1-5)

#### Rebase/Merge History

**Validation**:
```bash
# Check for multiple authors on same file
git log --follow --all --format="%aN" -- .claude/session-context/*.md | \
  sort | uniq -c | sort -rn | head -20

# Check for revert commits
git log --all --grep="Revert\|revert" -- .claude/session-context/ | \
  grep "^commit" | wc -l  # Expected: 0-1 (rarely reverted)

# Check for merge commits
git log --follow --all --merges -- .claude/session-context/ | \
  grep "^commit" | wc -l  # Expected: <5
```

**Acceptance Criteria**:
- ✅ Max 2-3 distinct authors per file
- ✅ 0-1 revert commits (acceptable)
- ✅ <5 merge commits affecting these files

---

## 7. Platform Doctrine Compliance

### 7.1 Quality Gate Integration

#### DOCS Pillar (Documentation Standard)

**Requirements**:
- Clear, cohesive structure
- No orphaned sections
- Proper citation of references
- Evidence-backed claims (NCLB)

**Validation**:
```bash
# Check for clear headings
for file in .claude/session-context/*.md; do
  heading_count=$(grep "^#" "$file" | wc -l)
  [[ $heading_count -eq 0 ]] && echo "NO HEADINGS: $file"
done

# Check for orphaned code blocks or sections
for file in .claude/session-context/*.md; do
  fence_count=$(grep -c "^\`\`\`" "$file")
  [[ $((fence_count % 2)) -ne 0 ]] && echo "UNCLOSED FENCE: $file"
done
```

**Acceptance Criteria**:
- ✅ 100% of files have at least one heading
- ✅ 0 orphaned code blocks or sections
- ✅ All claims have supporting evidence (see NCLB below)

#### HYGIENE Pillar (Repository Hygiene)

**Requirements**:
- No temporary/debug files
- No build artifacts
- No IDE-generated files
- Standard naming conventions

**Validation**:
```bash
# Check for temporary files
find .claude/session-context -type f \( -name "*.tmp" -o -name "*.bak" -o -name "*.swp" \) | \
  wc -l  # Expected: 0

# Check filenames follow kebab-case
find .claude/session-context -type f -name "*[A-Z]*" | \
  wc -l  # Expected: 0 (all lowercase with hyphens)

# Check for suspicious files
find .claude/session-context -type f \( -name "*.pyc" -o -name "*.o" -o -name ".DS_Store" \) | \
  wc -l  # Expected: 0
```

**Acceptance Criteria**:
- ✅ 0 temporary files (.tmp, .bak, .swp)
- ✅ 100% of filenames in kebab-case
- ✅ 0 build artifacts or IDE files

#### CZE Pillar (Czech Language Excellence)

**Requirements**:
- Code identifiers in English
- Human-readable content can be in Czech
- Proper language separation

**Validation**:
```bash
# Check for hardcoded Czech in code blocks
for file in .claude/session-context/*.md; do
  grep -A 10 "^\`\`\`" "$file" | \
    grep -E "función|funkce|def|class" | \
    grep -E "[áíé]" && echo "CZECH IN CODE: $file"
done

# Check for language consistency (qualitative)
head -50 .claude/session-context/*.md | \
  grep "^#" | head -20  # Should be clear language (CZ or EN)
```

**Acceptance Criteria**:
- ✅ 0 Czech identifiers in code blocks
- ✅ Section headings clear (language OK)
- ✅ No language-mixing in metadata

#### NCLB Pillar (No Claim Left Behind)

**Requirements**:
- Every quantitative claim has supporting evidence
- No unverified assertions
- Proper citations (commit SHA, issue #, metric)

**Validation**:
```bash
# Extract quantitative claims
grep -rE "[0-9]+(/[0-9]+)?\s*(test|commit|issue|PR|file)" \
  .claude/session-context/*.md | head -50

# For each claim, verify citation exists
# Example: "45/45 tests green" → verify commit SHAs exist in git log

echo "Extracting claims (sample):"
grep -rE "✅|🟢|PASS|green|complete" .claude/session-context/*.md | \
  head -20
```

**Acceptance Criteria**:
- ✅ >95% of quantitative claims have citations
- ✅ All commit SHAs exist in git log
- ✅ All issue references valid (cross-checked with GitLab)

#### GITL Pillar (GitLab Integration & Traceability)

**Requirements**:
- All commits referenced are real
- All issues referenced exist
- All MR references are valid

**Validation**:
```bash
# Extract commit SHAs (format: [a-f0-9]{7,40})
grep -roE '[0-9a-f]{7,40}' .claude/session-context/*.md | sort -u | while read sha; do
  git rev-parse --quiet --verify "${sha}^{commit}" || echo "INVALID SHA: $sha"
done

# Extract issue references (#NNN)
grep -roE '#[0-9]+' .claude/session-context/*.md | sort -u

# Extract MR references (!NN)
grep -roE '![0-9]+' .claude/session-context/*.md | sort -u
```

**Acceptance Criteria**:
- ✅ 100% of commit SHAs exist in git history
- ✅ 95%+ of issue references are valid
- ✅ 95%+ of MR references are valid
- ✅ <5 unverifiable references (acceptable for archived/external)

---

## 8. Post-Migration Verification

### 8.1 Destination State Audit

#### File Presence Verification

**Objective**: Confirm all 974 files migrated successfully

```bash
# Count files in destination
find ~/.claude/projects/-Users-korczis-dev-prismatic-platform/memory -type f | wc -l
# Expected: 974

# Verify byte-for-byte match
for file in .claude/session-context/*.md; do
  dest="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory/$(basename $file)"
  [[ ! -f "$dest" ]] && echo "MISSING: $dest" && continue
  
  src_md5=$(md5sum "$file" | awk '{print $1}')
  dst_md5=$(md5sum "$dest" | awk '{print $1}')
  [[ "$src_md5" != "$dst_md5" ]] && echo "CORRUPTED: $file"
done
```

**Acceptance Criteria**:
- ✅ 974 files in memory/
- ✅ 100% MD5 match with source
- ✅ 0 duplicates in memory/

#### Metadata Preservation

**Objective**: Verify file metadata unchanged

```bash
# Check modification times (should match source)
stat -f "%Sm" .claude/session-context/some-file.md
stat -f "%Sm" ~/.claude/projects/.../memory/some-file.md

# Check file owners
ls -l .claude/session-context | awk '{print $3}' | sort | uniq
# Expected: korczis (or root, if migrated by root)

# Check file permissions
find ~/.claude/projects/.../memory -type f -exec stat -f "%A" {} \; | sort | uniq
# Expected: -rw-r--r-- (644) or -rwxr-xr-x (755)
```

**Acceptance Criteria**:
- ✅ mtime preserved (source ≈ destination)
- ✅ All files owned by korczis or migration user
- ✅ All files readable (mode 644+)

#### Content Integrity Check

**Objective**: Verify no corruption during migration

```bash
# SHA256 hash validation
for file in .claude/session-context/*.md; do
  dest="$HOME/.claude/projects/-Users-korczis-dev-prismatic-platform/memory/$(basename $file)"
  src_sha=$(sha256sum "$file" | awk '{print $1}')
  dst_sha=$(sha256sum "$dest" | awk '{print $1}')
  [[ "$src_sha" != "$dst_sha" ]] && echo "SHA256 MISMATCH: $file"
done

# Line ending check (should be LF, not CRLF)
file ~/.claude/projects/.../memory/*.md | grep -i "crlf" && \
  echo "WARNING: CRLF line endings detected"

# UTF-8 BOM check
for file in ~/.claude/projects/.../memory/*.md; do
  xxd -l 3 "$file" | grep -q "efbb bf" && echo "BOM DETECTED: $file"
done
```

**Acceptance Criteria**:
- ✅ 100% SHA256 match with source
- ✅ No CRLF line endings (all LF)
- ✅ No UTF-8 BOM introduced

---

## 9. Link Revalidation (Post-Migration)

### 9.1 MEMORY.md Link Update

**Objective**: Update and verify all 230-280 links after migration

```bash
# For each link in MEMORY.md, verify target exists in memory/
grep -o "\[.*\](.*.md)" MEMORY.md | sed 's/.*](\(.*\))/\1/' | while read link; do
  if [[ ! -f "~/.claude/projects/.../memory/$link" ]]; then
    echo "BROKEN LINK: $link"
  fi
done
```

**Link Update Pattern**:

Before migration:
```markdown
[2026-05-22 entry](2026-05-22-embodiment-phase2-iie-committed.md)
```

After migration:
```markdown
[2026-05-22 entry](2026-05-22-embodiment-phase2-iie-committed.md)
# (same filename, just different directory)
```

**Acceptance Criteria**:
- ✅ 100% of MEMORY.md links valid
- ✅ 0 broken links
- ✅ All paths resolve correctly

### 9.2 Internal Cross-Reference Update

**Objective**: Verify files that reference each other still work

```bash
# Rescan all markdown links in memory/
find ~/.claude/projects/.../memory -name "*.md" -exec grep -o "\[.*\](.*.md)" {} +

# For each link, verify target exists
# (same validation as MEMORY.md, extended to all files)
```

**Acceptance Criteria**:
- ✅ All intra-memory links valid
- ✅ All external links (docs/, .aiad/) still work
- ✅ Complete link graph still connected

### 9.3 Archive Links

**Objective**: Verify archive pointer integrity

```bash
# Check for archive_*.md files in memory/
ls ~/.claude/projects/.../memory/archive_*.md | wc -l

# Verify they're mentioned in MEMORY.md
grep "archive_" MEMORY.md | wc -l

# Verify no orphaned archives
find ~/.claude/projects/.../memory -name "archive_*.md" | while read f; do
  basename "$f" | xargs -I {} grep -q "{}" MEMORY.md || echo "ORPHANED: $f"
done
```

**Acceptance Criteria**:
- ✅ All archive_*.md files in memory/
- ✅ All archives mentioned in MEMORY.md
- ✅ 0 orphaned archive files

---

## 10. Regression Validation

### 10.1 MEMORY.md Loadability

**Objective**: Ensure MEMORY.md still functions correctly

```bash
# Parse markdown syntax
python3 -c "import markdown; markdown.markdown(open('MEMORY.md').read())" && \
  echo "✅ Valid markdown"

# Verify YAML frontmatter (if present)
head -20 MEMORY.md | grep -q "^---" && \
  python3 -c "import yaml; yaml.safe_load(open('MEMORY.md'))" && \
  echo "✅ Valid YAML frontmatter"

# Measure file size and load time
wc -c MEMORY.md  # Expected: ~150KB
time cat MEMORY.md > /dev/null  # Expected: <100ms
```

**Acceptance Criteria**:
- ✅ Valid markdown syntax
- ✅ Valid YAML frontmatter (if present)
- ✅ File size ≈150KB (no significant change)
- ✅ Load time <500ms

### 10.2 Memory Directory Integrity

**Objective**: Verify memory/ directory is functional

```bash
# Directory permissions
stat -f "%A" ~/.claude/projects/.../memory/

# File count stability
find ~/.claude/projects/.../memory -type f | wc -l  # Should be stable

# Index operation test (simulated)
time grep -r "session" ~/.claude/projects/.../memory/ > /dev/null 2>&1
```

**Acceptance Criteria**:
- ✅ Directory permissions: 755
- ✅ File count: exactly 974 (stable)
- ✅ Index operations <5 seconds

### 10.3 Git Operations

**Objective**: Verify git still works with memory/ directory

```bash
# Git status
git status memory/ | grep -q "nothing to commit" && echo "✅ Clean state"

# Git log
git log memory/ --oneline | head -1 && echo "✅ Git log works"

# Pre-commit hooks (simulate)
./scripts/validate-migration/validate-doctrine-compliance.sh memory/
```

**Acceptance Criteria**:
- ✅ `git status` shows expected state
- ✅ `git log` works (history present)
- ✅ All pre-commit hooks pass

---

## 11. Validation Execution Framework

### 11.1 Script Suite Architecture

```
scripts/validate-migration/
├── validate-pre-migration.sh       # Phases 1-3
├── validate-links.sh               # Phases 2, 9
├── validate-timestamps.sh          # Phase 5
├── validate-git-history.sh         # Phase 6
├── validate-content-quality.sh     # Phases 4, 8
├── validate-doctrine-compliance.sh # Phase 7
├── validate-post-migration.sh      # Phase 8
├── validate-regression.sh          # Phase 10
├── validate-complete.sh            # Orchestrator
└── lib/
    ├── common.sh
    ├── markdown-parser.sh
    ├── link-extractor.sh
    ├── timestamp-parser.sh
    └── git-validator.sh
```

### 11.2 Invocation Patterns

```bash
# Phase 1-3: Pre-migration audit
./scripts/validate-migration/validate-pre-migration.sh

# Phase 8: Post-migration audit
./scripts/validate-migration/validate-post-migration.sh

# All phases (recommended)
./scripts/validate-migration/validate-complete.sh

# With options
./scripts/validate-migration/validate-complete.sh \
  --verbose \
  --fix-links \
  --report=json
```

---

## 12. Quality Gates & Success Criteria

### Pre-Migration Gate (MUST PASS)

- [ ] 0 file integrity errors
- [ ] 0 timestamp parse errors
- [ ] 0 git history issues
- [ ] >95% MEMORY.md links valid

### Post-Migration Gate (MUST PASS)

- [ ] 100% files migrated (byte-for-byte)
- [ ] 100% MEMORY.md links valid
- [ ] 0 data corruption
- [ ] All doctrine hooks pass

### Regression Gate (MUST PASS)

- [ ] MEMORY.md loads correctly
- [ ] All git operations work
- [ ] No performance regression
- [ ] All external refs valid

---

## 13. Rollback Procedures

### Pre-Migration Snapshot

```bash
tar czf /tmp/session-context-backup-$(date +%s).tar.gz \
  .claude/session-context/

find .claude/session-context -type f | wc -l > /tmp/migration-baseline-count.txt
find .claude/session-context -type f -exec md5sum {} \; > /tmp/migration-baseline-checksums.txt
```

### Rollback Steps

1. Restore files: `tar xzf /tmp/session-context-backup-*.tar.gz`
2. Verify checksums: `md5sum -c /tmp/migration-baseline-checksums.txt`
3. Restore git state: `git checkout .claude/session-context/`
4. Investigate: `./scripts/validate-migration/validate-post-migration.sh --verbose`

---

## 14. Timeline & Ownership

| Phase | Task | Est. Duration |
|-------|------|---|
| Design validation framework | Completed | — |
| Implement validation scripts | 2-4 hours | — |
| Run pre-migration validation | 15-30 min | — |
| Execute migration | 30-60 min | — |
| Run post-migration validation | 15-30 min | — |
| Fix broken links | 30-60 min | — |
| Final regression testing | 15-30 min | — |
| Commit and merge | 5-10 min | — |

---

## 15. Monitoring & Metrics

### Key Metrics

- **Link Integrity** — % of links that resolve (Target: 100%)
- **Timestamp Validity** — % of timestamps that parse (Target: 100%)
- **File Completeness** — % of files meeting quality standards (Target: >95%)
- **Git History Preservation** — % of files with intact history (Target: 100%)
- **Doctrine Compliance** — % of files passing doctrine gates (Target: 100%)

### Reporting

- **Pre-migration Report** — Baseline metrics
- **Post-migration Report** — Final metrics
- **Regression Report** — Comparison to baseline (all metrics should match ±1%)

---

## Conclusion

This comprehensive validation framework ensures:

1. **Baseline Established** — Pre-migration audit captures clean state
2. **Completeness Verified** — Cross-reference network fully analyzed
3. **Integrity Ensured** — Timestamps valid, git history preserved
4. **Quality Confirmed** — Doctrine compliance validated
5. **Regression Tested** — All existing workflows still functional
6. **Rollback Capable** — Complete recovery procedure documented

All validation is **automated**, **integrated with platform quality gates**, and supports **zero-defect migration**.

---

**Version**: 1.0  
**Date**: 2026-05-22  
**Status**: DESIGN COMPLETE — Ready for implementation
