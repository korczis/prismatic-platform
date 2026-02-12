+++
title = "NO MERCY"
weight = 1
[extra]
description = "Zero tolerance for incomplete implementations, untested code, quality violations"
category = "doctrine"
related_terms = ["no-doubts", "nm-nd", "violation-protocol", "clean-run", "cascade-pattern", "code-coverage", "exunit", "property-based-testing", "qdp", "typespec"]
+++

## Definition

NO MERCY is the enforcement arm of the NM/ND Doctrine that mandates zero tolerance for incomplete implementations, untested code, quality violations, and deferred fixes. Every line of code must be production-ready from the moment of creation, with 100% test coverage and zero stubs, mocks, placeholders, or TODO markers. There are no exceptions and no "fix later" deferrals.

## Context in Prismatic

Within the Prismatic Platform, NO MERCY governs all code delivery. Pre-commit hooks block any commit that fails quality gates. There are no exceptions for "fix later" -- every implementation must be complete, every bug fix must include regression tests, and every compilation must produce zero warnings. This principle ensures the platform maintains its 100/100 quality score across all 13 quality domains.

## Key Characteristics

- **Zero Tolerance**: No incomplete implementations, no stubs, no placeholders, no TODO markers accepted
- **100% Test Coverage**: All code must have comprehensive tests including unit, integration, and property-based
- **Production-Ready from Creation**: Every line of code is production-grade from the moment it is written
- **Immediate Remediation**: Issues must be fixed immediately, never deferred to "later" or "next sprint"

## Related Terms

- [NO DOUBTS](@/glossary/no-doubts.md) - The investigative counterpart requiring evidence-based decisions
- [NM/ND Doctrine](@/glossary/nm-nd.md) - The combined enforcement framework
- [Violation Protocol](@/glossary/violation-protocol.md) - L1-L4 escalation for doctrine breaches
- [Quality Gates](@/glossary/quality-gates.md) - Automated enforcement pipeline implementing NO MERCY
- [Regression Test](@/glossary/regression-test.md) - Mandatory test required for every bug fix

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
