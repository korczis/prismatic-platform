+++
title = "Prismatic Core"
weight = 3
[extra]
icon = "cpu-chip"
color = "purple"
description = "Foundation module providing core abstractions, protocols, and shared utilities"
category = "Foundation"
files = "180"
status = "Production"
author = "Tomas Korcak (korczis)"
reading_time = "4 min"
word_count = 846
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["Prismatic", "Core", "Foundation", "apps", "Prismatic Platform", "PrismaticCore", "Protocol", "Czech"]
tags = ["apps", "foundation", "prismatic-core", "prismatic"]
quality_score = 80
see_also = ["technologies", "agents", "glossary"]
image = "/images/sections/apps.png"
image_alt = "Prismatic Core - Prismatic Platform"
+++

## Overview

Prismatic Core is the foundational module of the Prismatic Platform, defining core abstractions, shared protocols, base behaviors, and utility functions that every other application depends on. The module establishes the platform's type system through entity protocols for consistent data access, serialization protocols for storage adapter compatibility, validation protocols for data integrity, and comparison protocols for ordering.

A platform comprising 90 [OTP](@/glossary/otp.md) applications requires a shared foundation of types, protocols, and utilities. Without centralization, each application would define its own entity representations, error types, and utility functions, leading to incompatible interfaces, duplicated code, and inconsistent behavior. Cross-application communication requires agreed-upon data structures and protocols. Prismatic Core provides this shared foundation, ensuring all applications speak the same language for entities, errors, configuration, and common operations.

It provides platform-wide configuration management, structured error types following the `{:ok, result} | {:error, reason}` convention, cryptographic utilities (hashing, HMAC, encryption), string manipulation with Czech diacritics support, date/time handling with timezone awareness, and collection utilities. Prismatic Core has zero external dependencies beyond the [Elixir](@/glossary/elixir.md) standard library and OTP, ensuring it can be depended upon by every application in the umbrella without introducing transitive dependency conflicts. The module also includes integrations for the blackboard pattern, Monte Carlo simulation, mycelial networking, git forensics, and feature flags -- all implemented as part of the core runtime.

## Architecture

Prismatic Core is a pure library application with no processes. All functions are stateless and thread-safe. No [supervision tree](@/glossary/supervision-tree.md), no GenServers, no [ETS](@/glossary/ets.md) tables.

```
Every Prismatic Application
       |
  depends on
       |
  Prismatic Core
  +-- Protocols (Entity, Serializable, Validatable, Comparable)
  +-- Entities (base definitions, identity management)
  +-- Config (platform-wide configuration access)
  +-- Errors (structured error types)
  +-- Crypto (hashing, HMAC, encryption)
  +-- Utils (strings, dates, collections)
  +-- Integration (blackboard, monte_carlo, mycelial)
  +-- Runtime (safe_atoms, feature_flags, git_trees)
```

Applications import Core modules and call functions directly. [Protocol](@/glossary/protocol.md) dispatch is resolved at compile time for known types and at runtime for dynamic dispatch.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCore.Entity` | Protocol for entity identity, type resolution, and metadata access |
| `PrismaticCore.Serializable` | Protocol for serialization to and from storage-compatible formats |
| `PrismaticCore.Validatable` | Protocol for data validation with structured error reporting |
| `PrismaticCore.Comparable` | Protocol for ordering and equality comparison |
| `PrismaticCore.Config` | Platform configuration access with environment-aware defaults |
| `PrismaticCore.Error` | Structured error types: not_found, validation_failed, unauthorized |
| `PrismaticCore.Crypto` | Cryptographic utilities: SHA-256, HMAC-SHA256, AES-256-GCM |
| `PrismaticCore.Utils.String` | String manipulation with Czech diacritics normalization |
| `PrismaticCore.Utils.DateTime` | Timezone-aware date/time handling with formatting |
| `PrismaticCore.Utils.Collection` | List, map, and enum utility functions |
| `PrismaticCore.Blackboard` | Blackboard pattern integration for multi-agent coordination |
| `PrismaticCore.MonteCarlo` | Monte Carlo simulation integration |
| `PrismaticCore.Mycelial` | Mycelial network coordination |
| `PrismaticCore.SafeAtoms` | Safe atom creation preventing atom table exhaustion |
| `PrismaticCore.FeatureFlags` | Feature flag management for progressive rollout |
| `PrismaticCore.GitTrees` | Git tree-based file system operations (~100x faster than find) |

Czech diacritics normalization provides bidirectional conversion between accented Czech characters and their ASCII equivalents, enabling fuzzy matching in [entity resolution](@/glossary/entity-resolution.md). All errors are represented as structs with a `type` atom, a human-readable `message`, and optional `details` map, enabling [pattern matching](@/glossary/pattern-matching.md) on error types in consuming applications.

```elixir
defprotocol PrismaticCore.Entity do
  @spec id(t()) :: String.t()
  def id(entity)

  @spec type(t()) :: atom()
  def type(entity)

  @spec metadata(t()) :: map()
  def metadata(entity)
