# Session Context Timestamp Enforcement — Operational Procedures Guide

**Version**: 1.0.0  
**Date**: 2026-05-23  
**Audience**: Platform developers, AIAD orchestration teams  
**Status**: ✅ OPERATIONAL

---

## Quick Start

### Creating a New Session Context File (30 seconds)

```bash
# Standard method (recommended)
scripts/session_context_new.sh "Brief mission description here"

# The script will:
# 1. Generate YYYY-MM-DD-{slug}.md filename
# 2. Create file with default template
# 3. Open in your editor (EDITOR environment variable)
# 4. Auto-stage for commit

# Then: Edit file content → Save → Commit
```

### Complete Workflow (2 minutes)

```bash
# 1. Create new session context (opens editor)
scripts/session_context_new.sh "Mission: Optimize API response times"

# 2. Editor appears, write your content
#    (Example structure provided in template)

# 3. Save and exit editor

# 4. Stage and commit (pre-commit hook validates filename)
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: document API optimization mission"

# Done! Hook verified filename compliance automatically
```

---

## Part 1: File Creation Methods

### Method 1: Helper Script (RECOMMENDED)

**When to use**: Creating new session context files in normal workflow

**Syntax**:
```bash
scripts/session_context_new.sh "mission description" [--template=TYPE] [--dry-run]
```

**Parameters**:
- `mission description` (required): What you're documenting
- `--template=TYPE` (optional): `default` | `minimal` | `full`
- `--dry-run` (optional): Show what would be created, don't create

**Examples**:

```bash
# Standard usage (default template, opens editor)
scripts/session_context_new.sh "Fix critical authentication bug"

# With specific template (see templates section below)
scripts/session_context_new.sh "Architecture review" --template=full

# Dry-run (preview filename without creating)
scripts/session_context_new.sh "Test mission" --dry-run
# Output: Would create: 2026-05-23-test-mission.md
```

**What happens**:
1. Script generates today's date (YYYY-MM-DD)
2. Slugifies mission description (lowercase, kebab-case)
3. Checks for collisions (adds counter if duplicate exists)
4. Creates file with template content
5. Stages file in git
6. Opens in editor (launches `$EDITOR`)
7. You write content, save, exit
8. Script confirms staging status

**Benefits**:
- ✅ Automatic timestamp (never wrong date)
- ✅ Guaranteed format compliance
- ✅ No manual file manipulation
- ✅ Pre-commit hook integration

### Method 2: Manual Creation

**When to use**: Script unavailable or special cases

**Step 1: Generate Filename**
```bash
# Get today's date
DATE=$(date +%Y-%m-%d)
echo $DATE  # Output: 2026-05-23

# Slugify mission description
MISSION="Fix authentication bug"
SLUG=$(echo "$MISSION" | tr '[:upper:]' '[:lower:]' | sed 's/ /-/g')
echo $SLUG  # Output: fix-authentication-bug

# Combine
FILENAME="${DATE}-${SLUG}.md"
echo $FILENAME  # Output: 2026-05-23-fix-authentication-bug.md
```

**Step 2: Create File**
```bash
touch ".claude/session-context/${FILENAME}"
```

**Step 3: Add Content (use template below)**
```bash
cat > ".claude/session-context/${FILENAME}" << 'EOF'
# [Mission Title]

**Date**: [Today's date]
**Author**: [Your name]
**Status**: In Progress

---

## Executive Summary

[Brief overview of the mission]

---

## Context

[Background information]

---

## Findings

[Key findings and discoveries]

---

## Decisions

[Decisions made during the mission]

---

## Next Steps

[Actions for follow-up]
EOF
```

**Step 4: Verify Format**
```bash
# Check that filename is valid
# Should match: YYYY-MM-DD-{lowercase-slug}.md
ls .claude/session-context/2026-05-23-fix-authentication-bug.md
```

**Step 5: Commit**
```bash
git add ".claude/session-context/2026-05-23-fix-authentication-bug.md"
git commit -m "session: document authentication bug fix mission"
# Pre-commit hook validates filename automatically
```

---

## Part 2: File Templates

### Template: Default (Recommended for most missions)

