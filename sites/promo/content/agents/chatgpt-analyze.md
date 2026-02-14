+++
title = "chatgpt-analyze"
weight = 68
[extra]
domain = "code-analysis-architecture"
level = "L4"
description = "Level: Strategic Autonomy Created: 2025-12-21 AIAD Compliance**: v2.0.0"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ecto", "phoenix", "liveview", "aiad", "ets", "hot-code-reload"]
domain_normalized = "development"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The ChatGPT Analyze agent is an L4 domain specialist operating within the Code Analysis and Architecture domain of the Prismatic Platform. This agent bridges the Prismatic ecosystem with external large language model capabilities, specifically leveraging ChatGPT for deep code analysis, architectural pattern recognition, and system design review. It serves as a specialized interface that translates platform-internal code structures into prompts optimized for external AI analysis, then validates and integrates the resulting insights back into the platform's knowledge base.

The agent was designed to augment the platform's native static analysis capabilities with the broader pattern recognition strengths of general-purpose language models. While Prismatic's internal tools excel at [Elixir](@/glossary/elixir.md)-specific analysis ([Credo](@/glossary/credo.md), [Dialyzer](@/glossary/dialyzer.md), custom [quality gates](@/glossary/quality-gates.md)), the ChatGPT Analyze agent brings cross-language architectural awareness, enabling it to identify design patterns, anti-patterns, and optimization opportunities that draw from the entire software engineering knowledge base rather than being limited to Elixir conventions.

## Operational Domain

The agent operates in the analysis layer between raw source code and architectural decision-making. It processes code submissions through a structured analysis pipeline that extracts relevant context, formulates targeted analysis queries, and synthesizes results into actionable recommendations. All external API interactions are sandboxed with [rate limiting](@/glossary/rate-limiting.md), response validation, and [confidence scoring](@/glossary/confidence-scoring.md) to ensure that external analysis results meet the platform's evidence standards.

## Key Capabilities

- **Architectural pattern recognition** identifying design patterns, anti-patterns, and structural issues across the [umbrella application](@/glossary/umbrella-application.md) ecosystem through cross-language AI analysis
- **System design review** evaluating scalability characteristics, performance bottlenecks, and [fault tolerance](@/glossary/fault-tolerance.md) properties of proposed architectural changes before implementation
- **Technology stack evaluation** providing trade-off analysis and evidence-based recommendations for library selection, framework adoption, and infrastructure decisions
- **Code complexity analysis** measuring cyclomatic complexity, coupling [metrics](@/glossary/metrics.md), and cohesion indicators to identify modules that would benefit from refactoring or consolidation
- **Cross-language insight synthesis** translating proven patterns from other language ecosystems into Elixir-idiomatic implementations that leverage [OTP](@/glossary/otp.md) strengths

## Authority Level

**L4** - Domain Specialist - Focused code analysis expertise with authority to flag architectural concerns and recommend design improvements, escalating to L3 agents for enforcement.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [architecture-review-specialist](@/agents/architecture-review-specialist.md) | Receives architectural analysis results for review decisions | Architecture |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Collaborates on code quality assessment combining AI and rule-based analysis | Development |
| [chatgpt-bridge-commander](@/agents/chatgpt-bridge-commander.md) | Coordinates external API access and manages ChatGPT integration protocols | Integration |

## Enforcement

The ChatGPT Analyze agent operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. All external analysis results are validated against platform evidence standards before acceptance. No unverified recommendation propagates into the codebase. External insights that contradict internal static analysis findings trigger [contradiction preservation](@/glossary/contradiction-preservation.md) protocols for further investigation.
