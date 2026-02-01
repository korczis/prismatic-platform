+++
title = "Prismatic Storage Ecto"
weight = 37
[extra]
icon = "server-stack"
color = "blue"
description = "PostgreSQL storage adapter via Ecto for persistent relational data"
category = "Storage"
files = "140"
status = "Production"
+++

## Overview

Prismatic Storage Ecto implements the storage adapter protocol using Ecto with PostgreSQL as the backend. It provides ACID-compliant persistent storage for entities, relationships, audit trails, and any data requiring durability and complex querying. The adapter manages connection pools, migrations, and query optimization.

## Key Features

### PostgreSQL Integration
- Full PostgreSQL feature support (JSONB, arrays, CTE)
- Connection pooling with DBConnection
- Automatic migration management
- Read replicas for query distribution

### Query Capabilities
- Complex joins and aggregations
- Full-text search integration
- JSONB path queries for semi-structured data
- Window functions for analytics

### Data Management
- Schema migration with rollback support
- Multi-tenant data isolation
- Soft delete with audit trail
- Batch operations with streaming

## Usage

```elixir
# Store via adapter protocol
PrismaticStorageEcto.put(:entities, entity)

# Complex query
{:ok, results} = PrismaticStorageEcto.query(:entities,
  where: [type: :domain, risk_level: :high],
  order_by: [desc: :updated_at],
  limit: 100)

# Aggregate
{:ok, stats} = PrismaticStorageEcto.aggregate(:entities,
  group_by: :type, count: true, avg: :risk_score)
```
