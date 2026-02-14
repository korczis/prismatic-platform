+++
title = "Ecto"
weight = 12
[extra]
category = "web-framework"
description = "Database wrapper and query generator with composable changesets for data validation and persistence"
url = "https://hexdocs.pm/ecto/"
version = "3.12+"
icon = "ecto"
color = "green"
+++

## Overview

Ecto is the data mapping and query library used throughout the Prismatic Platform for all database interactions. It provides a unified interface for defining schemas, composing queries, validating data through changesets, and managing database migrations. Ecto's design philosophy of explicit over implicit aligns perfectly with the platform's [NO MERCY](@/capabilities/no-mercy.md) quality standards.

The Prismatic Platform uses Ecto primarily with [PostgreSQL](@/glossary/postgresql.md) for persistent storage, but its [adapter pattern](@/glossary/adapter-pattern.md) also supports interactions with other data stores. Ecto's composable query syntax enables the platform to build complex intelligence queries that can be dynamically assembled based on user filters, agent parameters, and automated analysis requirements.

Ecto's changeset system provides a powerful data validation pipeline that ensures all data entering the platform's databases meets strict type and business rule requirements -- a critical quality gate in the platform's zero-defect approach.

## Key Features

- **Schemas**: Declarative data structure definitions with type specifications
- **Changesets**: Composable data validation and transformation pipelines
- **Query Composition**: SQL generation through composable [Elixir](@/glossary/elixir.md) expressions
- **Migrations**: Version-controlled database schema changes
- **Multi-Tenancy**: Built-in prefix support for schema-based multi-tenancy
- **Preloading**: Explicit association loading to prevent N+1 queries

## Platform Integration

Ecto schemas and queries power all persistent data operations.

```elixir
defmodule PrismaticPerimeter.Schema.Asset do
  use Ecto.Schema
  import Ecto.Changeset

  schema "perimeter_assets" do
    field :domain, :string
    field :ip_address, :string
    field :asset_type, Ecto.Enum, values: [:domain, :ip, :certificate, :service]
    field :risk_score, :float
    field :last_scanned, :utc_datetime_usec

    has_many :vulnerabilities, PrismaticPerimeter.Schema.Vulnerability
    timestamps(type: :utc_datetime_usec)
  end

  def changeset(asset, attrs) do
    asset
    |> cast(attrs, [:domain, :ip_address, :asset_type, :risk_score])
    |> validate_required([:domain, :asset_type])
    |> unique_constraint(:domain)
  end
end
```

## Configuration

```elixir
config :prismatic, PrismaticStorage.Repo,
  username: "postgres",
  database: "prismatic_dev",
  hostname: "localhost",
  pool_size: 10,
  queue_target: 5000
```

## Related Technologies

- [PostgreSQL](@/technologies/postgresql.md) - Primary database backend
- [Phoenix Framework](@/technologies/phoenix.md) - Web framework integration
- [TimescaleDB](@/technologies/timescaledb.md) - Time-series extension

## Related Apps

- [prismatic_storage_core](@/apps/prismatic-storage-core.md) - Storage traits and protocols
- [prismatic_storage_ecto](@/apps/prismatic-storage-ecto.md) - Ecto adapter implementation
