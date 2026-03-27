# CLAUDE.md - Prismatic Doctrine

**Version**: 1.0.0
**Last Updated**: 2026-03-25
**App Statistics**: 2 modules | ~120 LOC | 6 tests | Compile-Time Enforcement

---

## Overview

`prismatic_doctrine` provides compile-time doctrine compliance enforcement via Elixir macros. It validates module compliance with Prismatic Platform doctrines at compile time using `@after_compile` callbacks.

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDoctrine` | `use` macro with pillar configuration |
| `PrismaticDoctrine.Compiler` | `@after_compile` validation logic |

## Usage

```elixir
defmodule MyApp.Feature do
  use PrismaticDoctrine, pillars: [:docs]

  @moduledoc "My feature."

  @doc "Does something."
  @spec do_it(term()) :: :ok
  def do_it(_x), do: :ok
end
```

## Pillars

- **:docs** - Validates @moduledoc, @doc on public functions (skips OTP callbacks)
- **:zero** - Runtime error patterns (AST-based, planned integration)
- **:perf** - Performance anti-patterns (planned integration)
- **:seal** - Security anti-patterns (planned integration)

## Design Decisions

- **Warnings, not errors**: Development not blocked; CI enforces via `--warnings-as-errors`
- **Zero dependencies**: Usable by any umbrella app without pulling heavy deps
- **OTP callback skipping**: init/1, handle_call/3, mount/1, render/1 etc. auto-excluded

## Testing

```bash
mix test apps/prismatic_doctrine/test
```

## Links

- [Main Project](../../CLAUDE.md)
- [Agent System](../prismatic_agents/CLAUDE.md)
- [MCP Gateway](../prismatic_mcp/CLAUDE.md)
