+++
title = "Parity"
weight = 50
[extra]
description = "The practice of maintaining equivalent configurations across development, staging, and production environments to prevent deployment surprises."
category = "devops"
related_terms = ["docker", "deployment", "environment", "twelve-factor"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["parity", "environment parity", "dev-prod parity", "twelve-factor", "DevOps", "glossary", "Prismatic Platform"]
tags = ["glossary", "devops"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Parity - Prismatic Platform"
+++

## Definition & Overview

Environment parity (often called dev/prod parity) is the practice of keeping development, staging, and production environments as similar as possible in their configuration, infrastructure, backing services, and runtime behavior. The Twelve-Factor App methodology identifies this as factor X, emphasizing that gaps between environments are a major source of bugs that appear in production but cannot be reproduced in development.

Three types of gaps create environment drift. Time gaps: code sits in staging for weeks before reaching production. Personnel gaps: developers write code, separate operations staff deploy it. Tool gaps: development uses SQLite while production uses PostgreSQL, or development uses an in-memory queue while production uses RabbitMQ. Each gap introduces opportunities for bugs that only manifest in the production configuration.

The Prismatic Platform pursues strong environment parity through several mechanisms. Docker containers ensure the same OS, Elixir/Erlang versions, and system libraries across all environments. PostgreSQL is used in development, staging, and production (never SQLite or in-memory substitutes). The same ETS-based registries, Tesla HTTP clients, and Phoenix configurations run everywhere, with environment-specific differences limited to connection strings, API keys, and feature flags.

## Technical Deep Dive

Achieving parity requires discipline across multiple dimensions. Runtime parity means using the same language version, VM configuration, and dependency versions everywhere. The platform pins Elixir (1.19+) and Erlang versions in `.tool-versions` and the Dockerfile, ensuring identical BEAM behavior. Service parity means using the same backing services (database, cache, search) in all environments. The platform uses PostgreSQL everywhere, with environment-specific configuration only for connection parameters. Configuration parity means the same configuration mechanisms (environment variables via `config/runtime.exs`) across all environments.

The OTP release system contributes to parity by producing the same binary artifact that runs in all environments. The release is built once in CI and promoted through staging to production, ensuring no compilation differences between environments. Runtime behavior differences are controlled exclusively through environment variables, evaluated at startup by `config/runtime.exs`.

```elixir
# config/runtime.exs - Environment-agnostic configuration
# The SAME code runs in dev, staging, and production
import Config

# Database - same PostgreSQL everywhere, different connection strings
database_url =
  System.get_env("DATABASE_URL") ||
    "postgres://postgres:postgres@localhost/prismatic_#{config_env()}"

config :prismatic, PrismaticDd.Repo,
  url: database_url,
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
  ssl: config_env() == :prod

# Web server - same Phoenix config, different ports
port = String.to_integer(System.get_env("PORT") || "4000")

config :prismatic_web, PrismaticWeb.Endpoint,
  http: [port: port],
  server: true

# OSINT API keys - same adapter code, different credentials
config :prismatic_osint_core,
  shodan_api_key: System.get_env("SHODAN_API_KEY"),
  virustotal_api_key: System.get_env("VIRUSTOTAL_API_KEY")

# Feature flags - same code paths, different activation
config :prismatic,
  feature_flags: %{
    perimeter_scanning: System.get_env("ENABLE_PERIMETER_SCAN") == "true",
    dd_auto_refresh: System.get_env("ENABLE_DD_AUTO_REFRESH") == "true"
  }
```

Docker provides OS-level parity. The multi-stage Dockerfile builds the release on the same base image used in production, eliminating discrepancies in system libraries, SSL certificates, DNS resolution, and timezone handling. Development uses `docker-compose` to provide the same PostgreSQL, Redis, and Meilisearch versions as production.

```dockerfile
# Same base for build and runtime
ARG ELIXIR_VERSION=1.19.0
ARG OTP_VERSION=27.0
ARG DEBIAN_VERSION=bookworm-20240130-slim

# Build stage
FROM hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION} AS build
# ... build release ...

# Runtime stage - minimal, same base OS
FROM debian:${DEBIAN_VERSION}
RUN apt-get update -y && apt-get install -y libstdc++6 openssl libncurses5 locales
COPY --from=build /app/_build/prod/rel/prismatic ./
CMD ["bin/prismatic", "start"]
```

## Architecture & Implementation

The platform's parity strategy is enforced at three levels. Infrastructure parity is maintained through Docker and infrastructure-as-code (Fly.io configuration files). Application parity is maintained through the OTP release system and environment variable-based configuration. Data parity is maintained through database migrations (same schema in all environments) and seed data (representative test data in staging that mirrors production patterns without containing real user data).

One deliberate parity deviation exists: the ETS/Horde backend selection. Development uses ETS (single-node, simpler debugging), while production can use Horde (distributed, multi-node). The `Registry.Behaviour` trait in PrismaticSupervisor abstracts this difference behind a common interface, so application code is identical regardless of the backend. This is a controlled deviation documented in the architecture.

Testing parity is achieved through the `DataCase` test helper that configures Ecto sandbox with the same PostgreSQL database (not an in-memory alternative), Tesla test adapters that validate the same HTTP contract as production clients, and integration tests that exercise the full Phoenix pipeline including plugs, authentication, and error handling.

## Usage in Prismatic Platform

Environment-agnostic module design:

```elixir
defmodule PrismaticOsintCore.HttpClient do
  @moduledoc """
  Environment-agnostic HTTP client configuration.
  Same Tesla middleware stack in all environments,
  differing only in timeout values and retry counts.
  """

  @spec build_client(keyword()) :: Tesla.Client.t()
  def build_client(opts \\ []) do
    base_url = Keyword.fetch!(opts, :base_url)

    middleware = [
      {Tesla.Middleware.BaseUrl, base_url},
      Tesla.Middleware.JSON,
      {Tesla.Middleware.Timeout, timeout: timeout()},
      {Tesla.Middleware.Retry, delay: 1_000, max_retries: max_retries()},
      {Tesla.Middleware.Logger, log_level: :debug}
    ]

    Tesla.client(middleware)
  end

  # Same code, different configuration values per environment
  defp timeout do
    Application.get_env(:prismatic_osint_core, :http_timeout, 30_000)
  end

  defp max_retries do
    Application.get_env(:prismatic_osint_core, :http_max_retries, 3)
  end
end
```

Environment parity is a continuous discipline rather than a one-time achievement. The platform's CI pipeline validates parity by building the same Docker image used in production and running the full test suite against it, catching environment-specific issues before they reach staging or production.

## Cross-References

- [Docker](@/glossary/docker.md) - Containerization providing OS-level parity
- [OTP Release](@/glossary/otp-release.md) - Build artifact ensuring application parity
- [Deployment](@/glossary/deployment.md) - Process moving releases across environments
- **Twelve-Factor App** - Methodology defining parity principles
- [Configuration](@/glossary/configuration.md) - Environment-specific settings management

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
