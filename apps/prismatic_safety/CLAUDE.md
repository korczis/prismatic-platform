# CLAUDE.md - Prismatic Safety

**Version**: 0.1.0
**Status**: Production
**Domain**: Infrastructure
**App Type**: Library

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_safety` provides safety infrastructure for the Prismatic Platform, including circuit breakers, rate limiting, authorization gates, and quality floor enforcement.

### Purpose

- **Circuit Breakers** - Fault isolation and recovery
- **Rate Limiting** - Abuse prevention and resource protection
- **Authorization Gates** - Security enforcement
- **Quality Floor Guardian** - Autonomous quality monitoring
- **Safety Protocols** - Platform-wide safety enforcement

### Key Features

- Quality Floor Guardian for autonomous quality monitoring
- Circuit breaker patterns for fault tolerance
- Rate limiting with configurable windows
- Authorization gate framework
- Safety event broadcasting via PubSub

---

## Architecture

### Directory Structure

```
apps/prismatic_safety/
├── lib/
│   ├── prismatic_safety.ex               # Main module
│   └── prismatic_safety/
│       ├── application.ex                # OTP Application
│       ├── circuit_breaker.ex            # Circuit breaker
│       ├── rate_limiter.ex               # Rate limiting
│       ├── authorization_gate.ex         # Auth gates
│       ├── quality_floor_guardian.ex     # Quality monitoring
│       └── protocols/
│           └── safety_protocol.ex        # Safety protocol
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticSafety` | Main API |
| `PrismaticSafety.CircuitBreaker` | Fault isolation |
| `PrismaticSafety.RateLimiter` | Rate limiting |
| `PrismaticSafety.QualityFloorGuardian` | Quality monitoring |
| `PrismaticSafety.AuthorizationGate` | Security gates |

---

## Quality Floor Guardian

The Quality Floor Guardian is an autonomous system for monitoring and maintaining platform quality.

### Enforcement Levels

| Level | Quality Range | Action |
|-------|---------------|--------|
| **OPTIMAL** | 100-99% | Monitor only |
| **WARNING** | 98-99% | Alert + investigation |
| **CRITICAL** | 95-98% | Auto-evolution trigger |
| **EMERGENCY** | <95% | Block commits + escalate |

### Risk Patterns Detected

- `length() > 0` anti-patterns
- New `Process.sleep` calls
- Missing `@spec` annotations
- Unsafe map access patterns
- High-risk file modifications

---

## API Reference

### Circuit Breaker

```elixir
# Execute with circuit breaker protection
{:ok, result} = PrismaticSafety.CircuitBreaker.call(:service_name, fn ->
  risky_operation()
end)

# Check circuit state
state = PrismaticSafety.CircuitBreaker.state(:service_name)
# => :closed | :open | :half_open
```

### Rate Limiter

```elixir
# Check rate limit
case PrismaticSafety.RateLimiter.check("user:123", :api_calls) do
  :ok -> proceed()
  {:error, :rate_limited} -> reject()
end

# Get remaining quota
quota = PrismaticSafety.RateLimiter.remaining("user:123", :api_calls)
```

### Quality Floor Guardian

```elixir
# Check quality floor
{:ok, status} = PrismaticSafety.QualityFloorGuardian.status()

# Report violation
:ok = PrismaticSafety.QualityFloorGuardian.report_violation(:dialyzer, "Type error")
```

---

## Dependencies

### Internal Dependencies

```elixir
{:prismatic_core, in_umbrella: true}
```

### External Dependencies

```elixir
{:jason, "~> 1.4"}
{:phoenix_pubsub, "~> 2.1"}
```

---

## Configuration

```elixir
config :prismatic_safety,
  # Circuit breaker defaults
  circuit_breaker: [
    threshold: 5,
    timeout: 30_000,
    reset_timeout: 60_000
  ],

  # Rate limiting
  rate_limiter: [
    api_calls: [limit: 1000, window: 60_000],
    heavy_operations: [limit: 10, window: 60_000]
  ],

  # Quality floor
  quality_floor: [
    minimum: 95,
    warning_threshold: 98,
    check_interval: 60_000
  ]
```

---

## Testing

```bash
# Run all tests
cd apps/prismatic_safety && mix test

# Run with coverage
mix test --cover
```

---

## Quality Requirements

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test
```

---

## Related Documentation

- **[App README](./README.md)** - User-facing documentation
- **[Quality DNA](../../.claude/quality-dna/README.md)** - Quality tracking
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
