# Prismatic Core (`prismatic_core`)

> Foundational shared library providing common functionality, schemas, behaviors, and utilities used across all Prismatic applications.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)](https://github.com/korczis/prismatic-platform)
[![Domain](https://img.shields.io/badge/Domain-infrastructure-blue.svg)](https://github.com/korczis/prismatic-platform)

## Abstract

`prismatic_core` is the foundational library for the entire Prismatic Platform, establishing a single source of truth for shared abstractions, data structures, and operational semantics. It provides a set of common schemas, polymorphic behaviours, and core utilities that enforce consistency and enable interoperability between all other platform components. By defining the platform's essential "language," it underpins the system's architectural integrity and developer ergonomics.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

In any large-scale, distributed system, consistency is paramount. Without a shared foundation, individual components can diverge, leading to integration challenges, code duplication, and architectural brittleness. `prismatic_core` addresses this by applying several fundamental computer science and software engineering principles:

- **Design by Contract:** The `behaviours` defined in Core act as contracts for implementing services (e.g., storage, agent logic). Any module that adopts a Core behaviour guarantees it will adhere to a specific, well-defined interface, ensuring predictable interactions.
- **Polymorphism:** By defining contracts and using dependency injection, the platform can interact with a `Storage` behaviour without needing to know if the underlying implementation is PostgreSQL, ETS, or a graph database. This allows for extensibility and simplifies the logic in higher-level applications.
- **Computational Statistics**: The integrated Monte Carlo engine provides a robust foundation for probabilistic modeling and risk analysis, enabling other platform components to move beyond purely deterministic logic and reason about uncertainty.

---

## 2. Architecture & Design

### 2.1 System Composition

`prismatic_core` is a library, not an application. It has no runtime processes of its own. Instead, it is a compile-time dependency for virtually every other application on the platform, injecting a common set of functionalities and definitions.

```mermaid
graph TD
    subgraph Other Apps
        A[prismatic_api] --> C;
        B[prismatic_storage_ecto] --> C;
        D[prismatic_agents] --> C;
        E[...] --> C;
    end

    subgraph "prismatic_core"
        C{Behaviours, Schemas, Utils};
    end

    style C fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Components

#### Schemas (`PrismaticCore.Schema`)

A set of Ecto schemas and embedded schemas that define the canonical data structures for the platform's key domains.

- `PrismaticCore.Schema.LLM.Agent`: LLM agent configurations
- `PrismaticCore.Schema.Storage.Adapter`: Storage adapter configurations
- `PrismaticCore.Schema.Agent.Registry`: Agent registration

#### Behaviours (`PrismaticCore.Behaviour`)

A collection of Elixir `@behaviour` definitions that establish the contracts for essential platform services.

```elixir
# Storage behavior contract
@callback get(adapter :: pid, key :: String.t) :: {:ok, any} | {:error, :not_found}
@behaviour PrismaticCore.Behaviour.Storage

# LLM behavior contract
@callback completion(agent :: pid, prompt :: String.t) :: {:ok, String.t} | {:error, :rate_limit}
@behaviour PrismaticCore.Behaviour.LLM
```text

---

## 3. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

---

## 4. Implementation & Usage

### 4.1 UUID Generation

```elixir
# Deterministic UUIDs
uuid = PrismaticCore.Utils.UUID.from_string("identifier")
osint_uuid = PrismaticCore.Utils.UUID.from_osint_path("data/sources/ares.md")
```text

### 4.2 Structured Logging

```elixir
# Context-aware logging
PrismaticCore.Utils.Logging.info("Operation completed", %{
  operation: "data_migration",
  duration_ms: 1250
})
```text

### 4.3 Telemetry Integration

```elixir
# Event emission
PrismaticCore.Utils.Telemetry.emit(
  [:prismatic, :core, :operation],
  %{duration: 1250},
  %{operation_type: "migration"}
)
```text

---

## 5. Testing

```bash
cd apps/prismatic_core
mix test
mix test --cover
```

---

## 6. References

- [Design by Contract - Wikipedia](https://en.wikipedia.org/wiki/Design_by_contract)
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