**Use case**: General mission documentation, typical session context

```markdown
# [Mission Title — Replace with Your Title]

**Date**: [Today's date in YYYY-MM-DD format]
**Author**: [Your name or team]
**Status**: In Progress | ✅ Complete | ⏳ Paused

---

## Executive Summary

[One paragraph: What is the mission? What problem does it solve?]

---

## Context & Background

[Why is this mission important? What led to it?]

---

## Key Findings

- Finding 1: [Description]
- Finding 2: [Description]
- Finding 3: [Description]

---

## Decisions Made

| Decision | Rationale | Impact |
|----------|-----------|--------|
| Decision 1 | Why? | What changed? |
| Decision 2 | Why? | What changed? |

---

## Technical Details

[Implementation details, code samples, or architecture changes if applicable]

---

## Results & Verification

[What was accomplished? How was it verified?]

---

## Lessons Learned

[What insights were gained? What would we do differently?]

---

## Next Steps

- [ ] Task 1
- [ ] Task 2
- [ ] Task 3

---

## References

[Links to related issues, PRs, documentation]
```

### Template: Minimal (Quick notes, brief sessions)

**Use case**: Short sessions, quick notes, daily standups

```markdown
# [Mission]

**Date**: [YYYY-MM-DD]  
**Status**: In Progress

## Notes

[Your content here]

## Next

[What's next]
```

### Template: Full (Comprehensive analysis, major missions)

**Use case**: Complex analysis, multi-phase missions, architecture decisions

```markdown
# [Mission Title — Detailed Analysis]

**Date**: [YYYY-MM-DD]  
**Author**: [Name/Team]  
**Status**: In Progress | ✅ Complete  
**Duration**: [HH:MM or estimate]  
**Effort**: [Low | Medium | High]

---

## I. Executive Summary

### Problem Statement
[What is the core problem?]

### Proposed Solution
[How will it be solved?]

### Expected Outcome
[What success looks like]

---

## II. Detailed Analysis

### Current State
[As-is situation]

### Future State
[To-be situation]

### Gap Analysis
[What needs to change]

---

## III. Implementation Plan

### Phase 1: [Name]
- Duration: [estimate]
- Deliverables: [list]
- Risks: [identify]

### Phase 2: [Name]
- Duration: [estimate]
- Deliverables: [list]
- Risks: [identify]

---

## IV. Technical Specifications

### Architecture Changes
[Diagrams, code samples, design patterns]

### Data Model Changes
[If applicable]

### API Changes
[If applicable]

---

## V. Testing Strategy

### Unit Tests
[Coverage requirements]

### Integration Tests
[Workflow verification]

### Acceptance Criteria
[Definition of done]

---

## VI. Risk Assessment

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| R1 | Low | High | [How to prevent] |
| R2 | Medium | Medium | [How to prevent] |

---

## VII. Timeline

| Phase | Start | Duration | End | Owner |
|-------|-------|----------|-----|-------|
| Phase 1 | Date | Time | Date | Person |
| Phase 2 | Date | Time | Date | Person |

---

## VIII. Results & Outcomes

### Quantitative Metrics
- Metric 1: [Value]
- Metric 2: [Value]

### Qualitative Assessment
[Non-numeric outcomes, learnings]

### Verification
[How was success validated?]

---

## IX. Lessons Learned

### What Worked Well
- [Item 1]
- [Item 2]

### What Could Improve
- [Item 1]
- [Item 2]

### Recommendations
- [Action 1]
- [Action 2]

---

## X. References

- [Issue #123](link)
- [PR !456](link)
- [Related Documentation](link)

---

## XI. Appendix

[Additional details, logs, artifacts]
```

---

## Part 3: File Naming Convention

### Format

```
YYYY-MM-DD-{slug}.md
```

### Rules

| Rule | Requirement | Example |
|------|-------------|---------|
| **Date** | Always first, ISO 8601 (YYYY-MM-DD) | `2026-05-23-` |
| **Slug** | Kebab-case, lowercase, ≤60 chars | `-mission-description` |
| **Case** | All lowercase except leading digits | ✅ `2026-05-23-api-optimization.md` |
| **Hyphens** | Use for word separation, not numbers | ✅ `plat-103-fix` | ❌ `PLAT_103_FIX` |
| **Spaces** | Convert to hyphens | `My mission` → `my-mission` |
| **Numbers** | Preserve in slug | ✅ `plat-103`, `http2-protocol` |
| **Special chars** | Only hyphens allowed | ❌ `mission@v2`, ✅ `mission-v2` |

