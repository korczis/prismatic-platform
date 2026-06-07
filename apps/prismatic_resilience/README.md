# Prismatic Resilience — Jednotná knihovna odolnosti vůči chybám

## Manažerské shrnutí

`prismatic_resilience` je sjednocená knihovna fault tolerance pro platformu Prismatic. Konsoliduje vzory circuit breaker, rate limiter a retry do jediné dobře otestované knihovny, která nahrazuje 50+ ad-hoc implementací roztroušených napříč platformou. Chrání služby před kaskádovými výpadky, prevenci vyčerpání zdrojů a umožňuje graceful degradation při zátěži.

### Klíčové schopnosti

- **Circuit Breaker** — třístavový automat (closed / open / half_open) s konfigurovatelným threshold a automatickým zotavením, GenServer per pojmenovaný breaker
- **Rate Limiter** — algoritmy token bucket a sliding window, ETS tabulka per limiter pro O(1) lookup
- **Retry** — exponential / linear / constant backoff s jitterem, čistě funkční (stateless) implementace

### Datový tok

Volající modul obalí externí volání resilience vzorem → Rate Limiter ověří kvótu → Circuit Breaker ověří uzavřený stav → volání je provedeno → na chybě Retry strategie určí backoff delay → Circuit Breaker aktualizuje stav podle výsledku → telemetrie pod `[:prismatic_resilience, ...]`.

### Architektura

Process Registry (`PrismaticResilience.Registry`, Elixir Registry s unique keys), Circuit Breakery a Rate Limitery registrované přes `{:via, Registry, ...}`, Retry jako stateless funkční modul. Vše supervizováno přes `PrismaticResilience.Application`.

### Pokrytí testy

39 testů (0 selhání): tranzice stavů, threshold behavior, timeout handling, refill token bucketu, expirace sliding window, exponential/linear/constant backoff, jitter, retryable filtry, fasáda delegace.

### Typické použití

Ochrana volání externí REST API (circuit breaker), per-uživatelský rate limit (token bucket), retry transientních chyb databáze (exponential backoff). Nahrazuje desítky ručních `try/rescue/retry` smyček napříč 92 umbrella aplikacemi.

---

# Prismatic Resilience (`prismatic_resilience`)

## Abstract

Prismatic Resilience is the unified fault tolerance library for the Prismatic Platform, consolidating circuit breaker, rate limiter, and retry patterns into a single reusable library. It replaces 50+ ad-hoc implementations with consistent, well-tested resilience primitives that protect services from cascading failures, prevent resource exhaustion, and enable graceful degradation under load.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Distributed systems must handle partial failures gracefully. When downstream services become slow or unavailable, unbounded retries and queued requests cascade into system-wide failures. Centralized resilience patterns prevent these cascading failures with proven algorithms.

### 1.2 Algorithmic Approach

- **Circuit Breaker**: 3-state machine (closed/open/half-open) that trips after configurable failure threshold, with automatic recovery
- **Rate Limiter**: Token bucket and sliding window algorithms for controlling request rates
- **Retry**: Exponential, linear, and constant backoff strategies with jitter for transient failure recovery

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[PrismaticResilience Facade] --> B[Circuit Breaker - GenServer]
    A --> C[Rate Limiter - GenServer + ETS]
    A --> D[Retry - Stateless]
    B --> E[Process Registry]
    C --> E
```

### 2.2 Supervision Tree

```
PrismaticResilience.Application (Supervisor)
  PrismaticResilience.Registry (Elixir Registry, unique keys)
  CircuitBreaker instances (GenServer per named breaker, via Registry)
  RateLimiter instances (GenServer per named limiter, ETS per limiter)
```

### 2.3 Data Flow

1. Consuming module wraps external call with resilience pattern
2. Rate Limiter checks if call is within rate limits (token bucket or sliding window)
3. Circuit Breaker checks if target circuit is closed (allows call) or open (rejects immediately)
4. Call executed if both checks pass
5. On failure, Retry strategy determines backoff delay and retry eligibility
6. Circuit Breaker state updated based on outcome (failure count toward threshold)
7. All operations emit telemetry events under `[:prismatic_resilience, ...]`

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticResilience`: Main facade with convenience wrappers
- `PrismaticResilience.Application`: Supervisor with process Registry
- `PrismaticResilience.CircuitBreaker`: GenServer implementing 3-state circuit breaker
- `PrismaticResilience.RateLimiter`: Token bucket and sliding window rate limiting
- `PrismaticResilience.Retry`: Stateless retry with exponential/linear/constant backoff and jitter

### 3.2 State Management

- **Circuit Breaker**: Per-breaker GenServer state (closed/open/half-open), registered via `{:via, Registry, ...}`
- **Rate Limiter**: Per-limiter GenServer with ETS table for O(1) token lookups
- **Retry**: Stateless pure functions using `Process.sleep` for delay

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec through_breaker(name :: atom(), fun :: (-> result())) :: result() | {:error, :circuit_open}
@spec check_rate(name :: atom(), key :: String.t()) :: :ok | {:error, :rate_limited, retry_after_ms :: pos_integer()}
@spec with_retry(fun :: (-> result()), opts :: keyword()) :: result()
```

### 4.2 Telemetry Events

```
[:prismatic_resilience, :circuit_breaker, :init | :open | :closed | :half_open | :rejected | :manual_reset]
[:prismatic_resilience, :rate_limiter, :init | :allowed | :rejected]
[:prismatic_resilience, :retry, :start | :retry | :success | :exhausted]
```

---

## 5. Platform Integration

- **[Prismatic Safety](../prismatic_safety/README.md)**: Higher-level safety orchestration
- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: Protects external API calls
- **[Prismatic Hydra](../prismatic_hydra/README.md)**: Pipeline fault tolerance
- **[Prismatic API](/api)**: Resilience metrics via telemetry

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_resilience, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Circuit breaker
PrismaticResilience.through_breaker(:external_api, fn ->
  HTTPClient.get("https://api.example.com/data")
end)

# Rate limiter
case PrismaticResilience.check_rate(:api_limiter, "user:123") do
  :ok -> proceed()
  {:error, :rate_limited, retry_after_ms} -> reject(retry_after_ms)
end

# Retry with exponential backoff
PrismaticResilience.with_retry(fn -> flaky_operation() end,
  max_attempts: 3, backoff: :exponential, base_delay: 100
)
```

### 6.3 Testing

```bash
mix test apps/prismatic_resilience/test
# 39 tests, 0 failures
```

---

## 7. References

- [Circuit Breaker Pattern](https://martinfowler.com/bliki/CircuitBreaker.html)
- [Token Bucket Algorithm](https://en.wikipedia.org/wiki/Token_bucket)
- [Exponential Backoff](https://en.wikipedia.org/wiki/Exponential_backoff)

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


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticResilience`
- `PrismaticResilience.Application`
- `PrismaticResilience.CircuitBreaker`
- `PrismaticResilience.RateLimiter`
- `PrismaticResilience.Retry`
<!-- /RDME:MODULE-INDEX -->
