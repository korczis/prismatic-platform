+++
title = "Fly.io"
weight = 12
[extra]
category = "infrastructure"
description = "Edge deployment platform hosting Prismatic production and staging environments with global distribution and automatic scaling."
related_terms = ["docker", "cluster", "release", "gitlab-ci"]
+++

## Definition

Fly.io is a platform-as-a-service that runs applications in lightweight VMs (Firecracker microVMs) at edge locations worldwide. It provides automatic TLS, global load balancing, persistent volumes, managed PostgreSQL, and private networking between instances. Fly.io is particularly well-suited for Elixir applications because it supports Erlang distribution (clustering) natively through its WireGuard-based private network.

Applications deploy via `flyctl deploy`, which builds the Docker image and distributes it to selected regions.

## Context in Prismatic

The Prismatic Platform deploys to Fly.io with separate staging (`prismatic-staging.fly.dev`) and production (`prismatic.fly.dev`) environments. Fly.io's native support for Erlang clustering enables distributed PubSub, process migration, and multi-node fault tolerance. The GitLab CI/CD pipeline deploys to staging automatically on merge to main, with production deployment gated behind manual approval.

## Key Characteristics

- **Erlang Clustering**: Native WireGuard networking supports Erlang distribution
- **Edge Deployment**: Applications run close to users at global edge locations
- **Staging + Production**: Separate environments with identical infrastructure
- **Managed PostgreSQL**: Fly Postgres for database with automatic failover

## Related Terms

- [Docker](@/glossary/docker.md) - Container format deployed to Fly.io
- [Cluster](@/glossary/cluster.md) - Distributed Erlang enabled by Fly.io networking
- [Release](@/glossary/release.md) - OTP release running in Fly.io VMs
- [GitLab CI](@/glossary/gitlab-ci.md) - Pipeline deploying to Fly.io environments

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
