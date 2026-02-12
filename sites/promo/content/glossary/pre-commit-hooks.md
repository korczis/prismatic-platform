+++
title = "Pre-Commit Hooks"
weight = 70
[extra]
description = "Automated quality enforcement executed before each git commit"
category = "architecture"
related_terms = ["quality-gates", "session-discipline", "gitlab-ci", "nm-nd", "violation-protocol", "zero-warning-policy"]
+++

## Definition

Pre-Commit Hooks are git hook scripts that execute automatically before each commit is finalized. They run quality checks including compilation verification, Credo static analysis, test execution for modified files, Quality Debt Point scanning, and predictive regression prevention. If any check fails, the commit is blocked until the issue is resolved. Bypassing hooks is strictly forbidden.

## Context in Prismatic

Within the Prismatic Platform, pre-commit hooks are defined in `.githooks/` and include the Predictive Pre-Commit quality protection system. Hooks detect risk patterns (new `Process.sleep` calls, `length() > 0` anti-patterns, missing `@spec` annotations, unsafe map access, high-risk file modifications) before code enters the repository. The `--no-verify` flag is absolutely forbidden by Session Discipline protocol, and its use triggers L4 Supreme Review escalation.

## Key Characteristics

- **Predictive Detection**: Identifies risk patterns and anti-patterns before code enters the repository
- **Blocking Enforcement**: Failed checks prevent the commit from completing until issues are resolved
- **No Bypass Allowed**: Usage of `--no-verify` is forbidden and triggers L4 Supreme Review escalation
- **Multi-Phase Validation**: Runs compilation, static analysis, testing, and pattern scanning in sequence

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Full enforcement pipeline that hooks invoke
- [Session Discipline](@/glossary/session-discipline.md) - Protocol forbidding hook bypass
- [Violation Protocol](@/glossary/violation-protocol.md) - Escalation for hook bypass attempts
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Compilation standard enforced by hooks
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Governing framework mandating hook compliance

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