### Examples

| Mission | Filename |
|---------|----------|
| "Fix critical authentication bug" | `2026-05-23-fix-critical-authentication-bug.md` |
| "Optimize API response times" | `2026-05-23-optimize-api-response-times.md` |
| "PLAT-103 implementation review" | `2026-05-23-plat-103-implementation-review.md` |
| "Architecture decision for multi-tenancy" | `2026-05-23-architecture-decision-multi-tenancy.md` |
| "Post-mortem: Database migration incident" | `2026-05-23-post-mortem-database-migration-incident.md` |

### Anti-Patterns (What NOT to do)

| Bad | Why | Good |
|-----|-----|------|
| `2026-05-23_mission.md` | Underscores not allowed | `2026-05-23-mission.md` |
| `2026-05-23 mission.md` | Spaces not allowed | `2026-05-23-mission.md` |
| `MISSION-2026-05-23.md` | Date not first | `2026-05-23-mission.md` |
| `2026-05-23-MISSION.md` | Uppercase not allowed | `2026-05-23-mission.md` |
| `2026-05-23-mission v2.md` | Version needs hyphen | `2026-05-23-mission-v2.md` |
| `20260523-mission.md` | Date format wrong | `2026-05-23-mission.md` |

---

## Part 4: Integration with Development Workflow

### Integrating into Your Daily Routine

**Scenario: You're starting a new mission**

```
1. Start working (investigation, coding, etc.)
2. Create session context file (scripts/session_context_new.sh)
3. Document findings as you go
4. Commit before ending session
```

**Example workflow**:

```bash
# Morning: Start mission
scripts/session_context_new.sh "Investigate API timeout issues"
# Edit file with initial observations

# During work: Update file with findings
# (Keep file open in editor while working)

# End of session: Commit
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: api timeout investigation findings"
```

### Integration with Git Workflow

**Pre-commit Hook (Automatic)**:

The hook runs automatically on every commit:
```bash
git commit  # Hook validates YYYY-MM-DD-{slug}.md format automatically
```

**Skip Hook (If Absolutely Necessary)**:

```bash
# Method 1: Environment variable
SESSION_CONTEXT_BYPASS=1 git commit -m "message"

# Method 2: Commit trailer
git commit -m "message

[HYGIENE:SESSION_CONTEXT]"

# Method 3: Pattern exemption (documented)
# .gitignore patterns auto-exempt files

# Note: Bypass should be rare and documented
```

### Integration with CI/CD

**Validation**: CI/CD will validate:
- All session context files follow naming convention
- No broken references to renamed files
- Documentation is complete and current

---

## Part 5: Common Scenarios

### Scenario 1: Quick Bug Fix Session

**Situation**: You're fixing a bug; want to document findings

```bash
# 1. Create context file
scripts/session_context_new.sh "Fix: infinite loop in cache decorator"

# 2. Add findings as you debug
# (Edit the file in your text editor)

# 3. Commit when done
git add .claude/session-context/2026-05-23-fix-infinite-loop-cache-decorator.md
git commit -m "session: document infinite loop bug fix process"
```

**File content example**:
```markdown
# Fix: Infinite Loop in Cache Decorator

**Date**: 2026-05-23
**Status**: ✅ Complete

## Problem
Cache invalidation was not clearing in-memory cache, causing infinite loops
in downstream request handlers.

## Root Cause
Missing `WeakMap` cleanup on decorator unmount.

## Solution
Added explicit cleanup in decorator's `willUnmount` lifecycle.

## Verification
- Unit test: 15/15 pass
- Integration test: Cache clears correctly after 5 iterations
- Regression test: No performance regression detected
```

### Scenario 2: Architecture Review Session

**Situation**: Complex architecture decision; need detailed documentation

