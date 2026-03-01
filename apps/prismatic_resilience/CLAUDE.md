# CLAUDE.md - prismatic_resilience

**Version**: 1.0.0
**Last Updated**: 2026-03-01
**App Statistics**: 5 modules | ~600 LOC | 39 tests | Unified Resilience Library

---

## Application Overview

`prismatic_resilience` is the unified resilience library for the Prismatic Platform. It consolidates circuit breaker, rate limiting, and retry patterns into a single reusable library, replacing 50+ ad-hoc implementations scattered across the platform.

### Components

| Module | Purpose |
|--------|---------|
| `PrismaticResilience` | Facade with convenience wrappers |
| `PrismaticResilience.CircuitBreaker` | 3-state (closed/open/half_open) circuit breaker via GenServer |
| `PrismaticResilience.RateLimiter` | Token bucket and sliding window rate limiting |
| `PrismaticResilience.Retry` | Exponential/linear/constant backoff with jitter |
| `PrismaticResilience.Application` | Supervisor with process Registry |

---

## Public API

### Circuit Breaker

```elixir
{:ok, _} = PrismaticResilience.CircuitBreaker.start_link(
  name: :external_api,
  threshold: 5,
  reset_timeout: 30_000
)

case PrismaticResilience.through_breaker(:external_api, fn ->
  HTTPClient.get("https://api.example.com/data")
end) do
  {:ok, response} -> handle(response)
  {:error, :circuit_open} -> fallback()
  {:error, reason} -> handle_error(reason)
end
```

### Rate Limiter

```elixir
{:ok, _} = PrismaticResilience.RateLimiter.start_link(
  name: :api_limiter,
  algorithm: :token_bucket,
  max_tokens: 100,
  refill_rate: 10,
  refill_interval: 1_000
)

case PrismaticResilience.check_rate(:api_limiter, "user:123") do
  :ok -> proceed()
  {:error, :rate_limited, retry_after_ms} -> reject(retry_after_ms)
end
```

### Retry

```elixir
PrismaticResilience.with_retry(
  fn -> flaky_operation() end,
  max_attempts: 3,
  backoff: :exponential,
  base_delay: 100
)
```

---

## Architecture

- **Process Registry**: `PrismaticResilience.Registry` (Elixir Registry, unique keys)
- **Circuit Breaker**: GenServer per named breaker, registered via `{:via, Registry, ...}`
- **Rate Limiter**: GenServer per named limiter, ETS table per limiter for O(1) lookups
- **Retry**: Stateless module, no processes - pure functional retry with `Process.sleep`
- **Telemetry**: All operations emit `:telemetry` events under `[:prismatic_resilience, ...]`

---

## Telemetry Events

```
[:prismatic_resilience, :circuit_breaker, :init | :open | :closed | :half_open | :rejected | :manual_reset]
[:prismatic_resilience, :rate_limiter, :init | :allowed | :rejected]
[:prismatic_resilience, :retry, :start | :retry | :success | :exhausted]
```

---

## Testing

```bash
mix test apps/prismatic_resilience/test
```

39 tests covering: state transitions, threshold behavior, timeout handling, token bucket refill, sliding window expiry, exponential/linear/constant backoff, jitter, retryable filters, facade delegation.

---

## Dependencies

- `telemetry` (~> 1.2) - Observability
- `jason` (~> 1.4) - JSON encoding

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)
