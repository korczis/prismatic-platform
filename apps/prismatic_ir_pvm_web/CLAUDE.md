# CLAUDE.md - Prismatic IR/PVM Web Interface

## Overview

`prismatic_ir_pvm_web` provides the web interface for the Intermediate Representation (IR) and Prismatic Virtual Machine (PVM) systems, enabling visual debugging, execution monitoring, and IR graph visualization.

## Purpose

- **IR Visualization** - Interactive graph display of compiled IR
- **PVM Debugging** - Step-through execution with state inspection
- **Execution Monitoring** - Real-time execution metrics and traces
- **Graph Navigation** - Interactive exploration of IR nodes and edges
- **State Inspection** - View PVM stack, registers, and memory

## Key Components

| Component | Purpose |
|-----------|---------|
| `IrPvmLive` | LiveView for IR/PVM dashboard |
| `GraphComponent` | IR graph visualization |
| `DebuggerComponent` | Step-through debugger UI |
| `MetricsComponent` | Execution metrics display |

## Usage

Access the IR/PVM interface at `/ir-pvm` in the web application.

### Features

1. **Load IR** - Upload or paste IR JSON
2. **Visualize** - See graph representation
3. **Execute** - Run on PVM with tracing
4. **Debug** - Step through execution
5. **Inspect** - View state at each step

## Dependencies

- `prismatic_web` - Phoenix web framework
- `prismatic_ir` - IR compilation
- `prismatic_pvm` - Virtual machine
- `phoenix_live_view` - Real-time UI

## Routes

```elixir
live "/ir-pvm", IrPvmLive, :index
live "/ir-pvm/debug/:id", IrPvmLive, :debug
live "/ir-pvm/graph/:id", IrPvmLive, :graph
```

## Testing

```bash
cd apps/prismatic_ir_pvm_web
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
