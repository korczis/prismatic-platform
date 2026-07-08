# Prismatické vzory (`prismatic_patterns`)

## 🇨🇿 Manažerské shrnutí

`prismatic_patterns` je sdílená knihovna OTP vzorů pro celou platformu Prismatic. Soustřeďuje na jedno místo opakovaně používané, ověřené řešení nejčastějších problémů distribuovaných systémů: bezpečné volání procesů, idempotentní start, vícerežimové startovací strategie, detekci změn obsahu a validaci tajemství. Cílem je zabránit ad-hoc reimplementacím napříč 92 aplikacemi a zajistit jednotné, spolehlivé chování při správě procesů, inicializaci stavu a zacházení s daty.

Knihovna obsahuje šest základních vzorů: **SafeCall** (defenzivní volání služeb s timeoutem a okruhovým jističem), **MultiModeStartup** (různé supervizní stromy podle prostředí — `:full`, `:minimal`, `:ui_preview`, `:hawkeye_mode`, `:test`, `:development`), **SecretValidation** (fail-fast validace tajemství při startu aplikace s okamžitým pádem při nesouladu), **IdempotentStart** (bezpečné restarty sdílené infrastruktury, korektně řeší `{:already_started, pid}`), **ETSPreInit** (vytvoření ETS tabulek PŘED spuštěním supervizního stromu — eliminace race condition) a **ContentDiff** (SHA256 hash detekce změn pro přeskočení redundantního zpracování).

Všechny vzory se integrují s circuit breakery pro externí volání. Latenční cíle: SafeCall < 10 ms, ContentDiff < 5 ms (do 1 MB obsahu), ETSPreInit < 1 ms, SecretValidation < 50 ms při startu. Příjemci jsou všechny aplikace umbrelly, zejména Prismatic Live Intelligence (stream processing), Transcendence Engine (správa procesů) a Prismatic Core (základní traity a protokoly). Kompiluje se bez warnings ve všech prostředích, dialyzer čistý, 100% pokrytí unit testy.

## Original English content

# Prismatic Patterns (`prismatic_patterns`)

## Abstract

Prismatic Patterns is the platform's shared OTP pattern library, providing reusable, battle-tested patterns for common distributed systems challenges. It includes safe process calling, idempotent startup, multi-mode startup strategies, content diffing, and secret validation. These patterns are consumed across the platform to ensure consistent, reliable behavior in process management, state initialization, and data handling.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Distributed OTP applications frequently encounter recurring challenges: safe inter-process communication, idempotent initialization, graceful degradation, and secure secret handling. Centralizing these patterns prevents ad-hoc reimplementation and ensures platform-wide consistency.

### 1.2 Algorithmic Approach

- **Safe Call**: Wrapped GenServer calls with timeout, error handling, and circuit-breaking
- **Idempotent Start**: Process startup that is safe to call multiple times without side effects
- **Multi-Mode Startup**: Configurable startup strategies (full, degraded, minimal) based on environment
- **Content Diff**: Efficient structural diffing for detecting changes in complex data
- **Secret Validation**: Cryptographic validation of secrets and credentials

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Prismatic Patterns] --> B[Safe Call]
    A --> C[Idempotent Start]
    A --> D[Multi-Mode Startup]
    A --> E[Content Diff]
    A --> F[Secret Validation]
    E --> G[Diff Manager]
```

### 2.2 Supervision Tree

The application provides a minimal supervisor for the Content Diff Manager GenServer. Most patterns are stateless utility modules.

### 2.3 Data Flow

Patterns are invoked by consuming applications. Each pattern encapsulates a specific concern and returns standardized `{:ok, _} | {:error, _}` results.

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticPatterns`: Main facade module
- `PrismaticPatterns.Application`: OTP application supervisor
- `PrismaticPatterns.SafeCall`: Wrapped process calls with error boundaries
- `PrismaticPatterns.IdempotentStart`: Idempotent process startup helpers
- `PrismaticPatterns.MultiModeStartup`: Environment-aware startup strategies
- `PrismaticPatterns.ContentDiff`: Structural data diffing
- `PrismaticPatterns.ContentDiff.Manager`: Stateful diff tracking GenServer
- `PrismaticPatterns.SecretValidation`: Cryptographic secret verification

### 3.2 State Management

- **Content Diff Manager**: Maintains previous state snapshots for diff computation
- **Other modules**: Stateless utility functions

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec safe_call(server :: GenServer.server(), request :: term(), timeout :: pos_integer()) ::
  {:ok, term()} | {:error, :timeout | :noproc | term()}

@spec idempotent_start(module :: module(), args :: term()) ::
  {:ok, pid()} | {:error, reason()}

@spec content_diff(old :: term(), new :: term()) ::
  {:ok, diff()} | {:error, reason()}

@spec validate_secret(secret :: String.t(), opts :: keyword()) ::
  :ok | {:error, :invalid | :expired}
```

---

## 5. Platform Integration

- **[Prismatic Transcendence](../prismatic_transcendence/README.md)**: Uses patterns for process management
- **[Prismatic Core](../prismatic_core/README.md)**: Core traits and protocols foundation
- **[Prismatic API](/api)**: Pattern utilities available via API introspection

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_patterns, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Safe GenServer call with timeout
{:ok, result} = PrismaticPatterns.SafeCall.call(MyServer, :get_state, 5_000)

# Idempotent process startup
{:ok, pid} = PrismaticPatterns.IdempotentStart.ensure_started(MyWorker, [])

# Content diffing
{:ok, diff} = PrismaticPatterns.ContentDiff.diff(old_data, new_data)
```

---

## 7. References

- [OTP Design Principles](https://www.erlang.org/doc/design_principles/des_princ.html)
- [Patterns for Fault-Tolerant Software](https://erlang.org/doc/design_principles/sup_princ.html)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticPatterns`
- `PrismaticPatterns.Application`
- `PrismaticPatterns.CircuitBreaker`
- `PrismaticPatterns.CircuitBreakers.Supervisor`
- `PrismaticPatterns.ContentDiff`
- `PrismaticPatterns.ContentDiff.Manager`
- `PrismaticPatterns.ETSPreInit`
- `PrismaticPatterns.IdempotentStart`
- `PrismaticPatterns.MultiModeStartup`
- `PrismaticPatterns.SafeCall`
- `PrismaticPatterns.SecretValidation`
<!-- /RDME:MODULE-INDEX -->
