+++
title = "Prismatic"
weight = 23
[extra]
category = "Core"
files = 1640
description = "Main platform application with OSINT, investigations, agents, and coordination"
status = "Active"
+++

## Overview

Prismatic is the core component of the Prismatic Platform's [umbrella](@/glossary/umbrella-application.md) architecture. As the main application with 1,640 source files, it serves as the central coordination hub for [OSINT](@/glossary/osint.md) operations, investigation workflows, [agent](@/glossary/agent.md) orchestration, and cross-domain [intelligence fusion](@/glossary/intelligence-fusion.md). Every other application in the 99-app umbrella either depends on Prismatic for foundational services or coordinates through its public API.

The application embodies the platform's core philosophy: [OTP](@/glossary/otp.md)-first design with stateful processes, [supervision trees](@/glossary/supervision-tree.md) for fault tolerance, and pure functions at the computational boundaries. It houses the primary Mix tasks that drive platform operations, the facade modules that external applications consume, and the coordination logic that ties the entire ecosystem together.

## Core Responsibilities

### OSINT Coordination

Prismatic orchestrates open-source intelligence operations across 250+ providers with priority scheduling, deduplication, and result aggregation:

| Component | Purpose | Implementation |
|-----------|---------|---------------|
| **Provider Registry** | Catalog of all OSINT sources | [ETS](@/glossary/ets.md)-backed with hot reload |
| **Priority Scheduler** | Query prioritization and rate management | [GenServer](@/glossary/behaviour.md) with configurable policies |
| **Deduplication Engine** | Prevents redundant queries across providers | Content-hash based with TTL |
| **Result Aggregator** | Merges results from parallel provider queries | [NABLA](@/glossary/nabla-infinity.md)-compliant confidence fusion |
| **[Rate Limiter](@/glossary/rate-limiting.md)** | Per-provider request throttling | Token bucket with burst allowance |

```elixir
# OSINT coordination through Prismatic facade
{:ok, results} = Prismatic.investigate("example.com", [
  providers: [:shodan, :censys, :certificate_transparency],
  depth: 3,
  parallel: true,
  timeout: 30_000
])
```

### Investigation Workflows

End-to-end investigation lifecycle management from initial lead through evidence collection to final reporting:

```
Lead --> Triage --> Collection --> Analysis --> Correlation --> Report --> Archive
  |         |           |            |              |             |          |
Target   Priority   Multi-source  Pattern      Cross-domain  Structured  Long-term
Input    + Scope    OSINT Queries  Matching     Entity Links  Output      Storage
```

| Workflow Phase | Prismatic Module | Output |
|---------------|-----------------|--------|
| **Lead Triage** | `Prismatic.Investigations.Triage` | Prioritized investigation plan |
| **Collection** | `Prismatic.OSINT.Coordinator` | Raw intelligence from providers |
| **Analysis** | `Prismatic.Analysis.Engine` | Pattern matches and anomalies |
| **Correlation** | `Prismatic.Correlation.CrossDomain` | Linked entity profiles |
| **Reporting** | `Prismatic.Reports.Generator` | Structured intelligence reports |

### Agent Orchestration

Multi-agent task coordination with dependency resolution, parallel execution, and result aggregation:

| Orchestration Feature | Description | Scale |
|----------------------|-------------|-------|
| **Task Decomposition** | Complex objectives split into agent-sized tasks | Unlimited depth |
| **Dependency Resolution** | DAG-based task ordering with cycle detection | Cross-domain |
| **Parallel Dispatch** | Concurrent [Task](@/glossary/task-module.md) execution with timeouts | Limited by system resources |
| **Result Aggregation** | Typed result merging with conflict resolution | [NABLA](@/glossary/nabla-infinity.md)-compliant |
| **Failure Recovery** | Retry, fallback, and graceful degradation | Per-task configurable |

### Cross-Domain Fusion

Intelligence fusion engine combining data from network, financial, legal, and social domains into unified intelligence products:

