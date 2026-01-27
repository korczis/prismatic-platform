# Prismatic IR/PVM Web

> Web interface for the Intermediate Representation (IR) and Prismatic Virtual Machine (PVM) systems.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-beta-yellow.svg)]()
[![Domain](https://img.shields.io/badge/Domain-web-blue.svg)]()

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

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_ir_pvm](../prismatic_ir_pvm/) | Dependency | IR/PVM core |
| [prismatic](../prismatic/) | Dependency | Main application |
| [prismatic_web](../prismatic_web/) | Sibling | Main web interface |

---

## Overview

`prismatic_ir_pvm_web` provides visual debugging, execution monitoring, and IR graph visualization capabilities for the Prismatic Virtual Machine system.

### Key Features

- **IR Visualization** - Interactive graph display of compiled IR
- **PVM Debugging** - Step-through execution with state inspection
- **Execution Monitoring** - Real-time execution metrics and traces
- **Graph Navigation** - Interactive exploration of IR nodes and edges
- **State Inspection** - View PVM stack, registers, and memory

---

## Quick Start

### Access the Interface

Navigate to `/ir-pvm` in the web application.

### Features

1. **Load IR** - Upload or paste IR JSON
2. **Visualize** - See graph representation
3. **Execute** - Run on PVM with tracing
4. **Debug** - Step through execution
5. **Inspect** - View state at each step

---

## Routes

```elixir
live "/ir-pvm", IrPvmLive, :index
live "/ir-pvm/debug/:id", IrPvmLive, :debug
live "/ir-pvm/graph/:id", IrPvmLive, :graph
```

---

## Components

| Component | Purpose |
|-----------|---------|
| `IrPvmLive` | Main LiveView dashboard |
| `GraphComponent` | IR graph visualization |
| `DebuggerComponent` | Step-through debugger UI |
| `MetricsComponent` | Execution metrics display |

---

## Testing

```bash
cd apps/prismatic_ir_pvm_web
mix test
```

---

## Dependencies

- `prismatic_ir_pvm` - IR compilation and PVM execution
- `prismatic` - Main application
- `phoenix` - Web framework
- `phoenix_live_view` - Real-time UI

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
