# Prismatic PRISC

## 🇨🇿 Manažerské shrnutí

`prismatic_prisc` (Prismatic Succession Control) je kryptograficky ověřitelný **dead-man switch systém** s governance Strážcovské rady (Guardian Council), kontrolovaným uvolňováním tajemství a integrací NI-12 verdiktu o životním stavu. Účelem systému je bezpečně řídit přechod hodnot, tajemství a rozhodovací autority pro případ smrti, ztráty způsobilosti nebo nedostupnosti vlastníka — bez nutnosti důvěry v jediný centrální orgán.

Systém spravuje stavové přechody přes čtyři fáze: **ALIVE** (běžný provoz, pravidelné heartbeaty), **PENDING** (21 dní bez heartbeatu — varovná fáze), **FINALIZING** (dalších 30 dní pro zásah strážců) a **EXECUTED** (uvolnění tajemství a předání autority). Veškeré přechody jsou logovány do immutable event store s plnou možností replay.

Klíčové komponenty: `StateMachine` (jádro FSM postavené na GenStateMachine), `Heartbeat` (kryptografický proof-of-life — git commity, PGP podpisy, mobilní zařízení, video), `Guardian` (governance rady s pravidlem 1-z-3 pause / 2-z-3 action voting), `Vault` (šifrované úložiště tajemství přes Cloak), `DecisionInput` (vážené signály pro rozhodnutí o životním stavu) a `Audit.EventStore` (neměnný log).

Konfigurovatelné: `heartbeat_timeout_days: 21`, `pending_duration_days: 21`, `finalizing_duration_days: 30`, `grace_period_days: 10`. Závisí na `prismatic_core`, `prismatic_blackboard`, `social_vault`, `gen_state_machine`, `cloak`/`cloak_ecto`, `ecto_sql`/`postgrex`. Poznámka: README dříve zmiňovalo "Reduced Instruction Set Computing" — autoritativní popis viz `CLAUDE.md`, jde o Succession Control.

## Original English content

# Prismatic PRISC
## Abstract

Cryptographically verifiable dead-man switch system with Guardian Council governance and controlled secret release management.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Prismatic Reduced Instruction Set Computing - Optimized computation framework.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow compilation

---

## Overview

`prismatic_prisc` provides a reduced instruction set computing model for optimized execution of platform computations, enabling efficient and predictable performance.

## Key Features

- **RISC Architecture** - Simplified instruction set
- **Pipeline Execution** - Optimized execution pipeline
- **Low Latency** - Minimal execution overhead
- **Predictable Performance** - Consistent timing behavior
- **Resource Efficiency** - Minimal memory footprint

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_prisc, in_umbrella: true}
```elixir

### Basic Usage

```elixir
# Compile to PRISC
{:ok, program} = PrismaticPrisc.compile(source)

# Execute program
{:ok, result} = PrismaticPrisc.execute(program, inputs)

# Profile execution
{:ok, profile} = PrismaticPrisc.profile(program)
```text

## Configuration

```elixir
config :prismatic_prisc,
  optimization_level: 2,
  cache_enabled: true
```text


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_prisc
mix test
```

## AIAD Integration

### Related Agents
- **[compiler-specialist](.aiad/agents/)** - Compilation expertise
- **[performance-optimizer](.aiad/agents/)** - Performance optimization

### Related Commands
- **/optimize** - Performance optimization
- **/perf-profile** - Performance profiling

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow compilation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_blackboard`](../prismatic_blackboard/README.md)
- [`prismatic_core`](../prismatic_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Binary`
- `Map`
- `PrismaticPrisc`
- `PrismaticPrisc.Application`
- `PrismaticPrisc.Audit.EventStore`
- `PrismaticPrisc.DecisionInput`
- `PrismaticPrisc.GrandFinale.Executor`
- `PrismaticPrisc.Guardian.Council`
- `PrismaticPrisc.Heartbeat`
- `PrismaticPrisc.Repo`
- `PrismaticPrisc.Schema.DecisionInput`
- `PrismaticPrisc.Schema.Event`
- `PrismaticPrisc.Schema.GuardianVote`
- `PrismaticPrisc.Schema.Heartbeat`
- `PrismaticPrisc.Schema.State`
- `PrismaticPrisc.StateMachine`
- `PrismaticPrisc.Vault`
- `PrismaticPrisc.Vault.Encrypted`
- `PrismaticPrisc.Vault.ReleaseController`
- `PrismaticPrisc.Vault.SecretStorage`
- `State`
- `String`
<!-- /RDME:MODULE-INDEX -->
