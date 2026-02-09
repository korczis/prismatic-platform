+++
title = "Umbrella Application"
weight = 6
[extra]
description = "Elixir/OTP project structure with 90 interconnected apps under a single repository"
category = "architecture"
related_terms = ["otp", "supervision-tree", "adapter-pattern", "umbrella", "hex", "mix", "openapi-spec", "phoenix-liveview"]
+++

## Definition

An Umbrella Application is an Elixir/OTP project structure that houses multiple interconnected applications within a single repository. Each application maintains its own supervision tree, dependencies, and configuration while sharing a common build system and deployment pipeline. This enables modular architecture with clear boundaries between domains.

## Context

The Prismatic Platform uses an umbrella structure containing 90 applications, from core storage (`prismatic_storage_core`) to domain-specific systems (`prismatic_perimeter`, `prismatic_agents`). Each app is independently compilable and testable, while the umbrella coordinates cross-app dependencies. This structure supports the platform's 6,652 Elixir source files and enables teams of agents to work on isolated domains without conflicts.

## See Also

- [OTP](/glossary/otp/) - The application framework underlying the umbrella
- [Supervision Tree](/glossary/supervision-tree/) - Per-app process management
- [Adapter Pattern](/glossary/adapter-pattern/) - Cross-app storage abstraction
- [Phoenix LiveView](/glossary/phoenix-liveview/) - Web framework within the umbrella
