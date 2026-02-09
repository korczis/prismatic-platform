+++
title = "Umbrella Application"
weight = 85
[extra]
description = "Elixir project structure that contains multiple OTP applications under a single repository with shared configuration"
category = "architecture"
abbreviation = "Umbrella"
related_terms = ["otp", "beam", "supervisor", "mix", "umbrella-application"]
+++

## Definition

An umbrella application is an Elixir project structure that hosts multiple independent OTP applications within a single repository under a shared `apps/` directory. Each child application maintains its own `mix.exs`, dependencies, configuration, and test suite while sharing a common build environment and dependency resolution. The umbrella enforces compile-time dependency boundaries -- an application can only call modules from applications it explicitly declares as dependencies.

## Context

The Prismatic Platform is structured as an umbrella application containing 93 OTP applications. This structure provides microservice-like modularity -- independent compilation, isolated testing, explicit dependency declarations -- without the operational overhead of distributed microservices. All applications share a single BEAM node, communicating through direct function calls and message passing with microsecond latency. Key applications include `prismatic` (core business logic), `prismatic_web` (LiveView dashboards), `prismatic_api` (REST gateway), `prismatic_perimeter` (EASM), and `prismatic_agents` (agent runtime).

## See Also

- [OTP](/glossary/otp/) - The framework that provides application structure and supervision
- [BEAM](/glossary/beam/) - The virtual machine hosting all umbrella applications
- [Mix](/glossary/mix/) - The build tool that manages umbrella project compilation
- [Supervisor](/glossary/supervisor/) - Process supervision within each application
