---
title: "Prismatic Storage Ecto - Agent Specifications"
application: "prismatic_storage_ecto"
category: "agents"
version: "1.0.0"
status: "active"
tags: [agents, storage, ecto, postgresql, database, sql, transactions, migrations]
created: "2025-10-01"
updated: "2025-10-01"
author: "Claude AI"
maintainer: "korczis"
---

# Prismatic Storage Ecto - Agent Deployment Guide

## Overview

**Prismatic Storage Ecto** is the relational database adapter providing persistent, ACID-compliant storage through Ecto and PostgreSQL. It implements the full storage trait system with support for complex queries, transactions, and schema migrations. This document specifies agent deployment patterns for Ecto adapter development and database optimization.

## Agent Ecosystem

### Supreme Command (Strategic Authority)

- **`/storage_core_architect`** - Ultimate authority for Ecto adapter architecture
- **`/px_architecture_coordinator`** - Platform integration and consistency
- **`/database_core_specialist`** - Primary authority for database design and optimization

### Primary Agents (Tier 1 - Essential)

#### Database Expertise
- **`/database_core_specialist`** - Lead agent for Ecto and PostgreSQL
  - **Focus**: Schema design, query optimization, index strategy, transaction management
  - **Authority**: Full authority over database architecture
  - **Primary Responsibility**: Ecto adapter database design

- **`/elixir_core_specialist`** - Ecto patterns and Elixir integration
  - **Focus**: Ecto schemas, changesets, repo patterns, multi-tenancy
  - **Authority**: Full authority over Elixir/Ecto implementation

#### Storage Implementation
- **`/storage_architecture_expert`** - Trait implementation and adapter patterns
  - **Focus**: Trait compliance, storage interface, query translation
  - **Authority**: High authority over trait implementation

#### Quality Assurance
- **`/qa_testing_specialist`** - Comprehensive testing strategy
  - **Focus**: Transaction testing, data integrity, migration safety
  - **Authority**: Full authority over test requirements

- **`/qa_review_specialist`** - Code review and quality gates
  - **Focus**: SQL injection prevention, N+1 queries, data consistency
  - **Authority**: High authority over quality standards

### Supporting Agents (Tier 2 - Specialized)

#### Migration & Schema
- **`/migration_orchestration_specialist`** - Database migrations and schema evolution
  - **Focus**: Zero-downtime migrations, schema versioning, rollback strategies
  - **Collaboration**: Works with database_core_specialist

#### Performance Optimization
- **`/backend_performance_engineer`** - Query performance and optimization
  - **Focus**: Index optimization, query planning, connection pooling
  - **Collaboration**: Works with database_core_specialist

#### Data Integrity
- **`/data_integrity_specialist`** - Constraints, validations, referential integrity
  - **Focus**: Foreign keys, check constraints, data validation
  - **Collaboration**: Works with database_core_specialist

#### Documentation
- **`/technical_documentation_specialist`** - Ecto adapter documentation
  - **Focus**: Schema documentation, query examples, migration guides

### Tactical Agents (Tier 3 - Rapid Response)

- **`/storage_commando`** - Fast tactical operations for critical database issues
- **`/hit_and_run_specialist`** - Quick query optimization and fixes
- **`/search_and_destroy_commando`** - Deadlock and slow query hunting

## Deployment Patterns

### Pattern 1: Schema Design and Implementation

**Objective**: Design and implement Ecto schemas with proper trait integration

**Agent Coordination Workflow**:

1. **Requirements Analysis** (Supreme Command)
   ```
   /storage_core_architect → Define data model within trait system
   /database_core_specialist → Analyze database requirements
   ```

2. **Schema Design** (Primary Agents)
   ```
   /database_core_specialist → Design database schema and relationships
   /elixir_core_specialist → Design Ecto schema modules
   /storage_architecture_expert → Ensure trait compliance
   /data_integrity_specialist → Define constraints and validations
   ```

3. **Implementation** (Primary + Supporting)
   ```
   /elixir_core_specialist → Implement Ecto schemas and changesets
   /database_core_specialist → Implement database migrations
   /backend_performance_engineer → Add indexes and optimize queries
   ```

4. **Verification** (Quality Assurance)
   ```
   /qa_testing_specialist → Test data integrity and constraints
   /qa_review_specialist → Review schema design and SQL safety
   ```

**Example Scenario**: Implementing User entity with trait system

