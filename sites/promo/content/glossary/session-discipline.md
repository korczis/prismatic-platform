+++
title = "Session Discipline"
weight = 69
[extra]
description = "Mandatory GitLab tracking, continuous commits, push enforcement for all sessions"
category = "architecture"
related_terms = ["gitlab-ci", "pre-commit-hooks", "quality-gates", "nm-nd", "git-trees", "violation-protocol"]
+++

## Definition

Session Discipline is a P0 (Absolute) protocol mandating that every development session follows strict operational procedures: GitLab issue creation for all work items, continuous atomic commits (no batching), immediate push to remote after each commit, local testing before every commit, all hooks passing (no --no-verify bypass), and session context persistence. Violation triggers L3-L4 escalation.

## Context in Prismatic

Within the Prismatic Platform, Session Discipline ensures traceability and prevents work loss. The protocol explicitly forbids `git commit --no-verify`, `git push --no-verify`, batching multiple changes in one commit, committing without test verification, working without a GitLab ticket, and ending a session with unpushed commits. Session state is saved to `.claude/session-context/` for continuity. The SessionLifecycle GenServer automates hook execution at session boundaries.

## Key Characteristics

- **Mandatory Issue Tracking**: Every work item must have a corresponding GitLab issue before work begins
- **Atomic Commits**: Changes must be committed individually and immediately, never batched
- **Immediate Push**: Every commit must be pushed to remote immediately to prevent work loss
- **No Bypass Flags**: Usage of `--no-verify` on any git command triggers L4 Supreme Review

## Related Terms

- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - Enforcement mechanism within sessions
- [Quality Gates](@/glossary/quality-gates.md) - Gates enforced at every commit during sessions
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Governing framework mandating session standards
- [Violation Protocol](@/glossary/violation-protocol.md) - Escalation for session discipline breaches
- [AIAD](@/glossary/aiad.md) - Agent standard with session discipline compliance requirements

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
