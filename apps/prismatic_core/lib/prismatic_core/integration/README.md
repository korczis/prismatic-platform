# integration/ - Platform Integration Layer

Gateway, event bus, and telemetry infrastructure connecting all platform components into a unified system.

## Modules

| Module | Purpose |
|--------|---------|
| `gateway.ex` | `PrismaticCore.Integration.Gateway` -- central routing for cross-app communication |
| `event_bus.ex` | `PrismaticCore.Integration.EventBus` -- PubSub-based event broadcasting with topic routing |
| `supervisor.ex` | OTP supervisor for integration infrastructure processes |
| `unified_telemetry.ex` | `PrismaticCore.Integration.UnifiedTelemetry` -- standardized telemetry emission across all apps |

## Architecture

```
App A ──┐                    ┌── App X
App B ──┤── Gateway ──┬──── EventBus ──┤── App Y
App C ──┘             │                └── App Z
                      └──── UnifiedTelemetry ──── Monitoring
```

## Gateway

Central dispatcher for inter-application requests. Routes by application name and action, delegating to the appropriate module.

## EventBus

Phoenix.PubSub wrapper with:

- Structured topic hierarchy (`prismatic:*`)
- Event versioning (`"v" => 1`)
- Mandatory timestamp (`"t" => ISO8601`)
- Agent identity tracking

## UnifiedTelemetry

Standardized telemetry events emitted across the platform:

- `[:prismatic, :core, :operation, :complete]`
- `[:prismatic, :storage, :query, :stop]`
- Performance spans with automatic duration measurement
