+++
title = "Hex"
weight = 12
[extra]
category = "infrastructure"
description = "Package manager for the Erlang/Elixir ecosystem providing dependency resolution, publishing, and package hosting."
related_terms = ["mix", "umbrella-application", "otp", "elixir"]
+++

## Definition

Hex is the official package manager for the Erlang and Elixir ecosystems. It handles dependency resolution, downloading, compilation, and publishing of packages. Hex packages are defined in `mix.exs` and locked in `mix.lock` for reproducible builds. The Hex registry (hex.pm) hosts over 15,000 packages including Phoenix, Ecto, Plug, Broadway, and other libraries foundational to the Elixir ecosystem.

Hex integrates natively with Mix, Elixir's build tool, making dependency management a seamless part of the development workflow.

## Context in Prismatic

The Prismatic Platform manages dependencies across 90 umbrella apps through Hex, with a shared `mix.lock` ensuring version consistency. Key Hex packages include Phoenix (web framework), Ecto (database), OpenApiSpex (API spec), Oban (background jobs), and Finch (HTTP client). The NO MERCY doctrine requires keeping dependencies updated and auditing packages for security vulnerabilities. The CI/CD pipeline caches Hex packages for faster builds.

## Key Characteristics

- **Version Resolution**: Semantic versioning with dependency constraint solving
- **Lockfile**: `mix.lock` ensures reproducible builds across environments
- **Package Auditing**: `mix hex.audit` checks for retired or vulnerable packages
- **Private Packages**: Supports private Hex repositories for internal packages

## Related Terms

- [Mix](@/glossary/mix.md) - Build tool integrating with Hex
- [Umbrella Application](@/glossary/umbrella-application.md) - Multi-app structure sharing Hex deps
- [OTP](@/glossary/otp.md) - Runtime platform for Hex packages

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
