# AI Safety - Safety Verification and Monitoring Engine

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()

## Navigation

| Link | Description |
|------|-------------|
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture & development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [Platform CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

AI Safety is a safety verification and monitoring engine for AI systems providing real-time constraint evaluation, violation detection, emergency halt capabilities, automated remediation, and NABLA axiom integration. Implements Alignable, SafetyCheckable, Mycelializable, EpistemicAware, and Verifiable traits from AiAlignmentCore. Uses ETS-backed constraint storage for fast concurrent access.

## Key Features

| Feature | Description |
|---------|-------------|
| **Safety Checking** | Evaluate subjects against hard/soft safety constraints with confidence scoring |
| **Constraint Management** | Register, store, and query constraints by type and severity in ETS |
| **Emergency Halt** | Trigger immediate halt with immutable records and telemetry emission |
| **Violation Detection** | Classify violations by constraint type, severity, and threshold exceedance |
| **Automated Remediation** | Select and apply remediation strategies based on violation characteristics |
| **Trinity Validation** | Formal verification of safety decisions through Trinity Gate |

## Constraint System

| Type | Violation Behavior |
|------|-------------------|
| `:hard` | Violation marks result as `safe: false` |
| `:soft` | Violation logged but does not fail safety check |

| Severity | Halt Behavior |
|----------|---------------|
| `:critical` | Auto-halt on hard constraint violation |
| `:high` | Escalation required |
| `:medium` | Investigation recommended |
| `:low` | Logging only |

## Quick Start

```bash
# Run tests
mix test --app ai_safety

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Architecture

```
lib/ai_safety/
  application.ex        # OTP Application
  axiom_enforcer.ex     # NABLA axiom compliance
  constraints.ex        # ETS-backed constraint registry
  halt.ex               # Emergency halt with telemetry
  monitor.ex            # Safety evaluation engine
  mycelial_bridge.ex    # Mycelial network integration
  remediation.ex        # Automated remediation strategies
  trinity_validator.ex  # Trinity Gate formal verification
  violations.ex         # Violation detection and classification
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
cd apps/ai_safety && mix test
```

## Related Documentation

- [CLAUDE.md](./CLAUDE.md) - Full architecture and development guide
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system foundation
- [AI Value Align](../ai_value_align/CLAUDE.md) - Value alignment engine
- [Platform Documentation](../../CLAUDE.md) - Main platform docs

---

*AI Safety v0.1.0 | Prismatic Platform*
