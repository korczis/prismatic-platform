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

Docker provides containerization for the Prismatic Platform, ensuring consistent environments across development, testing, staging, and production. The platform uses multi-stage Docker builds to create minimal production images that include only the compiled BEAM release, significantly reducing attack surface and deployment size.

The Prismatic Platform's Docker configuration handles the complexity of building an Elixir umbrella application with 90 apps, native dependencies, and multiple service integrations. Multi-stage builds separate compilation (with dev tools, compilers, and build dependencies) from the final runtime image (Alpine Linux with only BEAM runtime).

Docker Compose orchestrates the platform's local development environment, spinning up PostgreSQL, Redis, Meilisearch, KuzuDB, and Ollama alongside the Elixir application for a complete development stack.

## Key Features

- **Multi-Stage Builds**: Separate build and runtime stages for minimal images
- **Layer Caching**: Efficient rebuild with dependency layer caching
- **Compose**: Multi-service orchestration for local development
- **Health Checks**: Container health monitoring for orchestration
- **Volume Mounts**: Persistent data storage across container restarts
- **Networking**: Service discovery and inter-container communication

## Platform Integration

Docker packages the platform for consistent deployment.

```dockerfile
# Multi-stage Dockerfile for Prismatic Platform
FROM elixir:1.19-otp-27-alpine AS build
RUN apk add --no-cache git build-base
WORKDIR /app
COPY mix.exs mix.lock ./
COPY apps/*/mix.exs apps/*/
RUN mix deps.get --only prod
RUN MIX_ENV=prod mix deps.compile
COPY . .
RUN MIX_ENV=prod mix release

FROM alpine:3.19 AS runtime
RUN apk add --no-cache libstdc++ openssl ncurses-libs
COPY --from=build /app/_build/prod/rel/prismatic /app
EXPOSE 4000
CMD ["/app/bin/prismatic", "start"]
```

## Configuration

```yaml
# docker-compose.yml excerpt
services:
  prismatic:
    build: .
    ports: ["4000:4000"]
    depends_on: [postgres, redis, meilisearch]
  postgres:
    image: timescale/timescaledb:latest-pg16
    volumes: [pgdata:/var/lib/postgresql/data]
  redis:
    image: redis:7-alpine
  meilisearch:
    image: getmeili/meilisearch:v1.6
```

## Related Technologies

- [Fly.io](@/technologies/flyio.md) - Production deployment platform
- [GitLab CI/CD](@/technologies/gitlab-ci.md) - Build pipeline
- [Nginx](@/technologies/nginx.md) - Reverse proxy

## Related Apps

- All 90 Prismatic Platform applications are containerized
