# CLAUDE.md - PrismaticPrisc

## Overview

PriSC (Prismatic Succession Control) is a cryptographically verifiable dead-man switch system with Guardian Council governance, controlled secret release, and NI-12 life status verdict integration. The system manages state transitions through ALIVE, PENDING (21d), FINALIZING (30d), and EXECUTED phases with full event-driven replay capability.

**Status**: Active
**Architecture**: Elixir/OTP (GenStateMachine FSM + Ecto/PostgreSQL + Cloak encryption)

## Key Modules

- `PrismaticPrisc` - Public facade API (state queries, heartbeats, guardian actions)
- `PrismaticPrisc.StateMachine` - Core FSM managing life status transitions
- `PrismaticPrisc.Heartbeat` - Cryptographic proof-of-life validation (git commit, PGP, mobile, video)
- `PrismaticPrisc.Guardian` - Council governance and 1-of-3 pause / 2-of-3 action voting
- `PrismaticPrisc.Vault` - Encrypted secret storage (Cloak)
- `PrismaticPrisc.DecisionInput` - Life/death determination signals with weighted scoring
- `PrismaticPrisc.Audit.EventStore` - Immutable event logging and replay

## Dependencies

- `prismatic_core`, `prismatic_blackboard`, `social_vault` (umbrella)
- `gen_state_machine`, `cloak`/`cloak_ecto`, `ecto_sql`/`postgrex`

## Configuration

```elixir
config :prismatic_prisc,
  heartbeat_timeout_days: 21,
  pending_duration_days: 21,
  finalizing_duration_days: 30,
  grace_period_days: 10
```

## Testing

```bash
mix test --app prismatic_prisc
```

## Related

- [Main Project](../../CLAUDE.md)
- [PrismaticCore](../prismatic_core/CLAUDE.md)
- [SocialVault](../social_vault/CLAUDE.md)
