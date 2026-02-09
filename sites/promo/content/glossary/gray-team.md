+++
title = "Gray Team"
weight = 22
[extra]
description = "Boundary exploration team for specification gaps, edge cases, and affordance drift"
category = "security"
related_terms = ["color-teams", "red-team", "nabla-infinity", "black-team"]
+++

## Definition

The Gray Team is a Color Team of 3 agents that performs read-only exploration of specification gaps, edge cases, and affordance drift. It surfaces ambiguity without resolving it, feeding boundary seeds into the Red Team pipeline. All Gray operations enforce zero state changes to the systems under analysis.

## Context

Within the Prismatic Platform, Gray Team operates at the earliest stage of the Color Team signal flow. Commanded by `gray-explorer-commander` (L3), it includes `gray-edge-finder` (L4 boundary value analysis and specification gap identification) and `gray-escalation-guard` (L4 safety-critical agent preventing Gray-to-Black escalation with override authority to halt any Gray operation). Gray findings seed Red Team adversarial scenarios and inform Blue Team defensive posture.

## See Also

- [Color Teams](/glossary/color-teams/) - Full team overview
- [Red Team](/glossary/red-team/) - Consumes Gray boundary seeds
- [Black Team](/glossary/black-team/) - Escalation target prevented by Gray Escalation Guard
- [NABLA Infinity](/glossary/nabla-infinity/) - Epistemic framework governing exploration