| Source Domain | Prismatic Adapter | Data Types |
|--------------|-------------------|------------|
| **Network** | `Prismatic.OSINT.Network` | DNS, certificates, ports, cloud infrastructure |
| **Financial** | `Prismatic.OSINT.Financial` | AML, sanctions, crypto, transactions |
| **Legal** | `Prismatic.OSINT.Legal` | Court records, registries, compliance |
| **Social** | `Prismatic.OSINT.Social` | Profiles, mentions, reputation |
| **Security** | `Prismatic.OSINT.Security` | Vulnerabilities, exposures, threats |

## Facade Modules

Prismatic exposes its functionality through well-defined facade modules that serve as the public API:

| Facade | Purpose | Consumer Applications |
|--------|---------|---------------------|
| **`Prismatic`** | Top-level coordination and investigation | All umbrella apps |
| **`Prismatic.OSINT`** | OSINT provider orchestration | Intelligence apps |
| **`Prismatic.Agents`** | Agent discovery and dispatch | [Prismatic Agents](@/apps/prismatic-agents.md) |
| **`Prismatic.Quality`** | Quality scoring and gate checking | Quality infrastructure |
| **`Prismatic.Config`** | Platform configuration access | All umbrella apps |

The [Prismatic API](@/apps/prismatic-api.md) auto-discovers these facade modules at boot time using [Elixir](@/glossary/elixir.md) introspection (`Code.fetch_docs/1`, `Module.__info__/1`) and exposes them as REST endpoints.

## Mix Tasks

Prismatic houses the majority of platform Mix tasks that drive development and operations:

| Task Category | Examples | Purpose |
|--------------|---------|---------|
| **Quality** | `mix quality.gates`, `mix quality.enforce_standard` | Quality enforcement |
| **Evolution** | `mix autoheal.baseline`, `mix autoevolve.mega` | Autonomous evolution |
| **OSINT** | `mix osint.query`, `mix osint.investigate` | Intelligence operations |
| **Git Trees** | `mix git_trees`, `mix git_trees find` | Codebase exploration |
| **Promo** | `mix promo.enhance` | Promo site management |
| **Infrastructure** | `mix supervisor`, `mix supervisor.discover` | Platform infrastructure |

## Architecture

| Component | Description |
|-----------|-------------|
| **[Supervision Tree](@/glossary/supervision-tree.md)** | OTP [supervisor](@/glossary/supervisor.md) managing investigation workers, OSINT coordinators, and agent dispatchers |
| **Public API** | Facade modules exposing core functionality with [typespec](@/glossary/typespec.md) contracts |
| **Configuration** | Runtime configuration via `config/runtime.exs` with environment-specific overrides |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) and contract tests |
| **Quality DNA** | `.claude/quality-dna/current-state.json` for cross-session quality tracking |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** | Data persistence through the unified storage adapter layer |
| **[Prismatic Agents](@/apps/prismatic-agents.md)** | Agent runtime for autonomous task execution |
| **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** | OSINT provider framework for intelligence gathering |
| **[Prismatic Nabla](@/apps/prismatic-nabla.md)** | Epistemic framework for confidence-scored intelligence |
| **[Prismatic API](@/apps/prismatic-api.md)** | REST gateway that auto-discovers Prismatic facade modules |
| **[Prismatic Web](@/apps/prismatic-web.md)** | [LiveView](@/glossary/liveview.md) dashboards for platform operations |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards and user interface
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md) with auto-discovery
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
- [Prismatic Claude](@/apps/prismatic-claude.md) - Claude AI session management
- [Prismatic Safety](@/apps/prismatic-safety.md) - Quality floor guardian and autoheal

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures the core application follows OTP-first design with proper supervision topology
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews cross-domain coordination architecture and facade module design
- [Consolidation Architect](@/agents/consolidation-architect.md) -- Data deduplication and entity resolution across OSINT provider results
- [GitLab Strategic Coordinator](@/agents/gitlab-strategic-coordinator.md) -- Strategic coordination of development efforts across the core application

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-domain intelligence fusion engine combining network, financial, legal, and social data
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Confidence-scored result aggregation compliant with epistemic axioms
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Autoheal and autoevolve cycles maintaining platform health
