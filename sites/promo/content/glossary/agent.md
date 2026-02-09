+++
title = "Agent"
weight = 10
[extra]
category = "architecture"
description = "Autonomous software entity within the AIAD ecosystem that performs specialized tasks with defined authority levels and doctrine compliance."
related_terms = ["aiad", "otp", "supervision-tree", "trinity-gate", "registry-otp"]
+++

## Definition

An Agent in the Prismatic Platform is an autonomous software entity defined by the AIAD (AI Agent Definition) standard. Each agent has a specific classification level (L1-L5), domain specialization, and set of capabilities. Agents operate within strict doctrine boundaries, particularly NO MERCY NO DOUBTS, and must pass Trinity Gate validation for all outputs.

The platform currently deploys 434 agents (including runtime-generated ones) across 14 specialized domains, from quality enforcement to security operations to epistemic reasoning.

## Context in Prismatic

Agents are the primary execution units of the platform. Every significant operation -- code analysis, security scanning, quality enforcement, evolution tracking -- is performed by one or more agents coordinated through the AIAD framework. Agents communicate via message passing and are supervised by OTP supervision trees, ensuring fault tolerance and automatic recovery.

## Key Characteristics

- **Authority Levels**: L1 (Tactical) through L5 (Supreme) define operational scope
- **Doctrine Compliance**: All agents enforce NO MERCY NO DOUBTS principles
- **AIAD Specification**: Defined in `.agent.md` files with standardized metadata
- **Supervised Execution**: Every agent runs under OTP supervision for fault tolerance

## Related Terms

- [AIAD](@/glossary/aiad.md) - Standard defining agent specifications
- [OTP](@/glossary/otp.md) - Framework providing agent supervision
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchy managing agent processes
- [Trinity Gate](@/glossary/trinity-gate.md) - Verification system for agent outputs

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
