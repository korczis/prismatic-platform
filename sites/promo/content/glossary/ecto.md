+++
title = "Ecto"
weight = 24
[extra]
category = "framework"
description = "Elixir database toolkit providing schema definitions, composable queries, changesets for data validation, and migration management for PostgreSQL and other databases."
related_terms = ["otp", "supervision-tree", "beam", "adapter-pattern", "postgresql"]
+++

## Definition

Ecto is Elixir's official database toolkit, providing a unified interface for data validation, querying, and persistence. Unlike traditional ORMs that map objects to database rows, Ecto takes a functional approach: schemas define data structures, changesets validate and transform data before persistence, and queries compose through Elixir's pipe operator without hidden state or lazy loading.

Ecto's architecture separates concerns cleanly: the `Ecto.Schema` module defines data shapes, `Ecto.Changeset` handles validation and casting, `Ecto.Query` builds composable SQL queries, and `Ecto.Repo` manages database connections and transactions. This separation makes data flows explicit and testable.

## Context in Prismatic

The Prismatic Platform uses Ecto as its primary interface to PostgreSQL across multiple umbrella applications. The `prismatic_storage_ecto` adapter implements the platform's storage protocols using Ecto repositories, handling schema migrations, connection pooling, and transaction management for all persistent data.

Ecto changesets enforce data integrity at the application layer, complementing PostgreSQL constraints. The platform's migration system manages schema evolution across all 90 applications through coordinated Ecto migrations, ensuring database consistency during deployments.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Schema** | Struct-based data definition with field types and associations |
| **Changeset** | Data validation, casting, and constraint checking pipeline |
| **Query** | Composable, type-safe SQL query builder using Elixir syntax |
| **Repo** | Database connection pool and transaction management |
| **Migration** | Versioned, reversible database schema changes |
| **Multi-tenancy** | Prefix-based schema isolation for tenant separation |
| **Telemetry** | Query performance instrumentation and logging |

## Related Terms

- [OTP](@/glossary/otp.md) - Runtime environment Ecto operates within
- [Supervision Tree](@/glossary/supervision-tree.md) - Ecto.Repo runs under supervision
- [BEAM](@/glossary/beam.md) - Virtual machine managing Ecto's connection pools

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
- [Architecture](@/architecture/_index.md) - Platform architecture
