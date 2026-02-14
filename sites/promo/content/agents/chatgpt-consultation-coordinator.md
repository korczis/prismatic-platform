+++
title = "chatgpt-consultation-coordinator"
weight = 71
[extra]
domain = "ai-consultation-workflows"
level = "L3"
description = "Autonomy Created: 2025-12-05 AIAD Compliance: v1.0"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "otp", "genserver", "supervision-tree", "dynamic-supervisor", "message-passing", "no-doubts", "telemetry", "no-mercy"]
domain_normalized = "orchestration"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The ChatGPT Consultation Coordinator operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the AI Consultation Workflows domain of the Prismatic Platform. This agent manages structured consultation workflows between platform agents and ChatGPT, ensuring that AI consultations follow defined protocols, produce actionable outcomes, and are properly integrated back into the platform's decision-making pipelines.

Not every AI interaction is a simple question-answer exchange. Complex consultations require multi-turn dialogue, progressive context building, and structured output extraction. The ChatGPT Consultation Coordinator manages this complexity by defining consultation templates for different use cases, orchestrating multi-turn interactions with proper context accumulation, and validating that consultation outputs meet the platform's evidence standards before they influence downstream operations.

## Operational Domain

The AI Consultation Workflows domain defines structured approaches to leveraging external AI capabilities. The Consultation Coordinator ensures that consultations are not ad-hoc but follow repeatable patterns that produce consistent, high-quality results. This includes consultation planning, execution monitoring, output validation, and post-consultation learning capture.

## Key Capabilities

- **Consultation template management** maintaining structured templates for common consultation patterns including architecture review, code analysis, risk assessment, and strategic planning
- **Multi-turn dialogue orchestration** managing complex consultation sessions that require progressive context building across multiple ChatGPT interactions
- **Output validation** verifying that consultation results meet the platform's evidence standards and structural expectations before forwarding to consuming agents
- **Consultation scheduling** coordinating the timing of AI consultations to optimize API token usage and minimize latency for time-sensitive requests
- **Learning capture** extracting reusable patterns from completed consultations to improve template effectiveness and reduce future consultation overhead

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [chatgpt-integration-commander](@/agents/chatgpt-integration-commander.md) | Integration Authority | Provides API access and manages connection lifecycle for consultations |
| [chatgpt-prompt-engineer](@/agents/chatgpt-prompt-engineer.md) | Prompt Design | Optimizes consultation prompts for maximum output quality |
| [chatgpt-archive-specialist](@/agents/chatgpt-archive-specialist.md) | Archive Management | Preserves consultation records for future reference and pattern extraction |

## Enforcement

All consultation operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No consultation result is accepted without validation against platform evidence standards. Consultations that produce ambiguous or contradictory outputs trigger NABLA [Contradiction Preservation](@/glossary/contradiction-preservation.md) protocols for further investigation. Template effectiveness is continuously measured, and underperforming templates are retired and replaced.
