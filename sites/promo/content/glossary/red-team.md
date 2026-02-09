+++
title = "Red Team"
weight = 19
[extra]
description = "Adversarial simulation team using 5 epistemic attack primitives in sandboxed environments"
category = "security"
related_terms = ["color-teams", "blue-team", "purple-team", "nabla-infinity", "black-team", "gray-team", "tactical-execution"]
+++

## Definition

The Red Team is a Color Team of 4 agents that simulates epistemic attacks using five primitives: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking. All execution occurs in sandboxed environments with synthetic data only. The team generates adversarial scenarios from a 329-entry attack taxonomy.

## Context

Within the Prismatic Platform, Red Team operations are commanded by `red-commander` (L3) and executed by three L2 specialists: `red-epistemic-attacker` (truth distortion and source poisoning), `red-drift-inducer` (sub-threshold drift attacks), and `red-scenario-generator` (multi-technique scenario composition). Findings flow to Purple Team for synthesis and Blue Team for defense posture assessment. Zero network access and sandbox isolation are enforced for all Red Team operations.

## See Also

- [Blue Team](/glossary/blue-team/) - Defensive counterpart
- [Purple Team](/glossary/purple-team/) - Synthesis of Red-Blue findings
- [Color Teams](/glossary/color-teams/) - Full team overview
- [NABLA Infinity](/glossary/nabla-infinity/) - Epistemic framework attacked in simulation
