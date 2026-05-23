# Session Context Operational Guide for AI Agents

**Version**: 1.0.0  
**Purpose**: Step-by-step procedure for agents creating session-context artifacts  
**Audience**: Claude/AIAD agents generating documentation during missions  
**Last Updated**: 2026-05-23

---

## Overview

Every AI agent mission should create a **session context file** — a timestamped markdown document capturing mission state, decisions, and deliverables. This guide walks you through the process.

### Why Session Context Files?

- **Operational Continuity**: Next session inherits clear mission context
- **Decision Audit Trail**: Future operators understand causality
- **Chronological Ordering**: Filename date enables instant timeline queries
- **Team Cognition**: Humans and AI agents stay aligned on progress
- **Knowledge Capture**: Learnings are recorded for future reference

---

## Quick Start (TL;DR)

```bash
# 1. Plan filename at session START
DATE=$(date +%Y-%m-%d)
SLUG="archer-supreme-mission-xyz"
FILE=".claude/session-context/${DATE}-${SLUG}.md"

# 2. Create with mandatory header
mkdir -p .claude/session-context
cat > "$FILE" <<'EOF'
# Archer Supreme Mission XYZ

**Mission**: Prove pattern XYZ works in production  
**Status**: IN PROGRESS  
**Date**: 2026-05-23  
**Deliverables**: Component, hook, tests  

## Summary

[Your summary here]

## Progress

- [ ] Phase 1: Design
- [ ] Phase 2: Implementation
- [ ] Phase 3: Testing
- [ ] Phase 4: Validation

## Blockers

None currently.

## Next Steps

[Your next steps here]
EOF

# 3. Add to git immediately
git add "$FILE"

# 4. Update as you work
# (Edit the file directly as mission progresses)

# 5. Final commit
git commit -m "docs(session-context): ${DATE}-${SLUG}

Completed: [Mission summary]
Status: COMMITTED to main

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Detailed Workflow

### Step 1: Plan the Filename (BEFORE SESSION STARTS)

A good filename tells the story immediately:

```
DATE: 2026-05-23
MISSION: "Implement Chart.js integration pattern"
PHASE: "Phase 1 POC"

→ SLUG: "dashboard-chartjs-phase1-poc"
→ FILENAME: "2026-05-23-dashboard-chartjs-phase1-poc.md"
```

**Slug Guidelines**:
- Use **kebab-case** (hyphens, lowercase)
- Keep to **2–8 words** describing the mission core
- Use **phase indicator** only if multi-session mission (e.g., `-phase-1`, `-phase-2`, `-final`)
- Examples: `archer-supreme-dx-enforcement`, `embodiment-phase2-iie`, `ma-dd-final-delivery`

### Step 2: Create File with Mandatory Header

Create the file **immediately** (even if blank) and add to git. This signals intent and prevents duplicate filenames.

**Mandatory Header Sections**:

```markdown
# [Mission Title in Title Case]

