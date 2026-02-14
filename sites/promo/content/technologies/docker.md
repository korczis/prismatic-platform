+++
title = "Docker"
weight = 50
[extra]
category = "infrastructure"
description = "Container platform for consistent development, testing, and deployment environments"
url = "https://www.docker.com"
version = "25+"
icon = "docker"
color = "blue"
+++

## Overview

Docker provides containerization for the Prismatic Platform, ensuring consistent environments across development, testing, staging, and production. The platform uses multi-stage Docker builds to create minimal production images that include only the compiled [BEAM](@/glossary/beam.md) [release](@/glossary/release.md), significantly reducing [attack surface](@/glossary/attack-surface.md) and deployment size.

The Prismatic Platform's Docker configuration handles the complexity of building an [Elixir](@/glossary/elixir.md) [umbrella application](@/glossary/umbrella-application.md) with 90 apps, native NIF dependencies (including [KuzuDB](@/technologies/kuzudb.md) bindings), and multiple service integrations. Multi-stage builds separate compilation (with dev tools, compilers, and build dependencies) from the final runtime image (Alpine Linux with only the BEAM runtime and system libraries), resulting in production images under 100MB despite the platform's scale.

Docker Compose orchestrates the platform's local development environment, spinning up [PostgreSQL](@/technologies/postgresql.md), [Redis](@/technologies/redis.md), [Meilisearch](@/technologies/meilisearch.md), KuzuDB, and [Ollama](@/technologies/ollama.md) alongside the Elixir application for a complete development stack that mirrors production. A single `docker compose up` gives any developer a fully operational platform instance.

## Key Features

- **Multi-Stage Builds**: Separate build and runtime stages, keeping final images minimal and secure
- **Layer Caching**: Efficient rebuilds by caching dependency layers -- only recompiled when `mix.exs` or `mix.lock` change
- **Compose**: Multi-service orchestration for local development with health checks and dependency ordering
- **Health Checks**: Container health monitoring that [Fly.io](@/technologies/flyio.md) uses for rolling deployments
- **Volume Mounts**: Persistent data storage for PostgreSQL and Meilisearch across container restarts
- **Networking**: Service discovery via Docker DNS, allowing containers to reach each other by service name
- **BuildKit**: Parallel layer building and cache mounts for faster CI builds

## Platform Integration

Docker packages the platform for consistent deployment. The Dockerfile uses three stages: dependencies, compilation, and runtime.

```dockerfile
# Stage 1: Dependencies
FROM elixir:1.19-otp-27-alpine AS deps
RUN apk add --no-cache git build-base
WORKDIR /app

ENV MIX_ENV=prod
COPY mix.exs mix.lock ./
COPY apps/*/mix.exs apps/*/
RUN mix deps.get --only prod && mix deps.compile

# Stage 2: Compile application
FROM deps AS build
COPY config config/
COPY apps apps/
COPY priv priv/
RUN mix compile --warnings-as-errors
RUN mix phx.digest
RUN mix release prismatic

# Stage 3: Minimal runtime image
FROM alpine:3.19 AS runtime
RUN apk add --no-cache libstdc++ openssl ncurses-libs

WORKDIR /app
COPY --from=build /app/_build/prod/rel/prismatic ./

ENV PHX_SERVER=true
EXPOSE 4000
HEALTHCHECK --interval=30s --timeout=5s \
  CMD wget -qO- http://localhost:4000/health || exit 1

CMD ["/app/bin/prismatic", "start"]
```

Docker Compose defines the full development stack with service dependencies and persistent volumes:

```yaml
# docker-compose.yml
services:
  prismatic:
    build: .
    ports:
      - "4000:4000"
      - "4004:4004"
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_started
      meilisearch:
        condition: service_started
    environment:
      - DATABASE_URL=ecto://postgres:postgres@postgres/prismatic_dev
      - REDIS_URL=redis://redis:6379
      - MEILI_URL=http://meilisearch:7700

  postgres:
    image: timescale/timescaledb:latest-pg16
    volumes:
      - pgdata:/var/lib/postgresql/data
    environment:
      POSTGRES_PASSWORD: postgres
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 5s

  redis:
    image: redis:7-alpine
    volumes:
      - redisdata:/data

  meilisearch:
    image: getmeili/meilisearch:v1.6
    volumes:
      - meilidata:/meili_data
    environment:
      MEILI_ENV: development

  ollama:
    image: ollama/ollama:latest
    volumes:
      - ollamadata:/root/.ollama

volumes:
  pgdata:
  redisdata:
  meilidata:
  ollamadata:
```

## Configuration

The `.dockerignore` file excludes development artifacts, keeping the build context small and preventing secrets from leaking into the image.

```
# .dockerignore
_build/
deps/
.git/
.env*
node_modules/
priv/plts/
*.secret.exs
```

## Best Practices

- **Never run as root** -- add a non-root user in the runtime stage for defense-in-depth
- **Pin base image versions** -- use `alpine:3.19` not `alpine:latest` to ensure reproducible builds
- **Use `--warnings-as-errors` in the build stage** -- catch compilation warnings before they reach production
- **Cache dependency layers** -- copy `mix.exs` and `mix.lock` before application code so dependency changes trigger rebuilds independently
- **Add health checks** -- the `HEALTHCHECK` instruction enables orchestrators to detect unhealthy containers and replace them
- **Use `.dockerignore`** -- prevent `.env` files, `.git` history, and build artifacts from inflating the build context

## Related Technologies

- [Fly.io](@/technologies/flyio.md) - Production deployment platform that builds and runs Docker images
- [GitLab CI/CD](@/technologies/gitlab-ci.md) - CI pipeline that builds Docker images on every push
- [Nginx](@/technologies/nginx.md) - Reverse proxy container in the production stack
- [PostgreSQL](@/technologies/postgresql.md) - Database container in the development stack

## Related Apps

- All 90 Prismatic Platform applications are containerized in a single umbrella release
- [prismatic_api](@/apps/prismatic-api.md) - [API gateway](@/glossary/api-gateway.md) exposed on port 4004
- [prismatic_web](@/apps/prismatic-web.md) - Main web application exposed on port 4000
