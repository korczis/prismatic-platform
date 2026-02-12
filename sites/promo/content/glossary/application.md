+++
title = "Application"
weight = 14
[extra]
category = "technology"
description = "OTP packaging unit with supervised process trees and lifecycle management"
related_terms = ["otp", "supervision-tree", "umbrella-application", "mix", "supervisor", "beam"]
+++

## Definition

An OTP Application is the fundamental packaging and lifecycle unit in the Erlang/OTP ecosystem. Each application defines a supervision tree of processes, configuration, and dependencies that start and stop as a unit. Applications declare their dependencies explicitly, ensuring correct boot order. The Application behaviour's `start/2` callback initializes the top-level supervisor, while `stop/1` handles graceful shutdown. In Elixir, applications are defined in `mix.exs` and managed by the Mix build tool.

## Context in Prismatic

The Prismatic Platform is structured as an umbrella containing 89 OTP applications under the `apps/` directory. Each application (prismatic_web, prismatic_storage_core, prismatic_agents, prismatic_perimeter, prismatic_api, etc.) has its own supervision tree, configuration, and dependency declarations. The PrismaticSupervisor application orchestrates dependency-aware startup across all 89 apps using AutoDiscovery to scan, classify, and build the dependency graph. This architecture ensures each domain starts in the correct order with isolated failure domains.

## Key Characteristics

- **Lifecycle Management**: `start/2` and `stop/1` callbacks control application initialization and shutdown
- **Dependency Declaration**: Explicit dependency lists ensure correct startup ordering across the umbrella
- **Supervision Root**: Each application hosts a top-level supervisor managing all child processes
- **Configuration Isolation**: Per-application config in `config/` enables independent tuning of each component

## Related Terms

- [OTP](@/glossary/otp.md) - Framework defining the Application behaviour and lifecycle
- [Supervision Tree](@/glossary/supervision-tree.md) - Process hierarchy rooted in each application
- [Umbrella Application](@/glossary/umbrella-application.md) - Multi-app project structure hosting 89 applications
- [Mix](@/glossary/mix.md) - Build tool managing application compilation and dependencies
- [Supervisor](@/glossary/supervisor.md) - Top-level process tree root within each application

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
