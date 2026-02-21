+++
title = "Docker"
weight = 12
[extra]
category = "infrastructure"
description = "Container runtime platform used for packaging, distributing, and running Prismatic Platform releases in isolated environments."
related_terms = ["release", "fly-io", "gitlab-ci", "cluster"]
+++

## Definition

Docker is a container platform that packages applications and their dependencies into standardized, portable units called containers. Each container runs in an isolated environment with its own filesystem, network stack, and process tree, while sharing the host operating system's kernel. This approach provides the isolation benefits of virtual machines at a fraction of the resource overhead, enabling consistent deployment across development, testing, staging, and production environments.

Docker images are built from Dockerfiles -- declarative recipes that specify the base operating system, installed dependencies, compiled application code, and runtime configuration. Images use a layered filesystem (Union FS) where each instruction in the Dockerfile creates a new layer that is cached independently. This layer caching is the key to fast incremental builds: when a layer's inputs have not changed, Docker reuses the cached version rather than rebuilding it.

For the Prismatic Platform, Docker serves as the critical bridge between development and production. The same [BEAM](@/glossary/beam.md) release that runs on a developer's machine runs identically inside a Docker container deployed to [Fly.io](@/glossary/fly-io.md). This eliminates the "works on my machine" class of deployment bugs and ensures that the CI/CD pipeline tests exactly the same artifact that will run in production.

## Multi-Stage Dockerfile Architecture

The Prismatic Platform uses a multi-stage Dockerfile that separates build-time dependencies from the minimal runtime environment. Multi-stage builds are essential for Elixir applications because the build toolchain (Erlang, Elixir, Node.js for asset compilation) is significantly larger than the runtime requirements (just the Erlang runtime and the compiled release).

### Stage Overview

| Stage | Base Image | Purpose | Approximate Size |
|-------|------------|---------|-----------------|
| **1. Build dependencies** | Debian Trixie | Install Erlang, Elixir, build tools, fetch Hex/npm dependencies | ~800MB |
| **2. Compile** | (continues from stage 1) | Compile Elixir code, build assets, create OTP release | ~1.2GB |
| **3. Asset compilation** | Node.js (slim) | Compile TailwindCSS, JavaScript bundles, static assets | ~400MB |
| **4. Runtime** | Debian Trixie (slim) | Minimal image with only the compiled release and runtime deps | ~120MB |

```dockerfile
# Stage 1: Build dependencies
FROM hexpm/elixir:1.19.0-erlang-27.2-debian-trixie-slim AS build

RUN apt-get update && apt-get install -y git build-essential

WORKDIR /app

# Install Hex and Rebar (cached unless mix.exs changes)
RUN mix local.hex --force && mix local.rebar --force

# Copy dependency manifests first (maximizes cache hits)
COPY mix.exs mix.lock ./
COPY apps/*/mix.exs apps/*/
COPY config config

ENV MIX_ENV=prod

# Fetch and compile dependencies (cached unless mix.lock changes)
RUN mix deps.get --only prod
RUN mix deps.compile

# Stage 2: Compile application
COPY apps apps
COPY lib lib
COPY priv priv

RUN mix compile --warnings-as-errors
RUN mix release prismatic

# Stage 3: Asset compilation
FROM node:20-slim AS assets

WORKDIR /app
COPY --from=build /app/apps/prismatic_web/assets ./assets
RUN cd assets && npm ci && npx tailwindcss -i css/app.css -o ../priv/static/assets/app.css --minify

# Stage 4: Minimal runtime image
FROM debian:trixie-slim AS runtime

RUN apt-get update && apt-get install -y libstdc++6 openssl libncurses5 locales \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //' /etc/locale.gen && locale-gen
ENV LANG=en_US.UTF-8

# Create non-root user
RUN useradd --create-home --shell /bin/bash prismatic
USER prismatic
WORKDIR /home/prismatic/app

# Copy only the compiled release from the build stage
COPY --from=build --chown=prismatic:prismatic /app/_build/prod/rel/prismatic ./
COPY --from=assets --chown=prismatic:prismatic /app/priv/static ./lib/prismatic_web-*/priv/static

ENTRYPOINT ["bin/prismatic"]
CMD ["start"]
```

