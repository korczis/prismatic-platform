+++
title = "Umbrella Application"
weight = 85
[extra]
description = "Elixir project structure that contains multiple OTP applications under a single repository with shared configuration"
category = "architecture"
abbreviation = "Umbrella"
related_terms = ["otp", "beam", "supervisor", "mix", "umbrella-application", "elixir"]
+++

## Definition

An umbrella application is an Elixir project structure that hosts multiple independent OTP applications within a single repository under a shared `apps/` directory. Each child application maintains its own `mix.exs`, dependencies, configuration, and test suite while sharing a common build environment and dependency resolution. The umbrella enforces compile-time dependency boundaries -- an application can only call modules from applications it explicitly declares as dependencies.

## Context in Prismatic

The Prismatic Platform is structured as an umbrella application containing 90 OTP applications. This structure provides microservice-like modularity -- independent compilation, isolated testing, explicit dependency declarations -- without the operational overhead of distributed microservices. All applications share a single BEAM node, communicating through direct function calls and message passing with microsecond latency. Key applications include `prismatic` (core), `prismatic_web` (LiveView), `prismatic_api` (REST), `prismatic_perimeter` (EASM), and `prismatic_agents` (runtime).

## Key Characteristics

- **Monorepo Modularity**: Microservice-like isolation without distributed systems operational overhead
- **Compile-Time Boundaries**: Applications can only access explicitly declared dependency modules
- **Single BEAM Node**: All applications share one VM instance for microsecond inter-app communication
- **Independent Lifecycle**: Each app has its own mix.exs, deps, config, and test suite

## Related Terms

- [OTP](@/glossary/otp.md) - The framework providing application structure and supervision
- [BEAM](@/glossary/beam.md) - The virtual machine hosting all umbrella applications
- [Elixir](@/glossary/elixir.md) - The language providing umbrella project tooling via Mix
- [Supervision Tree](@/glossary/supervision-tree.md) - Per-app process supervision hierarchies
- [Mix Task](@/glossary/mix-task.md) - Build tool managing umbrella project compilation

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
