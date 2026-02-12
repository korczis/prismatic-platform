+++
title = "Gray Team"
weight = 22
[extra]
category = "security"
description = "Boundary exploration team for specification gaps, edge cases, and affordance drift"
related_terms = ["color-teams", "red-team", "nabla-infinity", "black-team", "blue-team", "purple-team"]
+++

## Definition

The Gray Team is a Color Team of 3 agents that performs read-only exploration of specification gaps, edge cases, and affordance drift. It surfaces ambiguity without resolving it, feeding boundary seeds into the Red Team pipeline for adversarial scenario generation. All Gray operations enforce zero state changes to the systems under analysis. Gray Team operates at the earliest stage of the Color Team signal flow, making it the primary source of boundary intelligence for the entire adversarial-defensive ecosystem.

## Context in Prismatic

Within the Prismatic Platform, Gray Team operates at the entry point of the Color Team signal flow across the 434-agent ecosystem. Commanded by `gray-explorer-commander` (L3), it includes `gray-edge-finder` (L4 specialist for boundary value analysis and specification gap identification) and `gray-escalation-guard` (L4 safety-critical agent preventing Gray-to-Black escalation with override authority to halt any Gray operation). Gray findings seed Red Team adversarial scenarios and inform Blue Team defensive posture. The escalation guard ensures that boundary exploration never crosses into Black Team theoretical threat modeling territory without explicit authorization.

## Key Characteristics

- **Read-Only Exploration**: All operations enforce zero state changes, only observing and cataloging boundary conditions
- **Signal Flow Entry Point**: First team in the Color Team signal cascade, seeding all downstream adversarial and defensive analysis
- **Escalation Guard**: `gray-escalation-guard` (L4 safety-critical) has override authority to halt any Gray operation approaching Black territory
- **Ambiguity Preservation**: Surfaces specification gaps and edge cases without resolving them, per NABLA contradiction preservation axiom

## Related Terms

- [Color Teams](@/glossary/color-teams.md) - Full overview of all 6 adversarial-defensive security teams
- [Red Team](@/glossary/red-team.md) - Consumes Gray boundary seeds for adversarial scenario generation
- [Black Team](@/glossary/black-team.md) - Isolated team whose access Gray's escalation guard protects
- [Blue Team](@/glossary/blue-team.md) - Defensive team informed by Gray boundary discoveries
- [Purple Team](@/glossary/purple-team.md) - Synthesis team incorporating Gray findings into closure analysis
- [NABLA Infinity](@/glossary/nabla-infinity.md) - Epistemic framework governing boundary exploration methodology

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
