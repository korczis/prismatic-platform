# CLAUDE.md - PrismaticNarrative

## Overview

Narrative Execution Layer that converts epistemic structures into long-term consistent narrative projections while maintaining coherence across temporal boundaries. Intentionally limited -- cannot persist identity or suppress alternatives, ensuring narratives remain tools for understanding rather than instruments of control.

**Status**: Active
**Architecture**: Elixir/OTP

## Key Modules

- `PrismaticNarrative` - Main facade: compose, project, verify, transform
- `PrismaticNarrative.Composer` - Composes narratives from epistemic structures
- `PrismaticNarrative.Projector` - Temporal projection with stability analysis
- `PrismaticNarrative.Coherence` - Internal coherence verification (logical, temporal, value)
- `PrismaticNarrative.Transformer` - Format transformation (narrative, summary, timeline, graph)

## Core Principles

1. **Epistemic Grounding** - All narratives traceable to underlying epistemic structures
2. **Temporal Consistency** - Internal consistency across time without rigidly fixing future states
3. **Alternative Preservation** - Multiple narrative lines coexist; never suppresses alternatives

## Usage

```elixir
{:ok, narrative} = PrismaticNarrative.compose(epistemic_graph, coherence_threshold: 0.7)
{:ok, projection} = PrismaticNarrative.project(narrative, {:relative, {30, :days}})
{:ok, report} = PrismaticNarrative.verify_coherence(narrative)
{:ok, transformed} = PrismaticNarrative.transform(bifurcation_result, :narrative)
```

## Dependencies

- `prismatic_core`, `prismatic_bifurcation`, `prismatic_dark`, `prismatic_evil`
- `prismatic_blackboard`, `prismatic_deduction`, `prismatic_traits`

## Testing

```bash
mix test --app prismatic_narrative
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Bifurcation](../prismatic_bifurcation/CLAUDE.md)
- [Prismatic Influence](../prismatic_influence/CLAUDE.md)
