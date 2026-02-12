+++
title = "Rate Limiting"
weight = 40
[extra]
category = "security"
description = "Technique controlling the frequency of requests to prevent abuse and ensure fair resource usage"
related_terms = ["api-gateway", "rest-api", "load-balancing", "circuit-breaker", "backpressure"]
+++

## Definition

Rate limiting is a technique that controls the number of requests a client can make to a service within a defined time window. It prevents abuse, protects against denial-of-service attacks, ensures fair resource allocation among clients, and maintains service stability under load. Common algorithms include token bucket, sliding window, and fixed window counters.

## Context in Prismatic

The Prismatic Platform implements rate limiting at multiple levels. The Prismatic API gateway enforces per-client request limits through Plug middleware, protecting backend services from excessive load. External OSINT API integrations (Shodan, Censys, GreyNoise) use rate limiters to respect provider quotas. Broadway pipelines use backpressure-aware rate limiting to control throughput in data processing operations.

## Key Characteristics

- **Multi-Level Enforcement**: Rate limits apply at API gateway, per-client, per-endpoint, and external API levels
- **Graceful Rejection**: Rate-limited requests receive HTTP 429 responses with retry-after headers
- **Backpressure Integration**: Internal rate limiting coordinates with Broadway backpressure for end-to-end flow control

## Related Terms

- [API Gateway](@/glossary/api-gateway.md) - Primary enforcement point for API rate limits
- [REST API](@/glossary/rest-api.md) - HTTP interface protected by rate limiting
- [Load Balancing](@/glossary/load-balancing.md) - Complementary traffic distribution technique
- [Backpressure](@/glossary/backpressure.md) - Internal flow control mechanism coordinating with rate limits

## See Also

- [Security](@/glossary/rbac.md) - Security enforcement patterns
- [Architecture](@/architecture/_index.md) - Traffic management architecture
