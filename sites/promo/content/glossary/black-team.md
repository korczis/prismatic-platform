+++
title = "Black Team"
weight = 24
[extra]
description = "Maximum isolation theoretical threat modeling team producing abstract models only"
category = "security"
related_terms = ["color-teams", "gray-team", "red-team"]
+++

## Definition

The Black Team is a Color Team of 2 agents operating under maximum isolation constraints. It performs pure epistemic simulation of worst-case adversarial optimization, producing abstract threat models only. Black Team never produces executable content, has zero network connectivity, and all output is filtered through L1-L4 AbstractionFilter.

## Context

Within the Prismatic Platform, Black Team operates in the most restricted domain. Commanded by `black-theorist-commander` (L3, isolated), with `black-abstraction-enforcer` (L3, safety-critical, isolated) preventing any concrete or executable output. Black Team's abstract threat models inform Red Team scenario generation but are never directly actionable. The Gray Team's Escalation Guard specifically prevents unauthorized Gray-to-Black escalation.

## See Also

- [Color Teams](/glossary/color-teams/) - Full team overview
- [Gray Team](/glossary/gray-team/) - Escalation guard prevents unauthorized access
- [Red Team](/glossary/red-team/) - Consumes abstract threat models
- [NABLA Infinity](/glossary/nabla-infinity/) - Epistemic framework governing abstractions