end

defmodule PrismaticCore.Error do
  @type t :: %__MODULE__{
    type: atom(),
    message: String.t(),
    details: map()
  }
  defstruct [:type, :message, details: %{}]

  def not_found(resource, id), do: %__MODULE__{type: :not_found, message: "#{resource} #{id} not found"}
  def validation_failed(errors), do: %__MODULE__{type: :validation_failed, details: %{errors: errors}}
  def unauthorized(reason), do: %__MODULE__{type: :unauthorized, message: reason}
end
```

## Configuration

```elixir
config :prismatic_core,
  environment: :prod,
  timezone: "Europe/Prague",
  locale: :cs,
  crypto_key_env: "PRISMATIC_CRYPTO_KEY"
```

Configuration is minimal by design. Environment determines runtime behavior (dev/test/prod). Timezone defaults to Prague for Czech-centric operations. Locale setting influences string handling and date formatting. The crypto key is sourced from environment variables, never committed to source code.

## API Reference

```elixir
# Entity protocol implementation
defimpl PrismaticCore.Entity, for: MyStruct do
  def id(entity), do: entity.uuid
  def type(_entity), do: :my_entity
  def metadata(entity), do: %{created_at: entity.inserted_at}
end

# Configuration access
config = PrismaticCore.Config.get(:prismatic, :feature_flags)
PrismaticCore.Config.get(:prismatic, :max_retries, 3)

# Structured error handling
{:error, PrismaticCore.Error.not_found("User", user_id)}

# Cryptographic utilities
hash = PrismaticCore.Crypto.sha256(data)
hmac = PrismaticCore.Crypto.hmac_sha256(key, message)

# Czech string normalization
normalized = PrismaticCore.Utils.String.normalize_czech("Zakon o kyberneticke bezpecnosti")
```

## Testing

Protocol implementation tests verify correct dispatch for all supported types. Error type tests verify pattern matching and message formatting. Crypto tests verify hash computation against known test vectors. Cross-application integration tests verify that entities serialized by one application can be deserialized by another through the shared protocols.

Property-based tests use StreamData generators to produce random strings, dates, and entity data, verifying that serialization roundtrips preserve data integrity and that Czech normalization is idempotent. Crypto utilities are tested for constant-time comparison to prevent timing attacks.

## Integration Points

Prismatic Core has zero dependencies beyond Elixir and OTP. Every Prismatic application depends on Core -- it is the root of the dependency tree. As a pure library, Core has no inter-process communication. All functionality is self-contained with no external integrations.

| Relationship | Description |
|-------------|-------------|
| **Dependents** | All 90+ Prismatic applications |
| **Dependencies** | None (Elixir stdlib + OTP only) |

## NABLA Compliance

As the foundational library, Prismatic Core provides the building blocks that other modules use to implement [NABLA](@/glossary/nabla-infinity.md) compliance.

| NABLA Axiom | Core Contribution | Implementation |
|-------------|------------------|----------------|
| Provenance Mandatory | Entity protocol includes metadata with creation timestamps | Protocol enforces provenance fields on all entity types |
| Signal Plurality | Validation protocol supports multi-source validation | Multiple validators can be composed through protocol dispatch |
| Unknown Valid | Error types include explicit uncertainty representation | Structured errors distinguish between "not found" and "unknown" |

Core does not directly enforce NABLA axioms but provides the type system and protocol infrastructure that makes enforcement possible in consuming modules.

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Protocol dispatch | < 1 microsecond | Compiled dispatch for known types |
| SHA-256 hash | < 10 microseconds | NIF-backed Erlang crypto |
| String normalization | < 50 microseconds | Unicode character mapping |
| Config lookup | < 1 microsecond | Application env read |

[Pure function](@/glossary/pure-function.md)s with no shared state. Infinitely concurrent. No telemetry events (pure library); monitoring is performed by consuming applications.

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 16 MB | 32 MB |

## Related Resources

- [Elixir Protocols](https://hexdocs.pm/elixir/protocols.html) -- Protocol documentation
- [Erlang crypto](https://www.erlang.org/doc/man/crypto.html) -- Cryptographic functions
- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures Core protocols and behaviours follow OTP design best practices
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews foundational abstraction design for consistency
- [Anti-Corruption Layer Specialist](@/agents/anti-corruption-layer-specialist.md) -- Maintains clean boundaries between Core abstractions and domain logic
- [Quality Gates](@/capabilities/quality-gates.md) -- Core protocols verified through comprehensive contract tests
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Error types and validation protocols supporting platform-wide self-recovery
- [AIAD Standard](@/capabilities/aiad-standard.md) -- Core abstractions define the foundation for AIAD component interoperability

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)