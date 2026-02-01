+++
title = "Regression Test"
weight = 56
[extra]
description = "Mandatory test proving a bug fix prevents recurrence of the specific defect"
category = "quality"
related_terms = ["quality-gates", "nm-nd", "violation-protocol", "purple-team"]
+++

## Definition

A Regression Test is a test specifically written to verify that a previously identified and fixed bug does not recur. The platform mandates a strict protocol: identify root cause, create the test, verify it fails with unfixed code, apply the fix, verify the test passes. This protocol is non-bypassable -- every bug fix must include a regression test or the commit is blocked.

## Context

Within the Prismatic Platform, the Mandatory Regression Test Protocol is classified as P0 (Absolute) with no exceptions. Violations result in commit rejection. Each regression test report must document: the bug fixed, root cause, test file path, validation status (fails before fix, passes after fix), and coverage scope. This protocol has contributed to the platform's 5,532 test files and zero regression incidents. Purple Team's `purple-regression-guard` applies the same principle to security findings.

## See Also

- [Quality Gates](/glossary/quality-gates/) - Enforcement including regression tests
- [NM/ND Doctrine](/glossary/nm-nd/) - Governance requiring regression tests
- [Violation Protocol](/glossary/violation-protocol/) - Escalation for missing tests
- [Purple Team](/glossary/purple-team/) - Security regression guard
