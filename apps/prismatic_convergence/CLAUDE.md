# CLAUDE.md - PrismaticConvergence

## Overview

Cross-domain convergence pipelines for the Prismatic Platform. Orchestrates data flow between Perimeter (EASM), Due Diligence, Academy (learning), and the API gateway to produce unified intelligence outputs via a supervised 7-stage pipeline.

**Status**: Active
**Architecture**: Elixir/OTP (DynamicSupervisor + GenServer pipeline)

## Key Modules

- `PrismaticConvergence` - Main facade: `run/2`, `list_pipelines/0`, `health/0`
- `PrismaticConvergence.Pipeline` - GenServer executing the 7-stage convergence pipeline
- `PrismaticConvergence.Pipeline.State` - Immutable state accumulator across pipeline stages
- `PrismaticConvergence.PipelineSupervisor` - DynamicSupervisor for on-demand pipeline processes
- `PrismaticConvergence.Telemetry` - Observability for pipeline execution metrics

## Pipeline Stages

1. DISCOVER - DNS-based attack surface discovery
2. RATE - Security rating calculation (A-F grade)
3. COMPLY - NIS2/ZKB compliance assessment
4. DD_GENERATE - Due diligence case creation
5. LEARN_BIND - Academy LearnTarget generation
6. API_VERIFY - API endpoint availability verification
7. COMPLETE - Final result assembly

## Usage

```elixir
{:ok, result} = PrismaticConvergence.run("example.com", frameworks: [:nis2])
{:ok, health} = PrismaticConvergence.health()
```

## Dependencies

- `prismatic_perimeter` - EASM discovery and security ratings
- `prismatic_dd` - Due diligence case generation
- `prismatic_academy` - Learning target binding
- `prismatic_api` - API endpoint verification

## Testing

```bash
mix test --app prismatic_convergence
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Perimeter](../prismatic_perimeter/CLAUDE.md)
- [Prismatic DD](../prismatic_dd/CLAUDE.md)
