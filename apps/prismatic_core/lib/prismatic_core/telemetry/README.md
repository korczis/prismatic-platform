# telemetry/ - Telemetry Infrastructure

Telemetry handlers and formatters for platform observability.

## Modules

| Module | Purpose |
|--------|---------|
| `storage_console_logger.ex` | Console logging handler for storage operations -- formats telemetry events into human-readable log output |

## Design

This module attaches to `:telemetry` events emitted by storage adapters and formats them for console output during development. In production, these events are consumed by monitoring infrastructure instead.

## Events Handled

- `[:prismatic, :storage, :query, :stop]` -- Storage query completion
- `[:prismatic, :storage, :batch, :stop]` -- Batch operation completion
- `[:prismatic, :storage, :health_check, :stop]` -- Health check results
