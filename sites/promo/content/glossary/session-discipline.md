+++
title = "Session Discipline"
weight = 69
[extra]
description = "Mandatory GitLab tracking, continuous commits, push enforcement for all sessions"
category = "architecture"
related_terms = ["gitlab-ci", "pre-commit-hooks", "quality-gates", "nm-nd", "git-trees"]
+++

## Definition

Session Discipline is a P0 (Absolute) protocol mandating that every development session follows strict operational procedures: GitLab issue creation for all work items, continuous atomic commits (no batching), immediate push to remote after each commit, local testing before every commit, all hooks passing (no --no-verify bypass), and session context persistence. Violation triggers L3-L4 escalation.

## Context

Within the Prismatic Platform, Session Discipline ensures traceability and prevents work loss. The protocol explicitly forbids `git commit --no-verify`, `git push --no-verify`, batching multiple changes in one commit, committing without test verification, working without a GitLab ticket, and ending a session with unpushed commits. Session state is saved to `.claude/session-context/` for continuity. The SessionLifecycle GenServer automates hook execution at session boundaries.

## See Also

- [Pre-Commit Hooks](/glossary/pre-commit-hooks/) - Enforcement mechanism within sessions
- [GitLab CI/CD](/glossary/gitlab-ci/) - Remote pipeline validating session output
- [NM/ND Doctrine](/glossary/nm-nd/) - Governing framework for session standards
- [Quality Gates](/glossary/quality-gates/) - Gates enforced within sessions
