+++
title = "Release"
weight = 12
[extra]
category = "infrastructure"
description = "OTP release packaging that bundles compiled application, ERTS runtime, and configuration into a self-contained deployable unit."
related_terms = ["otp", "docker", "gitlab-ci", "fly-io"]
+++

## Definition

An OTP Release is a self-contained package that includes a compiled Elixir/Erlang application, the Erlang Runtime System (ERTS), all dependencies, and boot configuration. Releases are the standard production deployment artifact -- they start without requiring Elixir or Erlang to be installed on the target system. Mix releases (via `mix release`) handle compilation, dependency resolution, and packaging into a single distributable directory.

Releases support runtime configuration, hot code upgrades, and custom boot scripts.

## Context in Prismatic

The Prismatic Platform builds releases for deployment to Fly.io via Docker containers. The umbrella application produces a single release containing all 90 apps with their supervision trees. Runtime configuration loads environment variables for database URLs, API keys, and cluster settings. The CI/CD pipeline in GitLab builds the release artifact, runs the full test suite, and deploys to staging before production.

## Key Characteristics

- **Self-Contained**: Includes ERTS -- no external runtime dependency
- **Runtime Config**: `config/runtime.exs` loads environment-specific settings at boot
- **Boot Scripts**: Custom `rel/` scripts control start, stop, and remote console access
- **Docker Integration**: Releases are the artifact built inside multi-stage Docker builds

## Related Terms

- [OTP](@/glossary/otp.md) - Framework defining the release packaging standard
- [Docker](@/glossary/docker.md) - Container packaging for release deployment
- [GitLab CI](@/glossary/gitlab-ci.md) - Pipeline building and deploying releases
- [Fly.io](@/glossary/fly-io.md) - Production hosting platform for releases

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
