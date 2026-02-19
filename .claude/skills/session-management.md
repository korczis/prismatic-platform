# Session Management Skill

Protocols for managing Claude Code sessions on the Prismatic Platform.

## Session Start Protocol

1. Load latest context from `.claude/session-context/`
2. Check for recent session files
3. Review platform state
4. Create GitLab issue for work items (mandatory)

## Session Context Files

- Location: `.claude/session-context/`
- Format: `YYYY-MM-DD-<description>-session.md`
- Latest: `.claude/session-context/LATEST_SESSION.md`

## Context File Contents

Every session context file must include:
- Objectives (what was planned)
- Actions taken (what was done)
- Files modified (list of changed files)
- Deliverables (what was produced)
- Key decisions (choices made and rationale)
- Next steps (recommendations for future sessions)

## Auto-Save Protocol

- Auto-save every 30 minutes during long sessions
- Final save at session end
- Check for latest session before saving (parallel-safe)

## GitLab Session Tracking (MANDATORY)

```bash
export GITLAB_TOKEN="glpat-xxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
```

- Automatic issue creation on session start
- Real-time progress tracking
- Session BLOCKED if tracking fails

## Stack-Based Conversation

The platform uses stack-based conversation tracking:
- Frame 0 initialized at session start
- Immutable frame per response
- Commands: `/stack`, `/frame N`, `/pop N`, `/fork N`, `/checkpoint <name>`, `/goto <name>`
- Active state defined ONLY by current stack
- No cross-branch merging

## Forbidden Actions

- `git commit --no-verify` - ABSOLUTELY FORBIDDEN
- `git push --no-verify` - ABSOLUTELY FORBIDDEN
- Batching multiple changes in one commit - FORBIDDEN
- Working without GitLab ticket - FORBIDDEN
- Session end without push - FORBIDDEN
