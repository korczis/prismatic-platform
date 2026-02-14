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
+++

## Abstract

Prismatic Core is the foundational module of the Prismatic Platform, defining core abstractions, shared protocols, base behaviors, and utility functions that every other application depends on. The module establishes the platform's type system through entity protocols for consistent data access, serialization protocols for storage adapter compatibility, validation protocols for data integrity, and comparison protocols for ordering. It provides platform-wide configuration management, structured error types following the `{:ok, result} | {:error, reason}` convention, cryptographic utilities (hashing, HMAC, encryption), string manipulation with Czech diacritics support, date/time handling with timezone awareness, and collection utilities. Prismatic Core has zero external dependencies beyond the [Elixir](@/glossary/elixir.md) standard library and [OTP](@/glossary/otp.md), ensuring it can be depended upon by every application in the umbrella without introducing transitive dependency conflicts.

## 1. Introduction

### 1.1 Problem Statement

A platform comprising 90 OTP applications requires a shared foundation of types, protocols, and utilities. Without centralization, each application would define its own entity representations, error types, and utility functions, leading to incompatible interfaces, duplicated code, and inconsistent behavior. Cross-application communication requires agreed-upon data structures and protocols.

Prismatic Core provides this shared foundation, ensuring all applications speak the same language for entities, errors, configuration, and common operations.

### 1.2 Design Goals

1. **Zero external dependencies** -- Core depends only on Elixir and OTP, preventing transitive dependency conflicts.
2. **[Protocol](@/glossary/protocol.md)-driven design** -- shared behaviors defined as Elixir protocols, enabling polymorphic dispatch.
3. **Consistent error handling** -- structured error types with `{:ok, _} | {:error, _}` convention enforced platform-wide.
4. **Czech language support** -- string utilities handle diacritics, ICO/DIC formats, and Czech date conventions.
5. **Minimal surface area** -- only genuinely shared abstractions belong in Core; domain-specific logic stays in domain applications.

### 1.3 Scope

Prismatic Core covers foundational abstractions shared across all applications. Domain-specific entities, business logic, and application-specific utilities reside in their respective applications.

## 2. Architecture

### 2.1 System Design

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
```

### 2.2 Core Components

| Module | Responsibility |
|--------|----------------|
| `PrismaticCore.Entity` | Protocol for entity identity, type resolution, and metadata access |
| `PrismaticCore.Serializable` | Protocol for serialization to and from storage-compatible formats |
| `PrismaticCore.Validatable` | Protocol for data validation with structured error reporting |
| `PrismaticCore.Comparable` | Protocol for ordering and equality comparison |
| `PrismaticCore.Config` | Platform configuration access with environment-aware defaults |
| `PrismaticCore.Error` | Structured error types: not_found, validation_failed, unauthorized, etc. |
| `PrismaticCore.Crypto` | Cryptographic utilities: SHA-256, HMAC-SHA256, AES-256-GCM |
| `PrismaticCore.Utils.String` | String manipulation with Czech diacritics normalization |
| `PrismaticCore.Utils.DateTime` | Timezone-aware date/time handling with formatting |
| `PrismaticCore.Utils.Collection` | List, map, and enum utility functions |

### 2.3 Process Topology

Prismatic Core is a pure library application with no processes. All functions are stateless and thread-safe. No [supervision tree](@/glossary/supervision-tree.md), no GenServers, no [ETS](@/glossary/ets.md) tables.

### 2.4 Data Flow

Applications import Core modules and call functions directly. Protocol dispatch is resolved at compile time for known types and at runtime for dynamic dispatch.

## 3. Implementation

### 3.1 Key Algorithms

**Czech Diacritics Normalization**. The string utility provides bidirectional conversion between accented Czech characters and their ASCII equivalents (e.g., "Praze" to "Praze", "Cesky Krumlov" to "Cesky Krumlov"), enabling fuzzy matching in [entity resolution](@/glossary/entity-resolution.md).

**Structured Error Types**. All errors are represented as structs with a `type` atom, a human-readable `message`, and optional `details` map. This enables [pattern matching](@/glossary/pattern-matching.md) on error types in consuming applications.

### 3.2 Data Structures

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

### 3.3 API Surface

```elixir
# Entity protocol
defimpl PrismaticCore.Entity, for: MyStruct do
  def id(entity), do: entity.uuid
  def type(_entity), do: :my_entity
  def metadata(entity), do: %{created_at: entity.inserted_at}
