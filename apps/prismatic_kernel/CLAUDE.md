# CLAUDE.md - Prismatic Kernel

## Overview

`prismatic_kernel` provides core kernel-level functionality for the Prismatic Platform, including process management, system initialization, and low-level runtime services.

## Purpose

- **Process Management** - Supervisor trees and process lifecycle
- **System Initialization** - Boot sequence and dependency ordering
- **Runtime Services** - Core services required by other apps
- **Resource Management** - Memory, CPU, and I/O coordination
- **Signal Handling** - System signals and graceful shutdown

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticKernel` | Main API |
| `PrismaticKernel.Supervisor` | Root supervisor |
| `PrismaticKernel.Bootstrap` | System initialization |
| `PrismaticKernel.Registry` | Process registry |

## Usage

```elixir
# Check system status
{:ok, status} = PrismaticKernel.status()

# Get registered processes
processes = PrismaticKernel.Registry.list()

# Graceful shutdown
:ok = PrismaticKernel.shutdown(:graceful)
```

## Boot Sequence

1. Start kernel supervisor
2. Initialize registry
3. Bootstrap core services
4. Signal ready to dependent apps

## Dependencies

- `prismatic_core` - Core utilities

## Testing

```bash
cd apps/prismatic_kernel
mix test
```

## Configuration

```elixir
config :prismatic_kernel,
  boot_timeout: 30_000,
  shutdown_timeout: 10_000
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
