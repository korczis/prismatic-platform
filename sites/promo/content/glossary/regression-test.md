+++
title = "Regression Test"
weight = 56
[extra]
description = "Mandatory test proving a bug fix prevents recurrence of the specific defect"
category = "quality"
related_terms = ["quality-gates", "nm-nd", "violation-protocol", "purple-team", "no-mercy"]
+++

## Definition

A Regression Test is a test specifically written to verify that a previously identified and fixed bug does not recur. The platform mandates a strict protocol: identify root cause, create the test, verify it fails with unfixed code, apply the fix, verify the test passes. This protocol is non-bypassable -- every bug fix must include a regression test or the commit is blocked.

## Context in Prismatic

Within the Prismatic Platform, the Mandatory Regression Test Protocol is classified as P0 (Absolute) with no exceptions. Violations result in commit rejection. Each regression test report must document: the bug fixed, root cause, test file path, validation status (fails before fix, passes after fix), and coverage scope. This protocol has contributed to the platform's 5,532 test files and zero regression incidents. Purple Team's `purple-regression-guard` applies the same principle to security findings.

## Key Characteristics

- **P0 Absolute Priority**: Non-bypassable protocol with no exceptions regardless of urgency or scope
- **Dual Validation**: Test must fail with unfixed code AND pass with fixed code to prove correctness
- **Mandatory Reporting**: Each fix requires documented report with root cause, test path, and validation status
- **Security Extension**: Purple Team's regression guard applies the same pattern to security finding closure

## Related Terms

- [Quality Gates](@/glossary/quality-gates.md) - Enforcement pipeline including regression test validation
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Governance framework requiring regression tests for every fix
- [Violation Protocol](@/glossary/violation-protocol.md) - Escalation triggered by missing regression tests
- [Purple Team](@/glossary/purple-team.md) - Security regression guard applying the same principle
- [NO MERCY](@/glossary/no-mercy.md) - Zero tolerance doctrine mandating complete fix coverage

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
