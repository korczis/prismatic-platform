+++
title = "NO MERCY"
weight = 1
[extra]
description = "Zero tolerance for incomplete implementations, untested code, quality violations"
category = "doctrine"
related_terms = ["no-doubts", "nm-nd", "violation-protocol", "clean-run", "cascade", "code-coverage", "exunit", "property-based-testing", "qdp", "typespec"]
+++

## Definition

NO MERCY is the enforcement arm of the NM/ND Doctrine that mandates zero tolerance for incomplete implementations, untested code, quality violations, and deferred fixes. Every line of code must be production-ready from the moment of creation, with 100% test coverage and zero stubs, mocks, placeholders, or TODO markers.

## Context

Within the Prismatic Platform, NO MERCY governs all code delivery. Pre-commit hooks block any commit that fails quality gates. There are no exceptions for "fix later" -- every implementation must be complete, every bug fix must include regression tests, and every compilation must produce zero warnings. This principle ensures the platform maintains its 100/100 quality score across all 13 quality domains.

## See Also

- [NO DOUBTS](/glossary/no-doubts/) - The investigative counterpart
- [NM/ND Doctrine](/glossary/nm-nd/) - The combined enforcement framework
- [Violation Protocol](/glossary/violation-protocol/) - Escalation for doctrine breaches
- [Quality Gates](/glossary/quality-gates/) - Automated enforcement pipeline