**Mission**: [One-sentence description of what you're trying to prove/build]  
**Status**: IN PROGRESS  
**Date**: YYYY-MM-DD  
**Deliverables**: [Comma-separated list]  
**Blockers**: [None currently] OR [List blockers]

## Summary

[2–3 sentence summary of mission context and approach]

## Progress

- [ ] Phase 1: [First major milestone]
- [ ] Phase 2: [Second major milestone]
- [ ] Phase 3: [Final validation]

## Details

[Detailed progress, findings, decisions — update as session proceeds]

## Next Steps

[What's next after this session]

## Status

**Current**: IN PROGRESS  
**Expected Completion**: [Date or "TBD"]  
**Risk Level**: LOW | MEDIUM | HIGH  
```

### Step 3: Add to Git Immediately

```bash
FILE=".claude/session-context/2026-05-23-dashboard-chartjs-phase1-poc.md"
git add "$FILE"

# Verify
git status | grep session-context
```

This ensures:
- File shows up in `git status`
- Pre-commit hook validates filename format
- You can continue editing without re-adding

### Step 4: Update Regularly During Session

As you work, update the file to reflect progress:

- **Status**: `IN PROGRESS` → `COMPLETE` → `COMMITTED` or `DEFERRED`
- **Progress checklist**: Check off completed phases
- **Blockers**: Add/remove as issues surface
- **Details**: Document findings, decisions, debugging insights

**Example in-flight update**:

```markdown
## Progress

- [x] Phase 1: Design pattern for Chart.js hook (COMPLETE 14:30)
- [x] Phase 2: Implement component + hook (COMPLETE 15:45)
- [ ] Phase 3: Write integration tests
- [ ] Phase 4: Validate against dashboard styles

## Details

### Chart.js Integration Pattern

Created new module `PrismaticWeb.Hooks.ChartJsHook` with:
- Dataset binding via socket assigns
- Automatic resize handling
- Color theme integration via DashboardTheme

### Testing Status

- Component tests: 12/12 passing
- Hook tests: 8/8 passing
- Integration: TBD

### Blockers

None yet. Phase 3 can proceed as planned.
```

### Step 5: Final Commit with Reference

When session is complete or deferring work, commit with reference to session file:

```bash
# Commit changes with session reference
git commit -m "docs(session-context): 2026-05-23-dashboard-chartjs-phase1-poc

Completed mission: Prove Chart.js integration pattern
Deliverables: Component + hook + 20 tests (all green)
Status: COMMITTED to main

Documented in: .claude/session-context/2026-05-23-dashboard-chartjs-phase1-poc.md

Co-Authored-By: Claude <noreply@anthropic.com>"
```

### Step 6: Link from MEMORY.md (Optional but Recommended)

If your session is significant, add entry to MEMORY.md:

**Location**: `~/.claude/projects/*/memory/MEMORY.md`

**Entry Format**:

```markdown
- [Dashboard Chart.js Phase 1 POC](../.claude/session-context/2026-05-23-dashboard-chartjs-phase1-poc.md) — ✅ COMPLETE (all tests green, ready for merge)
```

This helps future sessions quickly find related work.

---

## Template Gallery

### Simple Single-Session Mission

```markdown
# Mission Title

**Mission**: Description  
**Status**: IN PROGRESS  
**Date**: 2026-05-23  
**Deliverables**: X, Y, Z

## Summary

[Brief context]

## Implementation

[What you did]

## Results

[What you found]

## Next

[What's next]
```

### Multi-Phase Mission (Phase 1 of 3)

```markdown
# Mission Title — Phase 1

**Mission**: Description  
**Status**: IN PROGRESS  
**Date**: 2026-05-23  
**Phase**: 1 of 3  
**Deliverables**: Design doc, POC component

## Summary

[Context and approach]

## Phase 1: Design & POC

### Goals
- [ ] Document pattern
- [ ] Prove in POC
- [ ] Validate performance

### Results

[Phase 1 findings]

### Blockers

[Any issues preventing Phase 2]

## Upcoming Phases

**Phase 2** (2026-05-24): Implementation → see `2026-05-24-mission-title-phase-2.md`  
**Phase 3** (2026-05-25): Integration & validation
```

### Quick Fix / Bug Report

```markdown
# Bug Fix: Issue #1234

**Issue**: [Link to GitLab issue]  
**Status**: COMPLETE  
**Date**: 2026-05-23  
**Deliverables**: Fix commit + regression test

## Problem

[Description of bug and root cause]

## Solution

[What changed, why it works]

## Validation

- [x] Regression test: 1 new test proving fix
- [x] Related tests: all green
- [x] Manual verification: [evidence]
```

### Investigation / Analysis

```markdown
# ČEZ × REDACTED M&A Due Diligence

**Mission**: Validate M&A claims for ČEZ/REDACTED acquisition  
**Status**: COMPLETE  
**Date**: 2026-05-14  
**Deliverables**: DD report (8 sections, 67 sources)

## Summary

Retro DD for EUR 846.5M acquisition (closed 2024-08-29).

## High-Level Findings

- **Company Valuation**: [Finding 1]
- **Market Position**: [Finding 2]
- **Regulatory**: [Finding 3]

## Detailed Analysis

[Sections covering each claim]

## Evidence Quality

All findings triangulated with 3+ independent sources. See appendix for source matrix.
```

---

## Troubleshooting

### Pre-Commit Hook Rejects My File

**Error**: `error: Session context file does not follow naming doctrine`

**Solution**:
1. Check filename: Should be `YYYY-MM-DD-{slug}.md`
2. Rename if needed: `git mv old-name.md new-name.md`
3. Retry commit

### File Not Showing in Git Status

**Problem**: Created file but `git status` doesn't show it

**Solution**:
```bash
# Add it explicitly
git add .claude/session-context/2026-05-23-*.md

# Verify
git status | grep session-context
```

### Filename Too Long or Invalid Characters

**Problem**: Slug has spaces, underscores, or is too long

**Solution**:
- Use kebab-case (hyphens): `archer-supreme-dx-enforcement` ✅
- Avoid underscores: `archer_supreme_dx` ❌
- Max 8 words in slug
- No special characters

### I Forgot to Create the File Before I Started

**Solution** (retroactive creation):
```bash
# Use git log to find your work
DATE=$(git log --oneline --all | grep "your commit message" | head -1)

# Create and backdate session file
FILE=".claude/session-context/${DATE}-mission-slug.md"
touch -t $(date -d "$DATE" +%Y%m%d%H%M) "$FILE"

# Add and commit
git add "$FILE"
git commit -m "docs(session-context): retroactive documentation"
```

---

## Best Practices

### 1. Create File FIRST, Then Work

Don't wait until the end of session. Create the file with header at the START:

```bash
# Good: Creates file immediately
touch ".claude/session-context/2026-05-23-mission.md"
git add ".claude/session-context/2026-05-23-mission.md"

# Bad: File created at session end; timeline gets muddled
```

### 2. Use Consistent Status Markers

Keep status updates consistent:

```
Status: IN PROGRESS
Status: BLOCKED (by issue #1234)
Status: COMPLETE (all deliverables met)
Status: COMMITTED to main
Status: DEFERRED to 2026-05-24
```

### 3. Link to Related Issues/MRs

Include references to GitLab issues and MRs:

```markdown
## Related Issues

- [Issue #1234](https://gitlab.com/korczis/prismatic-platform/-/issues/1234) — Original requirement
- [MR !42](https://gitlab.com/korczis/prismatic-platform/-/merge_requests/42) — Implementation PR
```

### 4. Document Decisions, Not Just Results

Future readers want to know **why** decisions were made:

```markdown
## Design Decisions

### Why Chart.js instead of D3?
- D3 has browser extension conflicts (MetaMask SES)
- Chart.js integrates cleanly with Flowbite
- Performance requirements met (<250ms page load)
```

### 5. Update MEMORY.md for Significant Work

If session is >2 hours or affects multiple domains, add MEMORY entry:

```markdown
- [Dashboard Phase 1 POC](.claude/session-context/2026-05-23-dashboard-chartjs-phase1-poc.md) — ✅ COMPLETE
```

---

## Integration with CI/CD

### Pre-Commit Hook Validation

The `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh` hook:

1. **Detects** new `.md` files in `.claude/session-context/`
2. **Validates** format: `YYYY-MM-DD-{slug}.md` (preferred) or legacy `{any}.md` (compat)
3. **Rejects** non-markdown files (`.txt`, `.json`, etc.)
4. **Provides** helpful error message with examples
5. **Exits**: 0 if all files valid; 1 if invalid files found

### CI Validation (Future)

The `mix check.doctrines` → `SCTX` gate will:

1. **Check** temporal ordering (filename date vs. commit date ±1 day)
2. **Detect** duplicate mission slugs on same date
3. **Generate** audit report: `docs/operations/session-context-audit-report.md`
4. **Fail** if temporal anomalies detected

---

## Links & Reference

- **Policy**: [.aiad/policies/sctx-session-context-timestamp-enforcement.policy.md](../../.aiad/policies/sctx-session-context-timestamp-enforcement.policy.md)
- **Directory README**: [.claude/session-context/README.md](../../.claude/session-context/README.md)
- **Full Doctrine**: See CLAUDE.md → "Session Context Timestamp Doctrine"

---

## Questions?

If you have questions about session-context conventions:

1. Check [.claude/session-context/README.md](../../.claude/session-context/README.md) → "Troubleshooting"
2. Review recent session files: `ls -t .claude/session-context/2026*.md | head -5`
3. Search for similar missions: `grep -l "your-keyword" .claude/session-context/*.md`

---

**Created**: 2026-05-23  
**Maintained by**: chronic-documentation-specialist + SCTX enforcement  
**Version**: 1.0.0  
**Next review**: 2026-08-23 (quarterly)
