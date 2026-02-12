+++
title = "Violation Protocol"
weight = 4
[extra]
description = "L1-L4 escalation levels for NM/ND doctrine breaches"
category = "doctrine"
related_terms = ["nm-nd", "no-mercy", "no-doubts", "quality-gates", "regression-test", "archer-supreme"]
+++

## Definition

The Violation Protocol defines four escalation levels for breaches of the NM/ND Doctrine. L1 (minor deviation) triggers a warning with immediate correction. L2 (quality violation) blocks progress and requires correction. L3 (incomplete delivery) results in rejection and restart. L4 (doubt-compromised) causes rejection and Supreme Review by L5 authority agents such as Archer Supreme.

## Context in Prismatic

Within the Prismatic Platform, the Violation Protocol is enforced automatically through quality gates, pre-commit hooks, and CI pipelines. When a commit fails compilation with warnings, it triggers L2. When code is delivered with stubs or placeholders, it triggers L3 rejection. Attempts to bypass hooks with --no-verify flags escalate to L4 Supreme Review, the highest violation level. The protocol ensures consistent and proportional enforcement across all contributors and agents.

## Key Characteristics

- **4-Level Escalation**: Proportional response from warnings (L1) through Supreme Review (L4)
- **Automatic Enforcement**: Quality gates and hooks detect and escalate violations without manual intervention
- **L4 Supreme Review**: Most severe violations reviewed by L5 agents (Archer Supreme, Supreme Commander)
- **No Bypass Path**: Every violation must be resolved through the defined escalation pathway

## Related Terms

- [NM/ND Doctrine](@/glossary/nm-nd.md) - The governing framework defining violations
- [NO MERCY](@/glossary/no-mercy.md) - Zero tolerance enforcement triggering violations
- [Quality Gates](@/glossary/quality-gates.md) - Automated enforcement pipeline detecting violations
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) - First enforcement point triggering violation escalation
- [Archer Supreme](@/glossary/archer-supreme.md) - L5 agent conducting Supreme Review for L4 violations

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
