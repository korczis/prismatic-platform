+++
title = "Session Discipline"
weight = 7
[extra]
icon = "clock"
color = "yellow"
description = "Mandatory GitLab tracking, continuous commits, and push enforcement"
+++

## Overview

The Mandatory Session Discipline [Protocol](@/glossary/protocol.md) ensures that every development session is tracked, committed continuously, and pushed to remote. No work is ever lost, no changes go untracked.

## Session Requirements

### 1. GitLab Issue Tracking

Every session must have an associated GitLab issue.

| Requirement | Status |
|-------------|--------|
| Issue created | ✅ MANDATORY |
| Progress tracked | ✅ MANDATORY |
| Issue closed on completion | ✅ MANDATORY |

### 2. Continuous Commits

Commit frequently, not at the end.

| Rule | Enforcement |
|------|-------------|
| Atomic commits | One logical change per commit |
| No batching | Commit as you complete |
| Descriptive messages | Conventional commits format |

### 3. Push to Remote

All commits must be pushed before session end.

| Requirement | Status |
|-------------|--------|
| Push after each commit | Recommended |
| Push at session end | ✅ MANDATORY |
| No unpushed work | ✅ ENFORCED |

## Execution Flow

```
Session Start
└─> Create GitLab issue(s)
└─> Load session context

During Session
└─> Work on feature/fix
└─> Run local tests
└─> Commit IMMEDIATELY when tests pass
└─> Push to remote

Session End
└─> Ensure ALL commits pushed
└─> Save session context
└─> Close/update GitLab issues
```

## Forbidden Actions

| Action | Status |
|--------|--------|
| `git commit --no-verify` | ❌ FORBIDDEN |
| `git push --no-verify` | ❌ FORBIDDEN |
| Batching multiple changes | ❌ FORBIDDEN |
| Committing without tests | ❌ FORBIDDEN |
| Working without ticket | ❌ FORBIDDEN |
| Session end without push | ❌ FORBIDDEN |

## Violation Consequences

| Violation | Action |
|-----------|--------|
| Session without ticket | L3 REJECTION |
| Unpushed commits | L2 BLOCK |
| --no-verify usage | L4 REVIEW |
| Failed hooks bypassed | L4 REVIEW |

## Commands

| Command | Purpose |
|---------|---------|
| `/session-start` | Initialize session tracking |
| `/session-save` | Save session context |
| `/commit` | Atomic commit with tracking |
