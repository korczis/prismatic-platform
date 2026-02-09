+++
title = "Violation Protocol"
weight = 4
[extra]
description = "L1-L4 escalation levels for NM/ND doctrine breaches"
category = "doctrine"
related_terms = ["nm-nd", "no-mercy", "no-doubts", "quality-gates", "regression-test"]
+++

## Definition

The Violation Protocol defines four escalation levels for breaches of the NM/ND Doctrine. L1 (minor deviation) triggers a warning with immediate correction. L2 (quality violation) blocks progress and requires correction. L3 (incomplete delivery) results in rejection and restart. L4 (doubt-compromised) causes rejection and Supreme Review by L5 authority agents.

## Context

Within the Prismatic Platform, the Violation Protocol is enforced automatically through quality gates, pre-commit hooks, and CI pipelines. When a commit fails compilation with warnings, it triggers L2. When code is delivered with stubs or placeholders, it triggers L3 rejection. Attempts to bypass hooks with --no-verify flags escalate to L4 Supreme Review, the highest violation level. The protocol ensures consistent and proportional enforcement across all contributors and agents.

## See Also

- [NM/ND Doctrine](/glossary/nm-nd/) - The governing framework
- [Quality Gates](/glossary/quality-gates/) - Automated enforcement pipeline
- [Pre-Commit Hooks](/glossary/pre-commit-hooks/) - First line of enforcement
- [Archer Supreme](/glossary/archer-supreme/) - L5 agent for Supreme Review
