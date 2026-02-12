+++
title = "Umbrella Application"
weight = 6
[extra]
description = "Elixir/OTP project structure with 90 interconnected apps under a single repository"
category = "architecture"
related_terms = ["otp", "supervision-tree", "adapter-pattern", "umbrella", "hex", "mix", "openapi-spec", "phoenix-liveview"]
+++

## Definition

An Umbrella Application is an Elixir/OTP project structure that houses multiple interconnected applications within a single repository. Each application maintains its own supervision tree, dependencies, and configuration while sharing a common build system and deployment pipeline. This enables modular architecture with clear boundaries between domains while avoiding the operational complexity of distributed microservices.

## Context in Prismatic

The Prismatic Platform uses an umbrella structure containing 90 applications, from core storage (`prismatic_storage_core`) to domain-specific systems (`prismatic_perimeter`, `prismatic_agents`). Each app is independently compilable and testable, while the umbrella coordinates cross-app dependencies. This structure supports the platform's 6,652 Elixir source files and enables teams of agents to work on isolated domains without conflicts.

## Key Characteristics

- **90 Applications**: Independent apps from core storage to domain-specific systems under one repository
- **Explicit Dependencies**: Compile-time dependency boundaries prevent unauthorized cross-app coupling
- **Independent Testing**: Each application has its own test suite runnable in isolation
- **Shared Deployment**: All applications share a single BEAM node for microsecond inter-app communication

## Related Terms

- [OTP](@/glossary/otp.md) - The application framework underlying the umbrella structure
- [Supervision Tree](@/glossary/supervision-tree.md) - Per-app process management hierarchies
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Cross-app storage abstraction layer
- [Phoenix LiveView](@/glossary/phoenix-liveview.md) - Web framework application within the umbrella
- [Elixir](@/glossary/elixir.md) - The language providing umbrella project tooling

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
