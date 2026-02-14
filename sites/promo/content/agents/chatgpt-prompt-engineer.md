+++
title = "chatgpt-prompt-engineer"
weight = 75
[extra]
domain = "llm-operations"
level = "L3"
description = "5 Core Lean4 theorems guaranteeing safe evolution"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "ollama", "otp", "genserver", "nabla-infinity", "circuit-breaker", "no-doubts", "telemetry", "no-mercy", "lean4"]
domain_normalized = "llm"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The ChatGPT Prompt Engineer operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the LLM Operations domain of the Prismatic Platform. This agent designs, optimizes, and maintains prompt templates used across all ChatGPT interactions within the platform. By treating [prompt engineering](@/glossary/prompt-engineering.md) as a systematic discipline rather than ad-hoc experimentation, the agent ensures that every ChatGPT interaction extracts maximum value per token spent.

Prompt quality directly determines the quality of AI-generated outputs. The ChatGPT Prompt Engineer maintains a library of tested, versioned prompt templates optimized for specific use cases: code analysis, architectural review, [intelligence synthesis](@/capabilities/intelligence-synthesis.md), compliance assessment, and strategic planning. Each template is evaluated through A/B testing against quality [metrics](@/glossary/metrics.md), and high-performing templates are promoted while underperforming ones are evolved or retired.

## Operational Domain

The LLM Operations domain manages all aspects of large language model integration, from connection management through prompt optimization to output validation. The Prompt Engineer focuses specifically on the prompt design layer, ensuring that the platform communicates with external AI models using optimized, context-rich prompts that produce structured, actionable outputs.

## Key Capabilities

- **Template library management** maintaining versioned, categorized prompt templates for all ChatGPT use cases across the platform with documented performance metrics
- **A/B testing framework** systematically comparing prompt variants to identify which formulations produce higher-quality, more structured, and more actionable outputs
- **Context window optimization** designing prompts that maximize information density within token limits, ensuring critical context is included without exceeding budget constraints
- **Multi-provider adaptation** adapting prompt templates for different LLM providers (ChatGPT, [Ollama](@/glossary/ollama.md) local models, OpenRouter) while maintaining consistent output quality
- **Output structure enforcement** designing prompts that elicit structured responses (JSON, tables, categorized lists) suitable for automated down[stream processing](@/glossary/stream-processing.md)
- **Prompt evolution** applying genetic algorithm principles to evolve prompt templates over time, selecting for quality and retiring underperformers

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [chatgpt-bridge-commander](@/agents/chatgpt-bridge-commander.md) | Bridge Operations | Provides API-level feedback on prompt performance and token consumption |
| [chatgpt-context-manager](@/agents/chatgpt-context-manager.md) | Context Optimization | Coordinates context inclusion strategy with prompt design |
| [chatgpt-integration-commander](@/agents/chatgpt-integration-commander.md) | Integration Authority | Provides model capability information that informs prompt design decisions |

## Enforcement

Prompt engineering operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No prompt template is deployed to production without measured quality metrics from testing. Prompts that consistently produce low-quality or unstructured outputs are immediately retired. The NABLA Evidence axioms require all prompt performance claims to be backed by quantitative A/B test results rather than subjective assessment.
