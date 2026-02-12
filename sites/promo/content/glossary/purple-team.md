+++
title = "Purple Team"
weight = 21
[extra]
description = "Central synthesis hub with sole authority for Red-Blue loop closure"
category = "security"
related_terms = ["color-teams", "red-team", "blue-team", "trinity-gate", "regression-test", "white-team"]
+++

## Definition

The Purple Team is a Color Team of 4 agents serving as the central hub for Red-Blue loop closure. It holds sole authority for closure state transitions, preventing premature closure of security findings. The team maps Red findings to Blue defenses bidirectionally, evaluates 4-condition closure requirements, and guards against regression traps across the security lifecycle.

## Context in Prismatic

Within the Prismatic Platform, Purple Team embodies the principle that "Purple is the property of the system when it stops lying to itself." Commanded by `purple-coordinator` (L3), its specialists include `purple-mapper` (bidirectional finding-to-defense mapping), `purple-closure-analyst` (4-condition closure evaluation and false closure detection), and `purple-regression-guard` (regression trap management and deployment gate enforcement). No security finding can be closed without Purple Team authorization.

## Key Characteristics

- **Sole Closure Authority**: Only Purple Team can close security findings, preventing premature dismissal
- **Bidirectional Mapping**: Maps Red Team findings to Blue Team defenses and vice versa for complete coverage
- **4-Condition Evaluation**: Requires all four closure conditions to be met before accepting finding resolution
- **Regression Guard**: Dedicated agent prevents previously-closed findings from reappearing undetected

## Related Terms

- [Red Team](@/glossary/red-team.md) - Adversarial simulation team producing findings for synthesis
- [Blue Team](@/glossary/blue-team.md) - Defensive evidence team providing defense posture data
- [White Team](@/glossary/white-team.md) - Verification team whose proofs feed into closure decisions
- [Color Teams](@/glossary/color-teams.md) - Full overview of all six color team operations
- [Regression Test](@/glossary/regression-test.md) - Related code-level pattern for preventing recurrence

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