```bash
# 1. Create with full template
scripts/session_context_new.sh "Architecture decision: multi-tenancy approach" --template=full

# 2. Document detailed analysis
# (Use full template sections)

# 3. Get team feedback (can add to file)

# 4. Commit decision
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: document multi-tenancy architecture decision"
```

### Scenario 3: Multiple Files in One Session

**Situation**: Multiple parallel investigations; want separate files

```bash
# Create first file
scripts/session_context_new.sh "Investigation: API latency metrics"

# Create second file
scripts/session_context_new.sh "Investigation: database query optimization"

# Work on both in parallel
# Update files as findings emerge

# Commit both together
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: parallel investigations into performance bottlenecks"
```

---

## Part 6: Verification & Validation

### Verify File is Compliant

```bash
# Check your file before committing
FILENAME="2026-05-23-my-mission.md"

# Should match pattern: YYYY-MM-DD-{slug}.md
if [[ $FILENAME =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9](-[a-z0-9]+)*\.md$ ]]; then
  echo "✅ Filename is compliant"
else
  echo "❌ Filename is NOT compliant"
fi
```

### Pre-commit Validation

```bash
# The hook will catch issues automatically
git commit  # Hook validates filename

# If filename is wrong, you'll see:
# ❌ Error: Session context filename does not match pattern YYYY-MM-DD-{slug}.md
# Rename file and try again

# To rename:
git mv .claude/session-context/BadName.md .claude/session-context/2026-05-23-good-name.md
git commit
```

### Test Helper Script

```bash
# Test dry-run to preview filename
scripts/session_context_new.sh "Test mission" --dry-run

# Expected output:
# Would create: 2026-05-23-test-mission.md
# Template: default
# (No file actually created)
```

---

## Part 7: Troubleshooting

### Problem: Hook Rejects My Filename

**Symptom**: 
```
Error: Session context filename does not match pattern
```

**Solution**:
```bash
# 1. Check filename format
ls -1 .claude/session-context/*.md | tail -1

# 2. Verify it matches YYYY-MM-DD-{slug}.md pattern
# Fix if needed (lowercase, hyphens only, date first)

# 3. Rename file
git mv .claude/session-context/BadName.md .claude/session-context/2026-05-23-good-name.md

# 4. Commit again
git commit -m "session: document [correct description]"
```

### Problem: Helper Script Not Creating File

**Symptom**:
```
Command not found: scripts/session_context_new.sh
```

**Solution**:
```bash
# 1. Check if script exists
ls -la scripts/session_context_new.sh

# 2. Make it executable
chmod +x scripts/session_context_new.sh

# 3. Try again
scripts/session_context_new.sh "Mission description"
```

### Problem: Editor Not Opening

**Symptom**:
```
Cannot open editor (no file created)
```

**Solution**:
```bash
# 1. Set EDITOR environment variable
export EDITOR=vim  # or nano, emacs, etc.

# 2. Try helper script again
scripts/session_context_new.sh "Mission description"

# 3. Or create manually (see manual creation section)
```

### Problem: Collision/Duplicate Filename

**Symptom**:
```
File already exists: 2026-05-23-my-mission.md
```

**Solution**:
```bash
# 1. Helper script auto-handles this:
scripts/session_context_new.sh "My mission"
# Creates: 2026-05-23-my-mission-2.md (if first exists)

# 2. Or choose different slug name:
scripts/session_context_new.sh "My mission version 2"
# Creates: 2026-05-23-my-mission-version-2.md
```

---

## Part 8: Advanced Topics

### Batch Creating Multiple Files

```bash
# If you have multiple missions to document at once:

for mission in "api-optimization" "database-migration" "security-audit"; do
  scripts/session_context_new.sh "$mission" --dry-run
done

# Then create each one interactively:
scripts/session_context_new.sh "api-optimization"
scripts/session_context_new.sh "database-migration"
scripts/session_context_new.sh "security-audit"
```

### Restoring Accidentally Deleted File

