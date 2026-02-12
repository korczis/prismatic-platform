+++
title = "Red Team"
weight = 19
[extra]
description = "Adversarial simulation team using 5 epistemic attack primitives in sandboxed environments"
category = "security"
related_terms = ["color-teams", "blue-team", "purple-team", "nabla-infinity", "black-team", "gray-team", "tactical-execution"]
+++

## Definition

The Red Team is a Color Team of 4 agents that simulates epistemic attacks using five primitives: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking. All execution occurs in sandboxed environments with synthetic data only. The team generates adversarial scenarios from a 329-entry attack taxonomy to test platform defenses.

## Context in Prismatic

Within the Prismatic Platform, Red Team operations are commanded by `red-commander` (L3) and executed by three L2 specialists: `red-epistemic-attacker` (truth distortion and source poisoning), `red-drift-inducer` (sub-threshold drift attacks), and `red-scenario-generator` (multi-technique scenario composition). Findings flow to Purple Team for synthesis and Blue Team for defense posture assessment. Zero network access and sandbox isolation are enforced for all Red Team operations.

## Key Characteristics

- **5 Attack Primitives**: Truth distortion, confidence manipulation, signal poisoning, drift induction, salience hijacking
- **329-Entry Taxonomy**: Comprehensive catalog of adversarial scenarios for systematic security testing
- **Sandbox Isolation**: All operations execute in isolated environments with synthetic data only
- **Zero Network Access**: Red Team agents have no network connectivity to prevent accidental exposure

## Related Terms

- [Blue Team](@/glossary/blue-team.md) - Defensive counterpart receiving Red findings
- [Purple Team](@/glossary/purple-team.md) - Synthesis hub for Red-Blue loop closure
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework tested through adversarial simulation
- [Color Teams](@/glossary/color-teams.md) - Full overview of all six color team operations
- [Tactical Execution](@/glossary/tactical-execution.md) - L2 tier of Red Team specialists

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
