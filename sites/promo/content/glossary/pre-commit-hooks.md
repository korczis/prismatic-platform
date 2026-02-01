+++
title = "Pre-Commit Hooks"
weight = 70
[extra]
description = "Automated quality enforcement executed before each git commit"
category = "architecture"
related_terms = ["quality-gates", "session-discipline", "gitlab-ci", "nm-nd"]
+++

## Definition

Pre-Commit Hooks are git hook scripts that execute automatically before each commit is finalized. They run quality checks including compilation verification, Credo static analysis, test execution for modified files, Quality Debt Point scanning, and predictive regression prevention. If any check fails, the commit is blocked until the issue is resolved.

## Context

Within the Prismatic Platform, pre-commit hooks are defined in `.githooks/` and include the Predictive Pre-Commit quality protection system. Hooks detect risk patterns (new `Process.sleep` calls, `length() > 0` anti-patterns, missing `@spec` annotations, unsafe map access, high-risk file modifications) before code enters the repository. The `--no-verify` flag is absolutely forbidden by Session Discipline protocol, and its use triggers L4 Supreme Review escalation.

## See Also

- [Quality Gates](/glossary/quality-gates/) - Full enforcement pipeline
- [Session Discipline](/glossary/session-discipline/) - Protocol forbidding hook bypass
- [GitLab CI/CD](/glossary/gitlab-ci/) - Remote validation complementing local hooks
- [Violation Protocol](/glossary/violation-protocol/) - Escalation for hook bypass attempts
