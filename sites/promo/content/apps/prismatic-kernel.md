+++
title = "Prismatic Kernel"
weight = 4
[extra]
icon = "bolt"
color = "red"
description = "Platform kernel managing process supervision, lifecycle, and system coordination"
category = "Foundation"
files = "200"
status = "Production"
+++

## Overview

Prismatic Kernel is the platform's foundational process management layer. It orchestrates application startup across the entire umbrella, manages [supervision trees](@/glossary/supervision-tree.md), coordinates inter-application communication, and provides system-level services including health aggregation, resource monitoring, and graceful shutdown coordination. The Kernel ensures all 90+ applications start in the correct dependency order and maintain operational health throughout their lifecycle.

As the lowest layer of the platform stack, the Kernel embodies [OTP](@/glossary/otp.md) design principles at every level. Each stateful concern runs in its own supervised process, inter-application messaging flows through [PubSub](@/glossary/pubsub.md) channels rather than direct function calls, and failure isolation is guaranteed through supervision boundaries. The Kernel does not contain business logic -- it provides the infrastructure on which all business logic runs.

The application [registry](@/glossary/registry-otp.md) tracks the health status of every running application, enabling platform-wide health queries that aggregate individual application states into a unified status. When an application enters a degraded state, the Kernel can trigger remediation actions including restart sequences, resource reallocation, or alert escalation to operators.

## Architecture

```
Prismatic Kernel
├── SupervisorTree     # Top-level application supervision
│   ├── AppSupervisor  # Per-application supervisor management
│   └── ServiceSupervisor  # Shared service supervision
├── AppRegistry        # Application discovery, registration, health
├── MessageRouter      # Inter-app PubSub and request-reply
├── ResourceManager    # Memory, CPU, process count monitoring
└── LifecycleManager   # Startup sequencing, shutdown drain, hot-reload
```

The Kernel starts first during platform boot and orchestrates the startup of all dependent applications through a topologically-sorted dependency graph. Each application's health is verified after startup before dependent applications are allowed to proceed, preventing cascading failures from partially-initialized dependencies.

## Key Features

### Supervision Management
- Application dependency graph resolution with cycle detection
- Ordered startup with post-boot health verification gates
- Graceful shutdown with configurable drain timeouts per application
- Automatic restart with exponential backoff and failure budgets

### Inter-App Communication
- PubSub message routing between applications with topic filtering
- Request-reply patterns with configurable timeouts and fallbacks
- Event broadcasting for system-wide notifications and alerts
- [Circuit breaker](@/glossary/circuit-breaker.md) protection for inter-app calls to failing services

### System Services
- Platform-wide health aggregation across all running applications
- Resource utilization monitoring (memory, CPU, process count, message queues)
- Process registry and service discovery for dynamic service location
- Configuration hot-reloading without application restart

## Usage

```elixir
# Check platform-wide health status
{:ok, health} = PrismaticKernel.health()
# => %{status: :healthy, apps: 90, processes: 12_450, uptime: "14d 3h"}

# Send inter-app message via PubSub
PrismaticKernel.cast(:prismatic_perimeter, {:scan_complete, results})

# Request-reply with timeout
{:ok, response} = PrismaticKernel.call(:prismatic_api, {:get_endpoints}, timeout: 5_000)

# Register a named service for discovery
PrismaticKernel.register(:security_rating_engine, self())

# Query application status
{:ok, status} = PrismaticKernel.app_status(:prismatic_api)
# => %{status: :running, uptime: "14d 3h", memory: "124 MB", processes: 47}

# Trigger graceful shutdown with drain
:ok = PrismaticKernel.shutdown(:prismatic_crawler, drain_timeout: 30_000)
```

## Integration Points

- **Every platform application** -- All 90+ apps depend on Kernel for supervision and lifecycle
- **[Prismatic Telemetry](@/apps/prismatic-telemetry.md)** -- System [metrics](@/glossary/metrics.md) emitted through telemetry events
- **[Prismatic Safety](@/apps/prismatic-safety.md)** -- Safety constraints on restart and shutdown operations
- **[Prismatic Core](@/apps/prismatic-core.md)** -- Higher-level platform coordination built on Kernel primitives

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Storage infrastructure managed through Kernel supervision
- [Prismatic Agents](@/apps/prismatic-agents.md) -- Agent processes supervised by Kernel infrastructure
- [Prismatic Resilience](@/apps/prismatic-resilience.md) -- Resilience patterns (circuit breakers, bulkheads) coordinated with Kernel

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures Kernel supervision trees follow OTP best practices
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews platform-wide process topology and dependency graphs
- [Deployment Commander](@/agents/deployment-commander-agent.md) -- Coordinates deployment sequences aligned with Kernel startup ordering

## Related Capabilities

- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Kernel-driven automatic restart and recovery for failed applications
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- System-level metrics emitted through Kernel health aggregation
- [Quality Gates](@/capabilities/quality-gates.md) -- Startup health verification gates enforced by Kernel before dependent boot