end

# Configuration
config = PrismaticCore.Config.get(:prismatic, :feature_flags)
PrismaticCore.Config.get(:prismatic, :max_retries, 3)

# Error handling
{:error, PrismaticCore.Error.not_found("User", user_id)}

# Crypto
hash = PrismaticCore.Crypto.sha256(data)
hmac = PrismaticCore.Crypto.hmac_sha256(key, message)

# String utilities
normalized = PrismaticCore.Utils.String.normalize_czech("Zakon o kyberneticke bezpecnosti")
```

### 3.4 Configuration

```elixir
config :prismatic_core,
  environment: :prod,
  timezone: "Europe/Prague",
  locale: :cs,
  crypto_key_env: "PRISMATIC_CRYPTO_KEY"
```

## 4. Integration

### 4.1 Dependencies

None. Prismatic Core has zero dependencies beyond Elixir and OTP.

### 4.2 Dependents

Every Prismatic application depends on Core. It is the root of the dependency tree.

### 4.3 Inter-Process Communication

None. Pure library.

### 4.4 External Integrations

None. All functionality is self-contained.

## 5. Performance

### 5.1 Benchmarks

| Operation | Latency | Notes |
|-----------|---------|-------|
| Protocol dispatch | < 1 microsecond | Compiled dispatch for known types |
| SHA-256 hash | < 10 microseconds | NIF-backed Erlang crypto |
| String normalization | < 50 microseconds | Unicode character mapping |

### 5.2 Scalability

[Pure function](@/glossary/pure-function.md)s with no shared state. Infinitely concurrent.

### 5.3 Resource Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 16 MB | 32 MB |

## 6. Testing Strategy

### 6.1 Unit Tests

Protocol implementation tests verify correct dispatch for all supported types. Error type tests verify pattern matching and message formatting. Crypto tests verify hash computation against known test vectors.

### 6.2 Integration Tests

Cross-application integration tests verify that entities serialized by one application can be deserialized by another through the shared protocols.

### 6.3 Property-Based Testing

StreamData generators produce random strings, dates, and entity data to verify that serialization roundtrips preserve data integrity and that Czech normalization is idempotent.

## 7. Security Considerations

### 7.1 Threat Model

Crypto utilities must use constant-time comparison to prevent timing attacks. Hash functions must use cryptographically secure algorithms.

### 7.2 Access Control

As a library, Core has no access control. Security is enforced by consuming applications.

## 8. Operational Considerations

### 8.1 Deployment

Deploys as part of the umbrella [release](@/glossary/release.md). No external dependencies or configuration required.

### 8.2 Monitoring

No [telemetry](@/glossary/telemetry.md) (pure library). Monitoring is performed by consuming applications.

### 8.3 Troubleshooting

| Symptom | Likely Cause | Resolution |
|---------|-------------|------------|
| Protocol not implemented | Missing defimpl | Add protocol implementation for the struct |
| Config not found | Missing config entry | Add to config/*.exs |

## 9. Future Work

Planned enhancements include additional language support (German, Slovak), JSON Schema generation from protocol definitions, and compile-time protocol compliance verification.

## References

- [Elixir Protocols](https://hexdocs.pm/elixir/protocols.html) -- Protocol documentation
- [Erlang crypto](https://www.erlang.org/doc/man/crypto.html) -- Cryptographic functions

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures Core protocols and behaviours follow Elixir/OTP design best practices
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews foundational abstraction design for consistency and minimal surface area
- [Anti-Corruption Layer Specialist](@/agents/anti-corruption-layer-specialist.md) -- Maintains clean boundaries between Core abstractions and domain-specific logic

## Related Capabilities

- [Quality Gates](@/capabilities/quality-gates.md) -- Core protocols verified through comprehensive contract tests and property-based testing
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Error types and validation protocols supporting platform-wide self-recovery
- [AIAD Standard](@/capabilities/aiad-standard.md) -- Core abstractions define the foundation for AIAD component interoperability