## BuildKit Cache Mounts

The Prismatic Platform leverages Docker BuildKit's cache mount feature to dramatically accelerate incremental builds. Cache mounts persist directories across builds without including them in the final image layer:

```dockerfile
# Cache Hex packages across builds
RUN --mount=type=cache,target=/root/.hex \
    --mount=type=cache,target=/root/.cache/rebar3 \
    mix deps.get --only prod

# Cache compiled dependencies
RUN --mount=type=cache,target=/app/_build/prod/lib \
    mix deps.compile

# Cache npm packages
RUN --mount=type=cache,target=/root/.npm \
    npm ci
```

| Cache Target | Contents | Impact |
|-------------|----------|--------|
| `/root/.hex` | Downloaded Hex packages | Avoids re-downloading unchanged dependencies |
| `/root/.cache/rebar3` | Rebar3 cache (Erlang deps) | Avoids rebuilding Erlang NIF packages |
| `/app/_build/prod/lib` | Compiled dependency beams | Avoids recompiling unchanged libraries |
| `/root/.npm` | npm package cache | Avoids re-downloading Node.js packages |

With BuildKit caches, incremental builds (application code changes only) complete in 30-60 seconds, compared to 5-10 minutes for cold builds.

## Layer Caching Strategy

Docker builds are optimized by ordering Dockerfile instructions from least-frequently-changed to most-frequently-changed:

```
COPY mix.exs mix.lock ./          # Changes rarely (dependency updates)
COPY apps/*/mix.exs apps/*/       # Changes rarely (new apps, dep changes)
COPY config config                 # Changes occasionally
RUN mix deps.get && mix deps.compile  # Cached unless above changed
COPY apps apps                     # Changes frequently (application code)
COPY lib lib                       # Changes frequently
RUN mix compile                    # Must rebuild when code changes
RUN mix release                    # Must rebuild when code changes
```

This ordering ensures that the expensive dependency download and compilation steps are cached on most builds, and only the fast application compilation step runs when source code changes.

## Security Hardening

The Prismatic Platform's Docker images follow security best practices:

| Practice | Implementation | Rationale |
|----------|---------------|-----------|
| **Non-root execution** | `USER prismatic` | Limits impact of container escape vulnerabilities |
| **Minimal base image** | `debian:trixie-slim` | Reduces attack surface by eliminating unnecessary packages |
| **No build tools in runtime** | Multi-stage build | Build tools (gcc, make, git) not present in production image |
| **Read-only filesystem** | `--read-only` flag at deploy | Prevents runtime filesystem modification |
| **No secrets in image** | Environment variables via [Fly.io](@/glossary/fly-io.md) | Secrets injected at runtime, never baked into layers |
| **Health checks** | `HEALTHCHECK` instruction | Enables orchestrator to detect unhealthy containers |
| **.dockerignore** | Excludes `.git`, `_build`, `node_modules`, `.env` | Prevents sensitive or unnecessary files from entering build context |

## Docker Compose for Development

The development environment uses Docker Compose to orchestrate the platform's external dependencies:

```yaml
services:
  postgres:
    image: timescale/timescaledb:latest-pg16
    environment:
      POSTGRES_USER: prismatic
      POSTGRES_PASSWORD: prismatic
      POSTGRES_DB: prismatic_dev
    ports:
      - "5432:5432"
    volumes:
      - pgdata:/var/lib/postgresql/data

  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"

  meilisearch:
    image: getmeili/meilisearch:v1.11
    environment:
      MEILI_NO_ANALYTICS: "true"
    ports:
      - "7700:7700"

  kuzudb:
    image: kuzudb/kuzu:latest
    ports:
      - "8000:8000"

volumes:
  pgdata:
```

This Compose configuration starts [PostgreSQL](@/glossary/postgresql.md) (with [TimescaleDB](@/glossary/timescaledb.md)), [Redis](@/glossary/redis.md), Meilisearch, and KuzuDB as containerized services, providing development parity with the production infrastructure.

