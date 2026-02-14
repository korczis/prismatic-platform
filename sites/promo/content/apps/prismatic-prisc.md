+++
title = "Prismatic PRISC"
weight = 71
[extra]
category = "Core"
files = 18
description = "Platform Runtime Instruction Set Computer for agent execution"
status = "Active"
+++

## Overview

Prismatic PRISC is a core component of the Prismatic Platform's umbrella architecture. The Platform Runtime Instruction Set Computer provides a virtual machine for executing agent instructions, defining a standardized instruction set that agents compile their operations into for portable, auditable execution. As a foundational component, it provides essential building blocks that other applications in the umbrella depend on, following strict [OTP](@/glossary/otp.md) design principles and functional programming patterns.

The application contains 18 source files and integrates with the broader Prismatic ecosystem through OTP [supervision tree](@/glossary/supervision-tree.md)s and well-defined public APIs.

## Key Features

- **Instruction Set**: Defined instruction set for agent operations including data access, computation, communication, and control flow
- **Virtual Machine**: Stack-based virtual machine executing PRISC instructions with deterministic behavior guarantees
- **Instruction Tracing**: Complete instruction-level tracing for debugging, auditing, and performance analysis
- **Sandboxed Execution**: Instruction-level sandboxing preventing unauthorized resource access or side effects

## Architecture

Prismatic PRISC follows the standard Prismatic umbrella app pattern:

| Component | Description |
|-----------|-------------|
| **Supervision Tree** | OTP [supervisor](@/glossary/supervisor.md) managing VM instances, instruction pipelines, and trace collectors |
| **Public API** | Facade module exposing core functionality |
| **Configuration** | Runtime configuration via `config/runtime.exs` |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic Agents](@/glossary/prismatic-agents.md)** | Agent runtime compiling operations to PRISC instructions |
| **Prismatic Core** | Shared types and platform resource access protocols |
| **Prismatic [Telemetry](@/glossary/telemetry.md)** | VM execution [metrics](@/glossary/metrics.md) and instruction-level performance data |

## Related Components

- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer
