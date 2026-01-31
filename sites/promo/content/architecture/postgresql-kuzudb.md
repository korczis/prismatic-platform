+++
title = "PostgreSQL + KuzuDB"
weight = 2
[extra]
icon = "database"
color = "blue"
description = "Relational + graph database for complex entity relationships"
+++

## Overview

Prismatic uses a hybrid database architecture: PostgreSQL for structured relational data and KuzuDB for graph-based entity relationships. This combination handles both transactional workloads and complex relationship queries.

## PostgreSQL

### Primary Data Store

PostgreSQL stores all structured platform data:

| Domain | Tables | Purpose |
|--------|--------|---------|
| **Assets** | `assets`, `domains`, `ips`, `certificates` | Attack surface inventory |
| **Companies** | `companies`, `owners`, `registrations` | Corporate intelligence |
| **Findings** | `vulnerabilities`, `risks`, `compliance` | Security data |
| **Sessions** | `sessions`, `contexts`, `frames` | Session management |

### Ecto Integration

```elixir
defmodule Prismatic.Repo do
  use Ecto.Repo,
    otp_app: :prismatic,
    adapter: Ecto.Adapters.Postgres

  @doc """
  Dynamically configures the repo at runtime.
  """
  def init(_type, config) do
    {:ok, Keyword.put(config, :url, System.get_env("DATABASE_URL"))}
  end
end
```

### Schema Example

```elixir
defmodule PrismaticPerimeter.Schema.Asset do
  use Ecto.Schema

  schema "assets" do
    field :type, Ecto.Enum, values: [:domain, :ip, :certificate, :service]
    field :identifier, :string
    field :metadata, :map
    field :risk_score, :integer
    field :last_seen, :utc_datetime_usec

    belongs_to :organization, Organization
    has_many :findings, Finding

    timestamps(type: :utc_datetime_usec)
  end
end
```

## KuzuDB

### Graph Database

KuzuDB handles complex entity relationships that would require expensive JOINs in PostgreSQL:

```
Company A ──[OWNS 51%]──→ Company B ──[OWNS 100%]──→ Company C
    │                         │
    └──[DIRECTOR]──→ Person X ←──[DIRECTOR]──┘
```

### kuzu-ex Integration

```elixir
defmodule Prismatic.Graph do
  use Kuzu

  # Define node types
  defnode :company do
    field :ico, :string
    field :name, :string
    field :founded, :date
  end

  defnode :person do
    field :name, :string
    field :birth_date, :date
  end

  # Define relationships
  defrel :owns, from: :company, to: :company do
    field :percentage, :float
    field :since, :date
  end

  defrel :director, from: :person, to: :company do
    field :since, :date
    field :until, :date
  end
end
```

### Cypher Queries

```cypher
-- Find all companies owned by a person through any chain
MATCH (p:Person {name: 'Jan Novák'})-[:DIRECTOR]->(:Company)-[:OWNS*]->(owned:Company)
RETURN owned.name, owned.ico

-- Find common owners between two companies
MATCH (c1:Company {ico: '12345678'})<-[:OWNS]-(owner)-[:OWNS]->(c2:Company {ico: '87654321'})
RETURN owner.name, owner.ico
```

## Hybrid Architecture

### When to Use Which

| Use Case | Database | Reason |
|----------|----------|--------|
| Transactional data | PostgreSQL | ACID, indexed queries |
| Configuration | PostgreSQL | Simple key-value |
| Audit logs | PostgreSQL | Append-only, time-series |
| Ownership chains | KuzuDB | Recursive relationships |
| Network analysis | KuzuDB | Path finding |
| Entity resolution | KuzuDB | Fuzzy matching + graph |

### Synchronization

```elixir
defmodule Prismatic.Sync do
  @doc """
  Sync relational data to graph on change.
  """
  def sync_company_to_graph(%Company{} = company) do
    Prismatic.Graph.upsert_node(:company, %{
      ico: company.ico,
      name: company.name,
      founded: company.founded_date
    })
  end

  def sync_ownership_to_graph(%Ownership{} = ownership) do
    Prismatic.Graph.upsert_rel(:owns,
      from: {:company, ico: ownership.owner_ico},
      to: {:company, ico: ownership.owned_ico},
      props: %{percentage: ownership.percentage}
    )
  end
end
```

## Performance

### PostgreSQL Optimizations

| Technique | Implementation |
|-----------|----------------|
| Indexes | B-tree on foreign keys, GIN on JSONB |
| Partitioning | Time-based for audit logs |
| Connection pooling | DBConnection + Poolboy |
| Read replicas | Ecto multi-repo |

### KuzuDB Optimizations

| Technique | Implementation |
|-----------|----------------|
| Property indexes | On frequently queried fields |
| Query caching | ETS-backed result cache |
| Batch operations | Bulk node/edge creation |
| Memory mapping | Embedded database mode |