## CI/CD Integration

The GitLab CI/CD pipeline uses Docker for building, testing, and deploying the platform:

| Stage | Docker Usage |
|-------|-------------|
| **Build** | Build production Docker image with multi-stage Dockerfile |
| **Test** | Run `mix test` inside the build image against Compose services |
| **Lint** | Run `mix compile --warnings-as-errors`, `mix credo`, `mix dialyzer` inside image |
| **Push** | Tag and push image to container registry |
| **Deploy** | Deploy image to [Fly.io](@/glossary/fly-io.md) staging/production |

```bash
# CI build command
docker build --target runtime -t registry.gitlab.com/korczis/prismatic:$CI_COMMIT_SHA .

# CI test command
docker run --rm --network host registry.gitlab.com/korczis/prismatic:$CI_COMMIT_SHA eval "mix test"
```

## Implementation in Prismatic Platform

Docker is the deployment artifact format for the entire Prismatic Platform. Every [release](@/glossary/release.md) is packaged into a Docker image, tested in CI, and deployed to [Fly.io](@/glossary/fly-io.md). The production image contains:

- The compiled OTP release (Erlang runtime + all 90 applications)
- Compiled static assets ([TailwindCSS](@/glossary/tailwindcss.md), JavaScript)
- Runtime configuration via environment variables
- Health check endpoints for container orchestration
- Non-root user for security

The staging environment (`prismatic-staging.fly.dev`) receives automatic deployments on merge to main, while production (`prismatic-prod.fly.dev`) requires manual approval, both using the same Docker image to ensure deployment consistency.

## Best Practices

**Use Multi-Stage Builds**: Separate build-time dependencies from runtime to minimize production image size. The Prismatic Platform's runtime image is approximately 120MB compared to the 1.2GB build image.

**Order Layers by Change Frequency**: Place rarely-changed layers (dependency manifests) before frequently-changed layers (application code) to maximize Docker layer cache hits.

**Run as Non-Root**: Create a dedicated user for the application process. Never run BEAM releases as root inside containers.

**Use BuildKit Cache Mounts**: Cache Hex packages, npm modules, and compiled dependencies across builds using BuildKit mount features to reduce incremental build times from minutes to seconds.

**Keep Secrets Out of Images**: Never bake secrets, API keys, or credentials into Docker layers. Inject them at runtime through environment variables via the deployment platform.

## Use Cases

- **Production Deployment**: Packaging OTP releases into Docker images for deployment to Fly.io with staging and production environments
- **CI/CD Testing**: Running the full test suite, linting, and Dialyzer analysis inside Docker containers for environment consistency
- **Development Dependencies**: Running PostgreSQL, Redis, Meilisearch, and KuzuDB as Docker Compose services for development parity with production
- **Reproducible Builds**: Ensuring identical build artifacts regardless of the developer's local environment through containerized compilation

## Related Concepts

- [Release](@/glossary/release.md) - OTP release packaged inside Docker containers
- [Fly.io](@/glossary/fly-io.md) - Deployment platform running Docker containers as Firecracker VMs
- [Cluster](@/glossary/cluster.md) - Multiple Docker containers forming Erlang distribution cluster
- [BEAM](@/glossary/beam.md) - Virtual machine running inside Docker containers
- [Mix](@/glossary/mix.md) - Build tool producing releases packaged into Docker images
- [PostgreSQL](@/glossary/postgresql.md) - Database running as Docker Compose service in development
- [Redis](@/glossary/redis.md) - Cache layer running as Docker Compose service
- [TailwindCSS](@/glossary/tailwindcss.md) - CSS framework compiled during Docker image build
- [Phoenix](@/glossary/phoenix.md) - Web framework deployed via Docker containers
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Data encryption for Docker volumes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
- [Distributed System](@/glossary/distributed-system.md) - Multi-container distributed deployment
- [Observability](@/glossary/observability.md) - Container health monitoring and logging

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)