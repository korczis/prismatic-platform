# CLAUDE.md - PrismaticInfluence

## Overview

Influence measurement and detection system for analyzing influence patterns, detecting manipulation, and auditing influence campaigns. Exists for analysis and detection purposes only -- the optimization feedback loop is intentionally absent as a safety constraint.

**Status**: Active
**Architecture**: Elixir/OTP

## Key Modules

- `PrismaticInfluence` - Main facade: measurement, detection, tracking, auditing
- `PrismaticInfluence.Meter` - Core influence measurement across multiple dimensions
- `PrismaticInfluence.DiscourseAnalyzer` - Discourse shift and Overton window detection
- `PrismaticInfluence.Effectiveness` - Communication effectiveness analysis
- `PrismaticInfluence.BehavioralTracker` - Behavioral change tracking (attitudes, decisions, values)
- `PrismaticInfluence.ManipulationDetector` - Manipulation pattern detection and auditing
- `PrismaticInfluence.Ethics` - Ethics enforcement layer validating all operations

## Ethical Design

- Does NOT provide optimization recommendations
- Does NOT suggest how to increase influence
- Does NOT create feedback loops for manipulation
- All operations validated through `Ethics` module before execution

## Usage

```elixir
{:ok, metrics} = PrismaticInfluence.measure_influence(subject, context)
{:ok, shifts} = PrismaticInfluence.detect_discourse_shift(data, opts)
{:ok, report} = PrismaticInfluence.analyze_effectiveness(comm, outcomes)
{:ok, changes} = PrismaticInfluence.track_behavioral_change(subject, config)
{:ok, result} = PrismaticInfluence.audit_manipulation(target)
```

## Dependencies

- `prismatic_core`, `prismatic_bifurcation`, `prismatic_dark`, `prismatic_narrative`
- `prismatic_blackboard`, `prismatic_deduction`, `prismatic_audit`

## Testing

```bash
mix test --app prismatic_influence
```

## Related

- [Main Project](../../CLAUDE.md)
- [Prismatic Narrative](../prismatic_narrative/CLAUDE.md)
- [Prismatic Bifurcation](../prismatic_bifurcation/CLAUDE.md)
