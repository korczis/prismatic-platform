+++
title = "Retry Pattern"
weight = 49
[extra]
category = "architecture"
description = "Transient failure recovery through configurable request retry strategies"
related_terms = ["circuit-breaker", "fault-tolerance", "idempotency", "backpressure", "rate-limiting", "genserver"]
+++

## Definition

The Retry pattern handles transient failures by automatically re-attempting failed operations with configurable strategies. Common strategies include fixed delay, exponential backoff (doubling wait time between attempts), and exponential backoff with jitter (adding randomness to prevent thundering herd). Retries must be bounded by maximum attempt count and total timeout to prevent infinite loops. The pattern requires idempotent operations to ensure repeated execution produces the same result. Non-transient failures (authentication errors, validation failures) should not trigger retries.

## Context in Prismatic

The Prismatic Platform implements retry patterns across all external service interactions. Ollama inference requests use exponential backoff with jitter, falling back to cloud providers after exhausting local retries. Database connections through Ecto use configurable retry with backoff on transient connection failures. Prismatic Perimeter's EASM scanner retries DNS queries, HTTP probes, and certificate fetches with per-target retry budgets. The SessionLifecycle GenServer's circuit breaker integrates with retry logic, opening after 3 consecutive failures and auto-resetting after 60 seconds for retry attempts.

## Key Characteristics

- **Exponential Backoff**: Doubling wait times between retries reduces pressure on recovering services
- **Jitter Addition**: Random delay variation prevents synchronized retry storms from multiple clients
- **Bounded Attempts**: Maximum retry count and timeout prevent infinite retry loops on permanent failures
- **Idempotency Requirement**: Retried operations must produce consistent results on repeated execution

## Related Terms

- [Circuit Breaker](@/glossary/circuit-breaker.md) - Complementary pattern that stops retries when failure is sustained
- [Idempotency](@/glossary/idempotency.md) - Property ensuring retry safety for repeated operations
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System resilience that retry patterns help achieve
- [Backpressure](@/glossary/backpressure.md) - Flow control preventing retry-induced overload
- [Rate Limiting](@/glossary/rate-limiting.md) - Request throttling that retry strategies must respect

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
