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

Prismatic is the core component of the Prismatic Platform's umbrella architecture. As the main application with 1,640 source files, it serves as the central coordination hub for [OSINT](@/glossary/osint.md) operations, investigation workflows, agent orchestration, and cross-domain [intelligence fusion](@/glossary/intelligence-fusion.md). As a foundational component, it provides essential building blocks that other applications in the umbrella depend on, following strict [OTP](@/glossary/otp.md) design principles and functional programming patterns.

The application contains 1640 source files and integrates with the broader Prismatic ecosystem through OTP [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **OSINT Coordination**: Central orchestration of open-source intelligence operations across 250+ providers with priority scheduling and deduplication
- **Investigation Workflows**: End-to-end investigation lifecycle management from initial lead through evidence collection to final reporting
- **Agent Orchestration**: Multi-agent task coordination with dependency resolution, parallel execution, and result aggregation
- **Cross-Domain Fusion**: Intelligence fusion engine combining data from network, financial, legal, and social domains into unified intelligence products

## Architecture

Prismatic follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing investigation workers, OSINT coordinators, and agent dispatchers |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic Storage](@/glossary/prismatic-storage.md)** | Data persistence through the unified storage adapter layer |
| **[Prismatic Agents](@/glossary/prismatic-agents.md)** | Agent runtime for autonomous task execution |
| **Prismatic OSINT Core** | OSINT provider framework for intelligence gathering |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
