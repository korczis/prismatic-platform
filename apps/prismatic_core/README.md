# Prismatic Core

> Foundational shared library providing common functionality, schemas, behaviors, and utilities used across all Prismatic applications.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-infrastructure-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_core` serves as the single source of truth for shared abstractions and ensures consistency throughout the Prismatic Platform. It provides:

- **Shared Schemas** - Common data structures for LLM, Storage, and Agent domains
- **Unified Behaviors** - Consistent interfaces for Storage, LLM, and Agent implementations
- **Core Utilities** - UUID generation, logging, configuration, and telemetry helpers
- **Type Definitions** - Comprehensive type system for platform-wide consistency
- **Test Infrastructure** - Shared test patterns and helpers
- **Monte Carlo Engine** - Probabilistic simulations and risk analysis

---

## Quick Start

### UUID Generation

```elixir
# Deterministic UUIDs
uuid = PrismaticCore.Utils.UUID.from_string("identifier")
osint_uuid = PrismaticCore.Utils.UUID.from_osint_path("data/sources/ares.md")
agent_uuid = PrismaticCore.Utils.UUID.from_agent("coordinator", "osint")
```

### Structured Logging

```elixir
# Context-aware logging
PrismaticCore.Utils.Logging.info("Operation completed", %{
  operation: "data_migration",
  duration_ms: 1250,
  records_processed: 1000
})

# Performance measurement
{result, duration} = PrismaticCore.Utils.Logging.measure(fn ->
  expensive_operation()
end, operation: "data_processing")
```

### Configuration Management

```elixir
# Environment-specific configuration
config = PrismaticCore.Utils.Config.get(:my_app, :database, %{
  pool_size: 10,
  timeout: 5000
})
```

### Telemetry Integration

```elixir
# Event emission
PrismaticCore.Utils.Telemetry.emit(
  [:prismatic, :core, :operation, :complete],
  %{duration: 1250, records: 100},
  %{operation_type: "migration", success: true}
)

# Performance spans
{result, measurements} = PrismaticCore.Utils.Telemetry.span(
  [:prismatic, :storage, :query],
  %{adapter: "ets", query_type: "batch"},
  fn -> perform_query() end
)
```

---

## Key Components

### Schemas (`PrismaticCore.Schema`)

**LLM Domain:**
- `PrismaticCore.Schema.LLM.Agent` - LLM agent configurations
- `PrismaticCore.Schema.LLM.Memory` - Memory management
- `PrismaticCore.Schema.LLM.Prompt` - Prompt templates

**Storage Domain:**
- `PrismaticCore.Schema.Storage.Adapter` - Storage adapter configurations

**Agent Domain:**
- `PrismaticCore.Schema.Agent.Registry` - Agent registration
- `PrismaticCore.Schema.Agent.Execution` - Task execution tracking

### Behaviors (`PrismaticCore.Behaviour`)

```elixir
# Storage behavior
@behaviour PrismaticCore.Behaviour.Storage

# LLM behavior
@behaviour PrismaticCore.Behaviour.LLM

# Agent behavior
@behaviour PrismaticCore.Behaviour.Agent
```

### Monte Carlo Engine

```elixir
alias PrismaticCore.MonteCarlo

# Sampling from distributions
MonteCarlo.sample(:normal, mean: 100, std: 15)
MonteCarlo.sample(:beta, alpha: 2, beta: 5)

# Run simulation
{:ok, result} = MonteCarlo.simulate(
  simulation_fn,
  %{initial: 1_000_000, return: 0.08, vol: 0.20},
  iterations: 10_000,
  parallel: true
)

# Risk metrics
var_95 = MonteCarlo.value_at_risk(samples, 0.95)
cvar_95 = MonteCarlo.expected_shortfall(samples, 0.95)
```

---

## Testing

```bash
cd apps/prismatic_core
mix test
mix test --cover
```

---

## Configuration

```elixir
config :prismatic_core,
  environment: Mix.env(),
  telemetry: [enabled: true, detailed: false],
  logging: [level: :info, structured: true]
```

---

## Dependencies

- `ecto_sql` - Database schemas
- `jason` - JSON encoding
- `phoenix_pubsub` - Event broadcasting
- `flow` / `gen_stage` - Streaming

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
