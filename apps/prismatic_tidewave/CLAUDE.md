# CLAUDE.md - Prismatic Tidewave

## Overview

`prismatic_tidewave` integrates with the Tidewave debugging and development framework for enhanced Phoenix application development and debugging.

## Purpose

- **Debug Integration** - Enhanced Phoenix debugging
- **Hot Reload** - Code hot reloading support
- **State Inspection** - Runtime state debugging
- **Request Tracing** - HTTP request tracking
- **Development Tools** - Development utilities

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticTidewave` | Main API |
| `PrismaticTidewave.Debug` | Debug utilities |
| `PrismaticTidewave.Trace` | Request tracing |

## Usage

```elixir
# Enable debug mode
PrismaticTidewave.enable_debug()

# Trace a request
PrismaticTidewave.trace_request(conn)

# Inspect state
PrismaticTidewave.inspect_state(pid)
```

## Features

- LiveView debugging
- Phoenix channel inspection
- Ecto query analysis
- Memory profiling

## Dependencies

- `prismatic_core` - Core utilities
- `tidewave` - Tidewave framework

## Configuration

```elixir
config :prismatic_tidewave,
  enabled: Mix.env() == :dev,
  port: 4001
```

## Testing

```bash
cd apps/prismatic_tidewave
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
