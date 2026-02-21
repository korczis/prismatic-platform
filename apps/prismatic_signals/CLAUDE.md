# CLAUDE.md - PrismaticSignals

## Overview

Real-time signal ingestion and Discrete Wavelet Transform (DWT) integration for weak signal detection and epistemic turbulence measurement. Acts as a pure SENSOR layer -- ingests temporal signals, applies multiscale DWT analysis, and provides evidence to higher-level decision systems. Does not make decisions or provide semantic interpretations.

**Status**: Active
**Architecture**: Elixir/OTP (DynamicSupervisor + Registry + GenServer per context)

## Key Modules

- `PrismaticSignals` - Public API (ingest, query weak signals, turbulence, snapshots)
- `PrismaticSignals.StreamWorker` - Per-context GenServer for signal processing
- `PrismaticSignals.Types` - Type definitions (channels, contexts, configs, turbulence levels)
- `PrismaticSignals.MetricsCollector` - Telemetry metrics for signal ingestion rates

## Dependencies

- `prismatic_bifurcation`, `prismatic_blackboard`, `prismatic_telemetry` (umbrella)
- `phoenix_pubsub`, `telemetry`, `circular_buffer`, `statistics`

## Usage

```elixir
PrismaticSignals.ingest("session_123", :confidence, timestamp, 0.85)
signals = PrismaticSignals.weak_signals("session_123", min_strength: 0.7)
turb = PrismaticSignals.turbulence("session_123")
```

## Turbulence Levels

| Level | Action |
|-------|--------|
| `:low` | Proceed |
| `:medium` | Proceed with caution |
| `:high` | Defer decision |
| `:critical` | Hold all actions |

## Testing

```bash
mix test --app prismatic_signals
```

## Related

- [Main Project](../../CLAUDE.md)
- [PrismaticBifurcation](../prismatic_bifurcation/CLAUDE.md)
- [PrismaticTelemetry](../prismatic_telemetry/CLAUDE.md)
