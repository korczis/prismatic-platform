+++
title = "Circuit Breaker"
weight = 29
[extra]
category = "pattern"
description = "Resilience pattern that prevents cascading failures by temporarily halting requests to a failing service, allowing it time to recover before resuming normal operation."
related_terms = ["otp", "supervision-tree", "seadf", "chaos-engineering"]
+++

## Definition

The circuit breaker pattern is a stability mechanism borrowed from electrical engineering: when a downstream service or component begins failing repeatedly, the circuit breaker "opens" to stop sending requests, preventing cascading failures and allowing the failing component time to recover. After a configurable timeout, the breaker enters a "half-open" state, allowing a limited number of test requests through to determine if the service has recovered.

The pattern defines three states: **closed** (normal operation, requests flow through), **open** (requests immediately fail without attempting the downstream call), and **half-open** (limited test requests to probe recovery).

## Context in Prismatic

The Prismatic Platform implements circuit breakers at multiple levels. The SessionLifecycle GenServer uses a circuit breaker that opens after 3 consecutive hook failures and auto-resets after 60 seconds. External API integrations, database connection pools, and LLM provider calls all use circuit breakers to maintain platform stability when dependencies degrade.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Closed State** | Normal operation; failures counted toward threshold |
| **Open State** | Requests fail immediately; timer starts for recovery probe |
| **Half-Open State** | Limited test requests; success closes, failure re-opens |
| **Failure Threshold** | Number of failures before opening (typically 3-5) |
| **Recovery Timeout** | Duration before transitioning from open to half-open |

## Related Terms

- [OTP](@/glossary/otp.md) - Supervision provides complementary fault tolerance
- [Supervision Tree](@/glossary/supervision-tree.md) - Structural resilience for process failures
- [SEADF](@/glossary/seadf.md) - Framework using circuit breakers for healing

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
