+++
title = "Load Balancing"
weight = 41
[extra]
category = "architecture"
description = "Distributing incoming requests across multiple servers to optimize throughput and reliability"
related_terms = ["distributed-system", "rate-limiting", "api-gateway", "fault-tolerance", "fly-io"]
+++

## Definition

Load balancing is the practice of distributing incoming network traffic across multiple server instances to prevent any single server from becoming a bottleneck. Load balancers improve throughput, reduce latency, and increase reliability by routing requests to healthy instances. Strategies include round-robin, least-connections, weighted distribution, and health-check-based routing.

## Context in Prismatic

The Prismatic Platform uses Fly.io's edge network for geographic load balancing in production, distributing requests across instances in multiple regions. Within the BEAM VM, the scheduler naturally load-balances work across available CPU cores through its preemptive process scheduling. OTP's distributed capabilities enable work distribution across cluster nodes, and the PrismaticSupervisor coordinates process placement for optimal resource utilization.

## Key Characteristics

- **Geographic Distribution**: Fly.io routes users to the nearest healthy instance for minimum latency
- **BEAM Scheduler**: Built-in preemptive scheduling distributes process execution across all CPU cores
- **Health-Aware Routing**: Failed instances are automatically removed from the load balancer pool

## Related Terms

- [Distributed System](@/glossary/distributed-system.md) - Systems requiring load distribution across nodes
- [Rate Limiting](@/glossary/rate-limiting.md) - Complementary traffic control technique
- [API Gateway](@/glossary/api-gateway.md) - Entry point where load balancing decisions are made
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Resilience enabled by multi-instance distribution

## See Also

- [Architecture](@/architecture/_index.md) - Infrastructure architecture
- [Technologies](@/technologies/_index.md) - Deployment infrastructure