```elixir
# Led by /database_core_specialist and /elixir_core_specialist
defmodule PrismaticStorageEcto.Schema.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field :email, :string
    field :username, :string
    field :hashed_password, :string
    field :confirmed_at, :naive_datetime
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :username, :hashed_password, :confirmed_at])
    |> validate_required([:email, :username, :hashed_password])
    |> validate_format(:email, ~r/@/)
    |> validate_length(:username, min: 3, max: 20)
    |> unique_constraint(:email)
    |> unique_constraint(:username)
  end
end

# Migration (by /database_core_specialist)
defmodule PrismaticStorageEcto.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :email, :string, null: false
      add :username, :string, null: false
      add :hashed_password, :string, null: false
      add :confirmed_at, :naive_datetime
      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec)
    end

    # Optimized indexes (by /backend_performance_engineer)
    create unique_index(:users, [:email])
    create unique_index(:users, [:username])
    create index(:users, [:confirmed_at])
    create index(:users, [:inserted_at])
  end
end
```

### Pattern 2: Query Optimization

**Objective**: Optimize complex queries and eliminate N+1 problems

**Agent Coordination Workflow**:

1. **Performance Analysis** (Performance Focus)
   ```
   /backend_performance_engineer → Profile slow queries
   /database_core_specialist → Analyze query plans with EXPLAIN
   ```

2. **Optimization Strategy** (Database + Architecture)
   ```
   /database_core_specialist → Design optimal query structure
   /backend_performance_engineer → Design index strategy
   /elixir_core_specialist → Design Ecto preload strategy
   ```

3. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement optimized Ecto queries
   /database_core_specialist → Add indexes and database optimizations
   ```

4. **Verification** (Quality + Performance)
   ```
   /qa_testing_specialist → Test query correctness
   /backend_performance_engineer → Benchmark query performance
   ```

**Example: Eliminating N+1 Queries**

```elixir
# Optimized by /backend_performance_engineer and /elixir_core_specialist
defmodule PrismaticStorageEcto.Queries.User do
  import Ecto.Query

  # BEFORE: N+1 problem
  def get_users_with_posts_bad do
    users = Repo.all(User)

    Enum.map(users, fn user ->
      # This causes N additional queries!
      posts = Repo.all(from p in Post, where: p.user_id == ^user.id)
      %{user | posts: posts}
    end)
  end

  # AFTER: Single query with preload (optimized)
  def get_users_with_posts_good do
    User
    |> preload(:posts)
    |> Repo.all()
  end

  # ADVANCED: Custom preload with filtering
  def get_users_with_recent_posts(days_ago \\ 7) do
    cutoff = DateTime.add(DateTime.utc_now(), -days_ago, :day)

    recent_posts = from p in Post,
      where: p.inserted_at > ^cutoff,
      order_by: [desc: p.inserted_at]

    User
    |> preload(posts: ^recent_posts)
    |> Repo.all()
  end

  # Optimized query with aggregations
  def get_users_with_post_counts do
    from(u in User,
      left_join: p in assoc(u, :posts),
      group_by: u.id,
      select: %{
        user: u,
        post_count: count(p.id)
      }
    )
    |> Repo.all()
  end
