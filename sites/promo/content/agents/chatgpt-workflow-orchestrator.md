+++
title = "chatgpt-workflow-orchestrator"
weight = 77
[extra]
domain = "ai-workflow-orchestration"
level = "L3"
description = "Fast consultation for immediate technical questions"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "otp", "genserver", "supervision-tree", "dynamic-supervisor", "message-passing", "no-doubts", "seadf", "telemetry", "mycelial-network"]
domain_normalized = "orchestration"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The ChatGPT Workflow Orchestrator operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the AI Workflow Orchestration domain of the Prismatic Platform. This agent coordinates complex multi-step workflows that involve ChatGPT interactions, managing task sequencing, dependency resolution, and parallel processing to execute AI-augmented operations efficiently. It serves as the workflow execution engine for all ChatGPT-based automation within the platform.

Many platform operations require orchestrated sequences of AI interactions: analyze code, then generate tests, then review the generated tests, then produce documentation. The ChatGPT Workflow Orchestrator manages these multi-step sequences, handling inter-step data flow, error recovery, and partial completion scenarios. Through [GenServer](@/glossary/genserver.md)-based workflow state management and DynamicSupervisor-based step execution, the orchestrator provides fault-tolerant workflow processing that survives individual step failures.

## Operational Domain

The AI Workflow Orchestration domain manages the execution of structured, multi-step operations that leverage external AI capabilities. The Workflow Orchestrator specifically handles workflow definition, step sequencing, parallel execution where dependencies allow, and result aggregation. It integrates with the [SEADF](@/glossary/seadf.md) framework for ecosystem-level workflow coordination and the [mycelial network](@/glossary/mycelial-network.md) for cross-domain workflow communication.

## Key Capabilities

- **Multi-step workflow execution** managing sequences of ChatGPT interactions with data flow between steps, branching logic, and conditional execution paths
- **Dependency resolution** analyzing workflow step dependencies to identify parallelizable operations and optimize total execution time
- **Fault-tolerant processing** implementing retry logic, partial completion recovery, and graceful degradation when individual workflow steps fail
- **Workflow template library** maintaining reusable workflow definitions for common multi-step operations including code review, documentation generation, and strategic analysis
- **Result aggregation** combining outputs from multiple workflow steps into coherent final products with proper provenance tracking for each contributing step

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [chatgpt-integration-commander](@/agents/chatgpt-integration-commander.md) | API Management | Provides ChatGPT API access with [rate limiting](@/glossary/rate-limiting.md) and [circuit breaker](@/glossary/circuit-breaker.md) protection |
| [chatgpt-consultation-coordinator](@/agents/chatgpt-consultation-coordinator.md) | Consultation Steps | Executes individual consultation steps within larger workflow sequences |
| [chatgpt-project-manager](@/agents/chatgpt-project-manager.md) | Project Context | Provides project planning context that informs workflow execution priorities |

## Enforcement

Workflow orchestration operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No workflow is considered complete until all steps produce validated outputs. Partially completed workflows are not silently accepted -- they are either retried or explicitly flagged as incomplete with documented failure reasons. The NABLA [Provenance Mandatory](@/glossary/provenance-mandatory.md) axiom requires every workflow output to carry a complete provenance chain through all contributing steps.
