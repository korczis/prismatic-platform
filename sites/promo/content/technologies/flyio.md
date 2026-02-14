+++
title = "Fly.io"
weight = 51
[extra]
category = "infrastructure"
description = "Global application deployment platform with edge computing, automatic TLS, and Elixir-native clustering"
url = "https://fly.io"
version = "Latest"
icon = "flyio"
color = "purple"
+++

## Overview

[Fly.io](@/glossary/fly-io.md) is the deployment platform for the Prismatic Platform's production and staging environments. It provides globally distributed application hosting with automatic [TLS](@/glossary/tls.md), private networking, and native support for [BEAM](@/glossary/beam.md) clustering -- enabling the platform to run distributed [Elixir](@/glossary/elixir.md) nodes across multiple regions with transparent inter-node communication.

The Prismatic Platform runs on Fly.io at `prismatic.fly.dev` (production) and `prismatic-staging.fly.dev` (staging). Fly's support for BEAM distribution means the platform's [OTP](@/glossary/otp.md) applications can form clusters across regions, sharing agent state and real-time events through Distributed Erlang with zero additional infrastructure.

Fly.io's Machines API enables the platform to scale dynamically -- spinning up additional compute for intensive security scanning operations and scaling down during quiet periods, optimizing cost while maintaining responsiveness.

## Key Features

- **BEAM Clustering**: Native Distributed Erlang support across regions
- **Global Distribution**: Deploy to 30+ regions worldwide
- **Automatic TLS**: Free SSL certificates with automatic renewal
- **Private Networking**: WireGuard-encrypted inter-machine communication
- **Machines API**: Programmatic VM management for auto-scaling
- **Volume Storage**: Persistent NVMe-backed storage volumes

## Platform Integration

Fly.io hosts the platform with BEAM-native clustering.

```elixir
# Fly.io release configuration
defmodule PrismaticWeb.Release do
  def start do
    # Connect to other Fly.io machines for clustering
    topologies = [
      fly6pn: [
        strategy: Cluster.Strategy.DNSPoll,
        config: [
          polling_interval: 5_000,
          query: System.get_env("FLY_APP_NAME") <> ".internal",
          node_basename: System.get_env("FLY_APP_NAME")
        ]
      ]
    ]

    {:ok, _} = Supervisor.start_link(
      [{Cluster.Supervisor, [topologies, [name: Prismatic.ClusterSupervisor]]}],
      strategy: :one_for_one
    )
  end
end
```

## Configuration

```toml
# fly.toml
app = "prismatic"
primary_region = "fra"

[build]
  dockerfile = "Dockerfile"

[env]
  PHX_HOST = "prismatic.fly.dev"
  PORT = "8080"
  RELEASE_COOKIE = "prismatic-cluster-cookie"

[http_service]
  internal_port = 8080
  force_https = true
  auto_stop_machines = true
  auto_start_machines = true
```

## Related Technologies

- [Docker](@/technologies/docker.md) - Container builds for Fly
- [GitLab CI/CD](@/technologies/gitlab-ci.md) - Deployment pipeline
- [Nginx](@/technologies/nginx.md) - Edge routing
- [SSL/TLS](@/technologies/ssl-tls.md) - Automatic certificates

## Related Apps

- All production Prismatic Platform services deploy to Fly.io
