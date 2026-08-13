# Prismatic Simulation

## 🇨🇿 Manažerské shrnutí

`prismatic_simulation` je **deterministické simulační jádro** (kernel) pro
institucionální simulace řízené událostmi. Je záměrně **doménově neutrální** —
neobsahuje žádné policejní, M&A ani jiné doménové pojmy. Ty dodávají scénáře
implementující chování `Prismatic.Simulation.Scenario`.

Jádro poskytuje: příkazy (commands) vyjadřující záměr, události (events) jako
neměnná fakta, explicitní deterministický generátor náhody (RNG), přehrání
historie (replay), snapshoty, větvení simulace (branching), přísnou validaci a
plnou auditovatelnost. **Determinismus je invariant**: stejný seed + stejná
posloupnost příkazů + stejná verze kódu ⇒ stejné události, stejné pořadí, stejný
hash výsledného stavu.

Tento balíček odpovídá **PROMPT-01** produktového rámce *Prismatic: Precinct*.
Aktuální průchod dodává čisté deterministické jádro + in-memory adaptéry + úplnou
testovací sadu. Ecto persistence, OTP runtime a rozšířená dokumentace (ADR,
mermaid) jsou předmětem navazujícího PROMPT-01b.

## Overview

A reusable, scenario-neutral simulation kernel with:

- deterministic, explicitly-threaded RNG (SplitMix64),
- command → validate → decide → events → apply → validate → hash pipeline,
- authoritative append-only event history,
- state reconstruction via replay (from genesis or a verified snapshot),
- derived, verifiable snapshots (never authoritative),
- independent simulation branching with preserved provenance,
- structured error taxonomy and canonical state hashing.

The pure core is testable without Phoenix, LiveView, Ecto, an LLM, or any
external service.

## Quick start

```elixir
{:ok, sim} = Prismatic.Simulation.create_simulation(MyScenario, seed: 1)
{:ok, sim, events} = Prismatic.Simulation.execute(sim, %{id: "c1", type: :increment})
{:ok, state} = Prismatic.Simulation.replay(sim)
{:ok, branch} = Prismatic.Simulation.branch(sim, 3, branch_seed: 99)
```

Implement a scenario by adopting `@behaviour Prismatic.Simulation.Scenario`
(`initial_state/2`, `validate_command/2`, `decide/3`, `apply_event/2`, and
optionally `authorize_command/2` / `validate_state/1`). See
`Prismatic.Simulation.CounterScenario` (test support) for a minimal example.

## Key modules

| Module | Responsibility |
|--------|----------------|
| `Prismatic.Simulation` | Public facade (create/execute/replay/snapshot/branch/lifecycle) |
| `Prismatic.Simulation.Engine` | Pure deterministic command execution pipeline |
| `Prismatic.Simulation.RNG` | Deterministic SplitMix64 PRNG with explicit state |
| `Prismatic.Simulation.Reducer` | Applies events to state with invariant checks |
| `Prismatic.Simulation.StateHash` | Canonical SHA-256 hashing of authoritative state |
| `Prismatic.Simulation.EventStream` | Append-only stream behaviour (+ in-memory adapter) |
| `Prismatic.Simulation.Snapshot` | Derived, verifiable state captures |
| `Prismatic.Simulation.Replay` | Pure reconstruction from genesis/snapshot + events |
| `Prismatic.Simulation.Branch` | Branch provenance + sequence policy |
| `Prismatic.Simulation.Scenario` | Behaviour supplying domain-specific logic |

## Determinism doctrine

- No process-global randomness. RNG state is explicit and serializable.
- No wall-clock time as a domain decision input (`logical_time` is the only clock).
- Deterministic event IDs (`Prismatic.Simulation.Ids`) so replay is stable.
- Canonical hashing via `:erlang.term_to_binary/2` `[:deterministic]` + SHA-256,
  pinned by `format_version`.

## Tests

```bash
cd apps/prismatic_simulation
mix test
```

## Status

PROMPT-01 (pure kernel + in-memory + tests). Excluded here (by design):
officers/incidents/cases/claims/factions, LLM agents, LiveView, Kuzu,
Meilisearch, Timescale, Ecto persistence, OTP runtime processes.

## Navigation

- **[Apps Overview](../README.md)** — All applications
- **[Platform Root](../../README.md)** — Main documentation
