+++
title = "Release"
weight = 12
[extra]
category = "infrastructure"
description = "OTP release packaging that bundles compiled application, ERTS runtime, and configuration into a self-contained deployable unit."
related_terms = ["docker", "fly-io", "hot-code-reload", "mix", "beam", "supervisor", "endpoint", "cluster"]
+++

## Definition

An OTP Release is a self-contained, deployable package that bundles a compiled Elixir/Erlang application together with the Erlang Runtime System (ERTS), all compiled dependencies, boot scripts, and configuration into a single directory that can run on a target machine without requiring Elixir, Erlang, or any development tools to be installed. Releases are the standard production deployment artifact for [BEAM](@/glossary/beam.md) applications, analogous to Docker images for containerized services or JARs for Java applications, but with the unique addition of including the entire runtime system.

The `mix release` command (introduced in Elixir 1.9) handles the release assembly process: compiling all applications and their dependencies to BEAM bytecode, copying the ERTS from the build machine, generating boot scripts that define the startup order based on the application dependency graph, and creating wrapper scripts for start, stop, remote console, and health check operations. The resulting release directory is hermetic -- it contains everything needed to run, making it ideal for deployment to bare-metal servers, virtual machines, or [Docker](@/glossary/docker.md) containers.

Releases support runtime configuration through `config/runtime.exs`, which is evaluated at boot time (not compile time), enabling the same release artifact to be deployed to different environments by varying environment variables. This separation of build artifact from environment configuration is a key principle of the twelve-factor app methodology and is essential for CI/CD pipelines that build once and deploy to staging and production sequentially.

## Implementation in Prismatic Platform

The Prismatic Platform builds releases for deployment to [Fly.io](@/glossary/fly-io.md) via multi-stage Docker containers. The umbrella application produces a single release named `prismatic` containing all 90 apps with their [supervision trees](@/glossary/supervisor.md). Runtime configuration loads environment variables for database URLs, API keys, secret key bases, [cluster](@/glossary/cluster.md) settings, and feature flags through `config/runtime.exs`. The CI/CD pipeline in GitLab builds the release artifact, runs the full test suite against it, and deploys to staging before production.

The release includes custom boot scripts in the `rel/` directory for health checks, database migrations, and seed data loading. The `rel/overlays` directory contains runtime files that are copied into the release directory, including the Fly.io process manifest and custom vm.args for BEAM VM tuning (scheduler count, process limit, atom table size).

## Release Assembly Process

The release build follows a deterministic pipeline:

```
Source Code (90 apps)
      |
      v
  mix compile --warnings-as-errors
      |  All .ex files compiled to .beam bytecode
      v
  mix release prismatic
      |  1. Resolve application dependency graph
      |  2. Copy compiled .beam files
      |  3. Copy ERTS from build machine
      |  4. Generate boot scripts (.script, .boot)
      |  5. Copy config/runtime.exs
      |  6. Apply rel/overlays
      |  7. Generate start/stop scripts
      v
  _build/prod/rel/prismatic/
      |-- bin/prismatic       # Start/stop/remote_console scripts
      |-- lib/                # Compiled application .beam files
      |-- erts-*/             # Erlang Runtime System
      |-- releases/
      |     |-- 0.1.0/
      |     |     |-- start.boot    # Boot script
      |     |     |-- sys.config    # Compile-time config
      |     |     |-- runtime.exs   # Runtime config
      |     |     |-- vm.args       # BEAM VM arguments
      |-- tmp/                # Runtime temporary files
```

## Release Configuration

```elixir
# mix.exs release configuration
def project do
  [
    releases: [
      prismatic: [
        include_executables_for: [:unix],
        applications: [runtime_tools: :permanent],
        steps: [:assemble, :tar],
        cookie: "prismatic_cookie_#{Mix.env()}"
      ]
    ]
  ]
end
```

| Configuration | Location | Evaluated At | Use Case |
|--------------|----------|-------------|----------|
| **config/config.exs** | Source | Compile time | Default values, static config |
| **config/prod.exs** | Source | Compile time | Production-specific defaults |
| **config/runtime.exs** | Release | Boot time | Environment-specific values |
| **rel/vm.args.eex** | Release | Boot time | BEAM VM tuning parameters |
| **rel/env.sh.eex** | Release | Boot time | Shell environment setup |

### Runtime Configuration

```elixir
# config/runtime.exs -- evaluated at release boot time
import Config

config :prismatic, PrismaticStorage.Repo,
  url: System.fetch_env!("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE", "20"))

config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: System.fetch_env!("PHX_HOST"), port: 443, scheme: "https"],
  http: [
    ip: {0, 0, 0, 0, 0, 0, 0, 0},
    port: String.to_integer(System.get_env("PORT", "4000"))
  ],
  secret_key_base: System.fetch_env!("SECRET_KEY_BASE")

# Cluster configuration for distributed BEAM nodes
config :prismatic, :cluster,
  topologies: [
    fly6pn: [
      strategy: Cluster.Strategy.DNSPoll,
      config: [
        query: System.get_env("FLY_APP_NAME", "prismatic") <> ".internal",
        node_basename: System.get_env("FLY_APP_NAME", "prismatic")
      ]
    ]
  ]
```

### VM Arguments