end
```

### Pattern 3: Transaction Management

**Objective**: Implement complex transactions with proper error handling

**Agent Coordination Workflow**:

1. **Transaction Design** (Database + Architecture)
   ```
   /database_core_specialist → Design transaction boundaries
   /storage_architecture_expert → Ensure trait compliance
   /data_integrity_specialist → Define rollback strategies
   ```

2. **Implementation** (Core Development)
   ```
   /elixir_core_specialist → Implement Ecto.Multi operations
   /database_core_specialist → Implement database-level constraints
   ```

3. **Testing** (Quality Assurance)
   ```
   /qa_testing_specialist → Test transaction isolation and rollback
   /qa_review_specialist → Review transaction safety
   ```

**Example: Complex Multi-Step Transaction**

```elixir
# Led by /database_core_specialist
defmodule PrismaticStorageEcto.Transactions.Order do
  import Ecto.Multi

  def create_order_with_items(user_id, items) do
    Ecto.Multi.new()
    # Step 1: Create order
    |> insert(:order, fn _ ->
      Order.changeset(%Order{}, %{
        user_id: user_id,
        status: :pending,
        total: Enum.sum(Enum.map(items, & &1.price))
      })
    end)
    # Step 2: Create order items
    |> run(:order_items, fn repo, %{order: order} ->
      items
      |> Enum.map(&create_order_item(&1, order.id))
      |> Enum.reduce_while({:ok, []}, fn changeset, {:ok, acc} ->
        case repo.insert(changeset) do
          {:ok, item} -> {:cont, {:ok, [item | acc]}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)
    end)
    # Step 3: Update inventory
    |> run(:inventory, fn repo, %{order_items: items} ->
      items
      |> Enum.reduce_while(:ok, fn item, :ok ->
        case update_inventory(repo, item.product_id, -item.quantity) do
          :ok -> {:cont, :ok}
          error -> {:halt, error}
        end
      end)
      |> case do
        :ok -> {:ok, :inventory_updated}
        error -> error
      end
    end)
    # Step 4: Send notification (can fail without rolling back)
    |> run(:notification, fn _, %{order: order} ->
      send_order_confirmation(order.id)
      {:ok, :notification_sent}
    end)
    |> Repo.transaction()
  end

  defp update_inventory(repo, product_id, quantity_change) do
    from(p in Product,
      where: p.id == ^product_id,
      where: p.inventory_count + ^quantity_change >= 0
    )
    |> repo.update_all(inc: [inventory_count: quantity_change])
    |> case do
      {1, _} -> :ok
      {0, _} -> {:error, :insufficient_inventory}
    end
  end
end
```

### Pattern 4: Zero-Downtime Migrations

**Objective**: Safely migrate database schema without downtime

**Agent Coordination Workflow**:

1. **Migration Planning** (Migration + Database)
   ```
   /migration_orchestration_specialist → Design migration strategy
   /database_core_specialist → Analyze schema changes and locks
   ```

2. **Implementation Phases** (Coordinated)
   ```
   /database_core_specialist → Implement backward-compatible changes
   /migration_orchestration_specialist → Design rollback plan
   /elixir_core_specialist → Update Ecto schemas
   ```

3. **Verification** (Quality + Operations)
   ```
   /qa_testing_specialist → Test migration safety
   /devops_operations_engineer → Monitor production migration
   ```

**Example: Zero-Downtime Column Addition**

```elixir
# Coordinated by /migration_orchestration_specialist
defmodule PrismaticStorageEcto.Repo.Migrations.AddUserPhoneNumber do
  use Ecto.Migration

  # Phase 1: Add nullable column (non-blocking)
  def up do
    alter table(:users) do
      add :phone_number, :string  # nullable by default
    end

    # Add index concurrently (doesn't block writes)
    create index(:users, [:phone_number], concurrently: true)

    flush()  # Ensure migration is applied

    # Phase 2: Backfill data (can be done gradually)
    # This would run in a separate deployment
    # execute "UPDATE users SET phone_number = ... WHERE phone_number IS NULL"

    # Phase 3: Add NOT NULL constraint (separate migration)
    # alter table(:users) do
    #   modify :phone_number, :string, null: false
    # end
  end

  def down do
    alter table(:users) do
      remove :phone_number
    end
  end
end

# Migration with safety checks (by /database_core_specialist)
defmodule PrismaticStorageEcto.Repo.Migrations.Safe do
  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    # Concurrent index creation doesn't block reads/writes
    create index(:users, [:email], concurrently: true)
  end
end
```

## Usage Examples

### Example 1: Implementing Queryable Trait

**Scenario**: Implement complex query interface with Ecto

**Agent Deployment**:

```mermaid
graph TD
    A[/database_core_specialist] -->|Lead| B[Query Design]
    C[/elixir_core_specialist] -->|Implement| B
    D[/storage_architecture_expert] -->|Trait| B
    B -->|Optimize| E[Queryable Implementation]
    E -->|Test| F[/qa_testing_specialist]
    F -->|Review| G[/qa_review_specialist]
```

**Implementation** (led by `/database_core_specialist`):

```elixir
defmodule PrismaticStorageEcto.Queryable do
  @behaviour PrismaticStorageCore.Traits.Queryable

  import Ecto.Query

  def query(repo, base_query, filters) do
    base_query
    |> apply_filters(filters)
    |> repo.all()
  end

  defp apply_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:where, conditions}, query ->
        where(query, ^build_where_conditions(conditions))

      {:order_by, fields}, query ->
        order_by(query, ^build_order_by(fields))

      {:limit, n}, query ->
        limit(query, ^n)

      {:offset, n}, query ->
        offset(query, ^n)

      {:preload, associations}, query ->
        preload(query, ^associations)

      {:select, fields}, query ->
        select(query, ^build_select(fields))
    end)
  end

  defp build_where_conditions(conditions) do
    Enum.reduce(conditions, dynamic(true), fn
      {field, {:eq, value}}, query ->
        dynamic([r], ^query and field(r, ^field) == ^value)

      {field, {:in, values}}, query ->
        dynamic([r], ^query and field(r, ^field) in ^values)

      {field, {:gt, value}}, query ->
        dynamic([r], ^query and field(r, ^field) > ^value)

      {field, {:lt, value}}, query ->
        dynamic([r], ^query and field(r, ^field) < ^value)

      {field, {:like, pattern}}, query ->
        dynamic([r], ^query and like(field(r, ^field), ^pattern))
    end)
  end
