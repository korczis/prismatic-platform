# utils/ - Core Utilities

Essential helper modules shared across all platform applications.

## Modules

| Module | Purpose |
|--------|---------|
| `config.ex` | Configuration management -- environment-specific config loading, validation, and defaults |
| `ets_info.ex` | `:ets.info/2` readers that report a missing table as `{:error, :no_table}`, a typed raise or an explicit fallback instead of leaking `:undefined` |
| `logging.ex` | Structured logging with context propagation, performance measurement, and metadata |
| `telemetry.ex` | Telemetry event emission helpers -- standardized event naming and measurement |
| `uuid.ex` | Deterministic UUID generation via SHA-256 hashing -- ensures consistency across runs |

## UUID Generation

Deterministic UUIDs for reproducible references:

```elixir
PrismaticCore.Utils.UUID.from_string("identifier")
PrismaticCore.Utils.UUID.from_osint_path("data/sources/ares.md")
PrismaticCore.Utils.UUID.from_agent("coordinator", "osint")
```

## Structured Logging

Context-aware logging with automatic metadata propagation:

```elixir
PrismaticCore.Utils.Logging.with_context(%{request_id: id}, fn ->
  {result, duration} = Logging.measure(fn -> operation() end)
  Logging.info("Done", %{duration_ms: duration})
end)
```

## Design Principles

- **Stateless**: All utility functions are pure or minimally stateful
- **Process-safe**: Safe for concurrent use across multiple processes
- **Low overhead**: Designed for high-frequency invocation without performance impact
