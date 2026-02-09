+++
title = "Purple Team"
weight = 21
[extra]
description = "Central synthesis hub with sole authority for Red-Blue loop closure"
category = "security"
related_terms = ["color-teams", "red-team", "blue-team", "trinity-gate", "regression-test"]
+++

## Definition

The Purple Team is a Color Team of 4 agents serving as the central hub for Red-Blue loop closure. It holds sole authority for closure state transitions, preventing premature closure of security findings. The team maps Red findings to Blue defenses bidirectionally, evaluates 4-condition closure requirements, and guards against regression traps.

## Context

Within the Prismatic Platform, Purple Team embodies the principle that "Purple is the property of the system when it stops lying to itself." Commanded by `purple-coordinator` (L3), its specialists include `purple-mapper` (bidirectional finding-to-defense mapping), `purple-closure-analyst` (4-condition closure evaluation and false closure detection), and `purple-regression-guard` (regression trap management and deployment gate enforcement). No security finding can be closed without Purple Team authorization.

## See Also

- [Red Team](/glossary/red-team/) - Adversarial findings source
- [Blue Team](/glossary/blue-team/) - Defensive evidence source
- [Color Teams](/glossary/color-teams/) - Full team overview
- [Regression Test](/glossary/regression-test/) - Related pattern for code-level closure