end
```

### Example 2: Connection Pool Optimization

**Scenario**: Optimize connection pooling for high-throughput application

**Agent Deployment**:

1. **Analysis** (`/backend_performance_engineer` + `/database_core_specialist`)
   - Profile connection pool usage
   - Analyze connection wait times

2. **Configuration** (`/database_core_specialist`)
   ```elixir
   # config/runtime.exs
   config :prismatic_storage_ecto, PrismaticStorageEcto.Repo,
     # Connection pool settings optimized for high throughput
     pool_size: System.schedulers_online() * 2,  # 2x CPU cores
     queue_target: 50,  # Queue time before warning (ms)
     queue_interval: 1000,  # Queue checking interval

     # PostgreSQL settings
     prepare: :unnamed,  # Disable prepared statements for dynamic queries
     ssl: true,
     ssl_opts: [verify: :verify_peer],

     # Timeout settings
     timeout: 15_000,  # Query timeout
     pool_timeout: 5_000,  # Wait time for connection

     # Logging (disable in production for performance)
     log: false
   ```

3. **Monitoring** (`/devops_operations_engineer`)
   - Set up connection pool telemetry
   - Monitor queue times and connection availability

### Example 3: Data Integrity with Constraints

**Scenario**: Implement comprehensive data validation with database constraints

**Agent Deployment**:

1. **Design** (`/data_integrity_specialist` + `/database_core_specialist`)
   ```elixir
   # Migration with comprehensive constraints
   defmodule PrismaticStorageEcto.Repo.Migrations.AddOrderConstraints do
     use Ecto.Migration

     def change do
       create table(:orders) do
         add :user_id, references(:users, on_delete: :delete_all), null: false
         add :status, :string, null: false
         add :total, :decimal, precision: 10, scale: 2, null: false
         add :discount, :decimal, precision: 10, scale: 2, default: 0.0

         timestamps()
       end

       # Check constraints for data integrity
       create constraint(:orders, :total_positive,
         check: "total > 0"
       )

       create constraint(:orders, :discount_valid,
         check: "discount >= 0 AND discount <= total"
       )

       create constraint(:orders, :status_valid,
         check: "status IN ('pending', 'processing', 'completed', 'cancelled')"
       )

       # Indexes for foreign keys and queries
       create index(:orders, [:user_id])
       create index(:orders, [:status])
       create index(:orders, [:inserted_at])
     end
   end
   ```

## Coordination Workflows

```mermaid
graph TB
    subgraph Supreme Command
        SC[/storage_core_architect]
        PC[/px_architecture_coordinator]
    end

    subgraph Primary Agents
        DB[/database_core_specialist]
        EC[/elixir_core_specialist]
        SA[/storage_architecture_expert]
        QT[/qa_testing_specialist]
    end

    subgraph Supporting Agents
        MO[/migration_orchestration_specialist]
        BP[/backend_performance_engineer]
        DI[/data_integrity_specialist]
    end

    SC -->|Strategic Direction| DB
    PC -->|Trait Compliance| SA

    DB -->|Database Design| EC
    SA -->|Trait Requirements| EC
    EC -->|Implementation| QT

    MO -.->|Migrations| DB
    BP -.->|Performance| DB
    DI -.->|Constraints| DB
```

## Agent Registry References

- **Platform Registry**: [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md)
- **Database Core Specialist**: [../../.claude/agents/database-core-specialist.md](../../.claude/agents/database-core-specialist.md)
- **Elixir Core Specialist**: [../../.claude/agents/domain/elixir-core-specialist.md](../../.claude/agents/domain/elixir-core-specialist.md)
- **Migration Orchestration**: [../../.claude/agents/migration-orchestration-specialist.md](../../.claude/agents/migration-orchestration-specialist.md)

## Related Documentation

- **Core Documentation**: [README.md](./README.md)
- **Technical Guide**: [CLAUDE.md](./CLAUDE.md) *(to be created)*
- **Storage Core**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md)
- **Root Storage Docs**: [../../CLAUDE.md#storage-layer](../../CLAUDE.md)

## Best Practices

### When to Deploy Which Agents

#### Schema Design
- **Always**: `/database_core_specialist`, `/elixir_core_specialist`, `/storage_architecture_expert`
- **Often**: `/data_integrity_specialist`, `/qa_testing_specialist`

#### Query Optimization
- **Always**: `/database_core_specialist`, `/backend_performance_engineer`
- **Often**: `/elixir_core_specialist`, `/qa_testing_specialist`

#### Migrations
- **Always**: `/database_core_specialist`, `/migration_orchestration_specialist`
- **Often**: `/elixir_core_specialist`, `/qa_testing_specialist`
- **Sometimes**: `/devops_operations_engineer`

#### Production Issues
- **Immediate**: `/storage_commando`, `/database_core_specialist`
- **Follow-up**: `/backend_performance_engineer`, `/elixir_core_specialist`

---

**Last Updated**: 2025-10-01
**Maintained By**: korczis
**Agent Authority**: `/database_core_specialist` (Lead) → `/elixir_core_specialist` (Implementation)
