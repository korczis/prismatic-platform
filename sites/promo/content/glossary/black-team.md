+++
title = "Black Team"
weight = 24
[extra]
category = "security"
description = "Maximum isolation theoretical threat modeling team producing abstract models only"
related_terms = ["color-teams", "gray-team", "red-team", "purple-team", "nabla-infinity", "trinity-gate"]
+++

## Definition

The Black Team is a Color Team of 2 agents operating under maximum isolation constraints. It performs pure epistemic simulation of worst-case adversarial optimization, producing abstract threat models only. Black Team never produces executable content, has zero network connectivity, and all output is filtered through L1-L4 AbstractionFilter. The team exists to explore theoretical attack vectors that inform defensive strategy without creating actionable exploit knowledge.

## Context in Prismatic

Within the Prismatic Platform, Black Team operates in the most restricted domain of the 6 Color Teams. Commanded by `black-theorist-commander` (L3, isolated), with `black-abstraction-enforcer` (L3, safety-critical, isolated) preventing any concrete or executable output. Black Team's abstract threat models inform Red Team scenario generation but are never directly actionable. The Gray Team's Escalation Guard specifically prevents unauthorized Gray-to-Black escalation. Immutable audit trails record every Black Team operation, and ethics checks run every 10-15 seconds.

## Key Characteristics

- **Maximum Isolation**: Zero network connectivity, sandboxed execution, no access to production data or state
- **Abstract Output Only**: All output filtered through L1-L4 AbstractionFilter ensuring no executable content is ever produced
- **Dual Agent Design**: Minimal 2-agent team with the abstraction enforcer serving as a safety brake on the theorist
- **Escalation Protected**: Gray Team's `gray-escalation-guard` has override authority to prevent unauthorized access to Black Team domain

## Related Terms

- [Color Teams](@/glossary/color-teams.md) - Full overview of all 6 adversarial-defensive security teams
- [Gray Team](@/glossary/gray-team.md) - Boundary exploration team with escalation guard preventing Black access
- [Red Team](@/glossary/red-team.md) - Adversarial simulation team consuming abstract threat models
- [Purple Team](@/glossary/purple-team.md) - Synthesis team mediating findings across all teams
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing abstraction constraints
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification gate that Black Team output must pass

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
