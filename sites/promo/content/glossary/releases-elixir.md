+++
title = "Releases (Elixir)"
weight = 50
[extra]
category = "technology"
description = "Self-contained deployment bundles with embedded BEAM runtime"
related_terms = ["mix", "otp", "docker", "fly-io", "beam", "hot-code-reload"]
+++

## Definition

Elixir releases are self-contained deployment artifacts that bundle compiled application code, the Erlang runtime (ERTS), and all dependencies into a single distributable package. Built via `mix release`, they produce a directory with boot scripts, configuration, and the BEAM virtual machine, eliminating the need for Elixir or Erlang to be installed on the target machine. Releases support runtime configuration via `config/runtime.exs`, custom commands, and controlled upgrades. They are the production-recommended deployment method for Elixir applications.

## Context in Prismatic

The Prismatic Platform uses Elixir releases for production deployment to Fly.io. The umbrella's 89 applications are compiled into a single release bundle with dependency-aware boot ordering managed by PrismaticSupervisor. The Dockerfile uses multi-stage builds to produce minimal release images. Runtime configuration handles environment-specific settings for PostgreSQL, Redis, Meilisearch, and Ollama connections. Release-based deployment ensures reproducible, self-contained artifacts that match staging and production environments exactly.

## Key Characteristics

- **Self-Contained**: Includes ERTS runtime, eliminating host language installation requirements
- **Runtime Configuration**: `config/runtime.exs` reads environment variables at boot, not compile time
- **Custom Commands**: Release commands execute Mix-free administrative tasks in production
- **Reproducible Artifacts**: Deterministic builds ensure staging and production parity

## Related Terms

- [Mix](@/glossary/mix.md) - Build tool that compiles and assembles release artifacts
- [OTP](@/glossary/otp.md) - Runtime framework included in every release bundle
- [Docker](@/glossary/docker.md) - Containerization wrapping releases for cloud deployment
- [Fly.io](@/glossary/fly-io.md) - Hosting platform running Prismatic release containers
- [Hot Code Reload](@/glossary/hot-code-reload.md) - Runtime code upgrade capability enabled by releases

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
