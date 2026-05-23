# Session Context Timestamp Enforcement — Quick Reference Card

**Laminate this. Keep at desk.**

---

## One-Line Summary

Create timestamped session documentation files with: `scripts/session_context_new.sh "mission description"`

---

## The Bare Minimum

```bash
# 1. Create file (opens editor)
scripts/session_context_new.sh "what you're working on"

# 2. Write content in editor that opens

# 3. Save and exit editor

# 4. Commit (hook validates automatically)
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: brief description"

Done. Pre-commit hook verified filename compliance.
```

---

## File Format

```
YYYY-MM-DD-{slug}.md

✅ 2026-05-23-fix-authentication-bug.md
❌ 2026-05-23_fix_auth.md (underscores)
❌ FIX-AUTH-2026-05-23.md (wrong order)
❌ 2026-5-23-fix-auth.md (date format wrong)
```

**Rules**:
- Date first: YYYY-MM-DD (today's date)
- Slug: lowercase letters, numbers, hyphens only
- No spaces, underscores, or special chars

---

## Helper Script

### Basic Usage
```bash
scripts/session_context_new.sh "Mission description"
```

### Options
```bash
# With specific template
--template=default|minimal|full

# Dry-run (shows filename, doesn't create)
--dry-run
```

### Examples
```bash
scripts/session_context_new.sh "Fix API timeout issue"
scripts/session_context_new.sh "Architecture review" --template=full
scripts/session_context_new.sh "Quick test" --dry-run
```

---

## File Templates

### Default (Most Common)
```markdown
# Mission Title

**Date**: YYYY-MM-DD
**Status**: In Progress | ✅ Complete

## Summary
[Brief overview]

## Findings
[Key discoveries]

## Decisions
[What you decided]

## Next Steps
[What's next]
```

### Minimal (Quick Notes)
```markdown
# Title

**Date**: YYYY-MM-DD

## Notes
[Content]

## Next
[What's next]
```

### Full (Complex Missions)
```markdown
# Detailed Title

**Date**: YYYY-MM-DD
**Duration**: HH:MM
**Effort**: Low|Medium|High

## Problem
## Solution
## Analysis
## Timeline
## Results
## Lessons
## References
```

---

## Verification Checklist

Before committing:

- [ ] Filename matches: `YYYY-MM-DD-{slug}.md`
- [ ] Date is: Today (YYYY-MM-DD format)
- [ ] Slug is: lowercase, hyphens only
- [ ] File location: `.claude/session-context/`
- [ ] Content is complete

**Commit it:**
```bash
git commit  # Hook validates automatically
```

---

## If Something Goes Wrong

| Problem | Fix |
|---------|-----|
| Hook rejects filename | Check format: `YYYY-MM-DD-{slug}.md` |
| Script not found | `chmod +x scripts/session_context_new.sh` |
| Editor won't open | `export EDITOR=vim` (or your editor) |
| File already exists | Script auto-renames: `2026-05-23-mission-2.md` |
| Need to fix rename | `git mv old-name.md new-name.md` |

---

## Reference Examples

### Bug Fix Session
```
2026-05-23-fix-infinite-loop-cache-decorator.md
2026-05-23-fix-database-migration-timeout.md
2026-05-23-fix-memory-leak-websocket-handler.md
```

### Feature Development
```
2026-05-23-feature-multi-tenancy-support.md
2026-05-23-feature-api-v2-redesign.md
2026-05-23-feature-real-time-notifications.md
```

### Investigation
```
2026-05-23-investigation-api-latency.md
2026-05-23-investigation-database-slow-queries.md
2026-05-23-investigation-memory-spikes.md
```

### Architecture
```
2026-05-23-architecture-caching-strategy.md
2026-05-23-architecture-multi-tenancy.md
2026-05-23-architecture-api-gateway.md
```

---

## File Location

**Always here**: `.claude/session-context/`

```
.claude/session-context/
├── 2026-05-23-your-mission.md         ← NEW FILES
├── 2026-05-22-previous-session.md     ← PREVIOUS SESSIONS
├── 2026-05-21-earlier-session.md
├── README.md                           ← GUIDE
└── LATEST_SESSION.md → points to most recent
```

---

## Integrating Into Your Workflow

**Morning**: Start work → Create context file → Document as you go

**During**: Keep file open → Update findings → Add decisions

**End of day**: Finalize notes → Commit file → Move on

---

## Key Commands

```bash
# Create
scripts/session_context_new.sh "mission"

# Verify compliance
cd .claude/session-context/
ls -1 *.md | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}' | wc -l

# Check git history
git log --follow -- .claude/session-context/2026-05-23-*.md

# Commit
git add .claude/session-context/2026-05-23-*.md
git commit -m "session: brief description"

# Manual if script fails
touch ".claude/session-context/$(date +%Y-%m-%d)-mission-slug.md"
```

---

## Do's & Don'ts

**DO ✅**
- ✅ Create file at mission start
- ✅ Use helper script
- ✅ Update file during work
- ✅ Commit before day ends
- ✅ Keep filename lowercase

**DON'T ❌**
- ❌ Use UPPERCASE in filename
- ❌ Put date anywhere but first
- ❌ Use underscores (use hyphens)
- ❌ Skip the timestamp
- ❌ Use `--no-verify` to bypass hook

---

## Status Dashboard

```
Compliant files:      163/177 (92%)
Target:              177/177 (100%)
Enforcement:          ✅ Active (pre-commit hook)
Helper script:        ✅ Deployed
Documentation:        ✅ Complete
```

---

## Support

**Questions?**
1. Read: `docs/guides/session-context-operational-procedures.md`
2. Check: `.claude/session-context/README.md`
3. Examples: Browse existing files in `.claude/session-context/`

**Emergency?**
1. Reset: `git reset HEAD` (undo staging)
2. Check: `git status` (see what's staged)
3. Fix: `git mv` (rename if needed)
4. Retry: `git commit`

---

## Mission Statement

*Operational organization through systematic enforcement. Temporal archaeology through timestamped persistence. Platform excellence through unlimited authority.*

---

**Print this card. Share with team. Keep at desk.**

Version 1.0 | 2026-05-23 | Prismatic Platform ARCHER SUPREME