```bash
# If you accidentally delete a session context file:

# 1. Find file in git history
git log --all --full-history --name-only -- "*mission-name*"

# 2. Recover from latest commit
git checkout HEAD~1 -- .claude/session-context/2026-05-23-mission-name.md

# 3. Verify recovery
ls -l .claude/session-context/2026-05-23-mission-name.md

# 4. Commit recovery
git add .claude/session-context/2026-05-23-mission-name.md
git commit -m "chore: recover deleted session context file"
```

### Updating LATEST_SESSION Symlink

```bash
# The LATEST_SESSION.md symlink points to most recent file
# It updates automatically when you create new files

# To manually update (rare):
cd .claude/session-context/
rm LATEST_SESSION.md
ln -s 2026-05-23-current-mission.md LATEST_SESSION.md
```

---

## Part 9: Best Practices

### DO ✅

- ✅ Create session context file at start of mission
- ✅ Update file as work progresses
- ✅ Use helper script (`scripts/session_context_new.sh`)
- ✅ Keep filename lowercase, hyphens only
- ✅ Use YYYY-MM-DD date format (today's date)
- ✅ Write clear, actionable findings
- ✅ Commit before end of session
- ✅ Reference issues/PRs in content
- ✅ Use templates for consistency

### DON'T ❌

- ❌ Don't use UPPERCASE in filename (hook rejects)
- ❌ Don't use underscores (use hyphens instead)
- ❌ Don't put date anywhere but first position
- ❌ Don't include spaces in filename
- ❌ Don't use special characters except hyphens
- ❌ Don't manually modify filename dates after creation
- ❌ Don't delete files without documenting reason
- ❌ Don't use `--no-verify` to bypass hook

---

## Part 10: Quick Reference

### Commands Summary

```bash
# Create new session context (recommended)
scripts/session_context_new.sh "Mission description"

# Dry-run preview
scripts/session_context_new.sh "Mission" --dry-run

# With full template
scripts/session_context_new.sh "Mission" --template=full

# Manual creation
DATE=$(date +%Y-%m-%d)
touch ".claude/session-context/$DATE-mission-name.md"

# Verify compliance
ls -1 .claude/session-context/*.md | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}' | wc -l

# Check git history
git log --follow -- .claude/session-context/2026-05-23-mission.md
```

### Filename Quick Reference

| What to document | Filename example |
|------------------|------------------|
| Bug fix | `2026-05-23-fix-authentication-bug.md` |
| Feature | `2026-05-23-feature-multi-tenancy-support.md` |
| Architecture | `2026-05-23-arch-api-v2-redesign.md` |
| Investigation | `2026-05-23-investigation-database-slow-queries.md` |
| Review | `2026-05-23-review-pr-1234-cache-layer.md` |
| Incident | `2026-05-23-incident-api-timeout-2600-requests.md` |
| Planning | `2026-05-23-planning-q2-roadmap.md` |

---

## Part 11: Support & Escalation

### Questions?

1. **Check this guide**: Most common questions answered above
2. **Read session context README**: `.claude/session-context/README.md`
3. **Review examples**: Look at existing files in `.claude/session-context/`
4. **Check hook documentation**: `.githooks/pre-commit.d/75-session-context-timestamp-enforcement`

### Issues?

1. **File won't commit**: Check filename format (YYYY-MM-DD-{slug}.md)
2. **Script not found**: Ensure scripts/ is executable (`chmod +x scripts/session_context_new.sh`)
3. **Editor not opening**: Set `export EDITOR=vim` (or your editor)
4. **Git history lost**: Use git history recovery procedures (see advanced section)

### Emergency Bypass

```bash
# If absolute emergency (rare - document reason):
SESSION_CONTEXT_BYPASS=1 git commit -m "emergency: [reason]"

# Then submit issue explaining bypass
# Follow up with proper session context file next time
```

---

## Final Summary

The session context timestamp enforcement system makes it trivial to create properly-organized documentation files:

1. **Use the helper script**: `scripts/session_context_new.sh "your mission"`
2. **Write content**: Edit in your preferred editor
3. **Commit normally**: `git commit` validates automatically
4. **That's it**: Pre-commit hook ensures compliance

The system is designed to make compliance the **path of least resistance**.

---

**Version**: 1.0.0  
**Last Updated**: 2026-05-23  
**Maintained by**: Prismatic Platform Team

