+++
title = "Sidecar Pattern"
weight = 52
[extra]
category = "architecture"
description = "Auxiliary process co-deployed alongside a primary service for cross-cutting concerns"
related_terms = ["docker", "microservices", "observability", "telemetry", "supervision-tree", "process-isolation"]
+++

## Definition

The Sidecar pattern deploys an auxiliary process alongside a primary application process to handle cross-cutting concerns such as logging, monitoring, configuration, networking, or security. The sidecar shares the same lifecycle and network namespace as its parent, providing functionality without modifying the primary application's code. In container orchestration, sidecars run as secondary containers in the same pod. In BEAM systems, the pattern maps naturally to co-supervised processes within the same supervision tree.

## Context in Prismatic

The Prismatic Platform implements the Sidecar pattern through OTP supervision trees rather than container-level sidecars. Each of the 89 umbrella applications can have co-supervised telemetry reporters, health check processes, and quality monitoring sidecars within their supervision hierarchies. The Quality Floor Guardian operates as a platform-wide sidecar monitoring quality metrics alongside all application processes. In Docker deployment, the Ollama AI runtime runs as a sidecar service alongside the main Prismatic release container, sharing the same network for low-latency inference calls.

## Key Characteristics

- **Lifecycle Coupling**: Sidecar starts and stops with its primary process, sharing operational lifetime
- **Transparent Enhancement**: Adds capabilities without modifying primary application code
- **Language Agnostic**: Sidecar can be implemented in any language, communicating via shared interfaces
- **OTP Native**: BEAM supervision trees naturally model sidecar patterns through co-supervised processes

## Related Terms

- [Docker](@/glossary/docker.md) - Container runtime where sidecars run as secondary containers
- [Supervision Tree](@/glossary/supervision-tree.md) - OTP hierarchy naturally modeling sidecar process relationships
- [Observability](@/glossary/observability.md) - Cross-cutting concern commonly delegated to sidecar processes
- [Telemetry](@/glossary/telemetry.md) - Metrics collection often implemented as a sidecar component
- [Process Isolation](@/glossary/process-isolation.md) - BEAM isolation ensuring sidecar failures don't crash primary processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
