# Prismatic Doctrine

Compile-time doctrine compliance enforcement for the Prismatic Platform.

## Overview

`prismatic_doctrine` provides a `use` macro that validates module compliance with platform doctrines at compile time. It emits warnings (not errors) for violations, allowing CI to enforce via `--warnings-as-errors`.

## Usage

```elixir
defmodule MyApp.Feature do
  use PrismaticDoctrine, pillars: [:docs, :zero]

  @moduledoc "A documented module."

  @doc "Public function with documentation."
  @spec greet(String.t()) :: String.t()
  def greet(name), do: "Hello, " <> name
end
```

## Available Pillars

| Pillar | Checks |
|--------|--------|
| `:docs` | @moduledoc presence, @doc on public functions |
| `:zero` | Runtime error patterns (planned) |
| `:perf` | Performance anti-patterns (planned) |
| `:seal` | Security anti-patterns (planned) |

## Architecture

- Zero external dependencies
- `@after_compile` callback for post-compilation validation
- Automatically skips OTP/LiveView callbacks
- Warnings-only mode for development ergonomics

## Testing

```bash
mix test apps/prismatic_doctrine/test
```

## Links

- [Main Project](../../CLAUDE.md)
- [Prismatic MCP](../prismatic_mcp/README.md)
- [Agent System](../prismatic_agents/README.md)