```
# rel/vm.args.eex -- BEAM VM tuning
## Name and cookie
-name <%= release.name %>@${FLY_PRIVATE_IP:-127.0.0.1}
-setcookie ${RELEASE_COOKIE}

## Process limits
+P 1048576    # Maximum processes (1M for agent-heavy workload)
+Q 65536      # Maximum ports

## Scheduler configuration
+S ${SCHEDULERS:-4}:${SCHEDULERS:-4}
+SDcpu ${SCHEDULERS:-4}:${SCHEDULERS:-4}

## Memory
+MBas aobf    # Allocator: address order best fit
+MHas aobf
+MMmcs 30     # Max cached segments

## Distribution
-proto_dist inet6_tcp
```

## Docker Multi-Stage Build

The release is built inside a multi-stage Docker build for minimal image size:

```dockerfile
# Stage 1: Build
FROM hexpm/elixir:1.19.0-erlang-27.0-debian-bookworm AS builder

WORKDIR /app
ENV MIX_ENV=prod

COPY mix.exs mix.lock ./
COPY config config
COPY apps apps

RUN mix deps.get --only prod && \
    mix deps.compile && \
    mix compile --warnings-as-errors && \
    mix release prismatic

# Stage 2: Runtime (minimal image)
FROM debian:bookworm-slim AS runner

RUN apt-get update -y && \
    apt-get install -y libstdc++6 openssl libncurses5 locales && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=builder /app/_build/prod/rel/prismatic ./

ENV PHX_HOST=prismatic-prod.fly.dev
ENV PORT=4000

CMD ["bin/prismatic", "start"]
```

| Build Stage | Base Image | Size | Contents |
|------------|-----------|------|----------|
| **Builder** | hexpm/elixir (1.2GB) | ~2GB with deps | Full toolchain + compiled release |
| **Runner** | debian:bookworm-slim (80MB) | ~150MB | ERTS + compiled BEAM files only |

## Release Operations

The release binary supports several operational commands:

| Command | Purpose | Example |
|---------|---------|---------|
| `bin/prismatic start` | Start in foreground | Production entry point |
| `bin/prismatic start_iex` | Start with IEx shell | Development/debugging |
| `bin/prismatic daemon` | Start as background daemon | Traditional deployment |
| `bin/prismatic stop` | Stop running instance | Graceful shutdown |
| `bin/prismatic remote` | Connect IEx to running node | Live debugging |
| `bin/prismatic rpc` | Execute function on running node | Health checks, migrations |
| `bin/prismatic eval` | Execute one-off command | Database migrations |
| `bin/prismatic pid` | Get OS PID of running instance | Process management |

```bash
# Run database migrations at deploy time
bin/prismatic eval "PrismaticStorage.Release.migrate()"

# Remote shell into production for debugging
bin/prismatic remote

# Health check via RPC
bin/prismatic rpc "PrismaticWeb.HealthCheck.status()"
```

## Hot Code Reload

While [hot code reload](@/glossary/hot-code-reload.md) is a BEAM capability, modern Elixir releases favor immutable deployments (build new release, deploy, restart) over in-place upgrades:

| Approach | Method | Risk | Use Case |
|----------|--------|------|----------|
| **Immutable Deploy** | Build new release, replace old | Low (rollback = deploy previous) | Standard production |
| **Hot Upgrade** | `mix release --upgrade` with appups | Medium (state migration required) | Zero-downtime critical |
| **Rolling Restart** | Deploy to nodes sequentially | Low (nodes restart independently) | Clustered deployments on Fly.io |

The Prismatic Platform uses rolling restarts on Fly.io -- new release images are deployed to instances one at a time, maintaining availability through the load balancer while each instance restarts with the new code.

## Deployment Pipeline

```
git push --> GitLab CI Pipeline
                |
                v
            Build Stage: mix compile --warnings-as-errors
                |
                v
            Test Stage: mix test --cover
                |
                v
            Quality Stage: mix quality.gates
                |
                v
            Release Stage: mix release prismatic
                |
                v
            Docker Stage: docker build --tag registry/prismatic:$TAG
                |
                v
            Deploy Staging: fly deploy --app prismatic-staging
                |
                v
            Verify Staging: health checks + smoke tests
                |
                v
            Deploy Production: fly deploy --app prismatic
```

## Related Terms

- [Docker](@/glossary/docker.md) - Container packaging for release deployment
- [Fly.io](@/glossary/fly-io.md) - Production hosting platform for releases
- [Hot Code Reload](@/glossary/hot-code-reload.md) - BEAM capability for live code updates
- [Mix](@/glossary/mix.md) - Build tool that assembles releases
- [BEAM](@/glossary/beam.md) - Runtime system bundled in releases (ERTS)
- [Supervisor](@/glossary/supervisor.md) - OTP process hierarchy started by release boot scripts
- [Endpoint](@/glossary/endpoint.md) - Phoenix web server started during release boot
- [Cluster](@/glossary/cluster.md) - Multi-node configuration via release runtime.exs
- [Hex](@/glossary/hex.md) - Package manager whose deps are compiled into releases
- [Observability](@/glossary/observability.md) - Monitoring infrastructure for deployed releases

## See Also

- [Architecture](@/architecture/_index.md) - Deployment and release architecture
- [Technologies](@/technologies/_index.md) - Infrastructure and hosting stack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)