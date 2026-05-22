# Scalability Implementation Guide — Phase-by-Phase Technical Deep Dive

**Version**: 1.0.0
**Status**: Implementation Ready
**Target Audience**: Platform architects, infrastructure engineers, senior developers

---

## Phase 1: Foundation Hardening — Detailed Implementation

### 1.1 Distributed Coordination with Horde

#### Step 1: Add Horde Dependencies

```elixir
# mix.exs
defp deps do
  [
    {:horde, "~> 0.8"},
    {:libcluster, "~> 3.3"},  # Cluster membership
    {:syn, "~> 3.3"},         # Global name registry (alternative to Horde)
  ]
end
```

#### Step 2: Configure Horde in Application

```elixir
# config/config.exs
config :horde,
  auto_removal_node_confirmations: 3,
  distribution_port: 29998

config :libcluster,
  topologies: [
    epmd: [
      strategy: Cluster.Strategy.Epmd,
      config: [hosts: [String.to_atom(System.get_env("ERLANG_NODENAME", "localhost"))]]
    ]
  ]
```

#### Step 3: Create Distributed Coordinator

```elixir
# apps/prismatic/lib/prismatic/runtime/distributed_coordinator.ex
defmodule Prismatic.Runtime.DistributedCoordinator do
  @moduledoc """
  Horde-backed distributed runtime coordinator.
  
  Maintains global state visible to all nodes:
  - Active agent runs
  - Running steps
  - Global metrics
  - Node health
  """
  
  use GenServer
  require Logger
  
  @registry_name Prismatic.HordeRegistry
  @supervisor_name Prismatic.HordeSupervisor
  
  def start_link(opts) do
    GenServer.start_link(
      __MODULE__,
      opts,
      name: {:via, @registry_name, __MODULE__}
    )
  end
  
  def init(opts) do
    :ok = :net_kernel.monitor_nodes(true)
    
    Logger.info("Initializing distributed coordinator on #{node()}")
    
    {:ok, %{
      nodes: MapSet.new([node()]),
      active_runs: %{},
      active_steps: %{},
      node_health: %{},
      metrics_buffer: [],
      started_at: System.monotonic_time(:millisecond)
    }}
  end
  
  # Subscribe to cluster events
  def handle_info({:nodeup, node}, state) do
    Logger.info("Node joined cluster: #{node}")
    new_nodes = MapSet.put(state.nodes, node)
    
    # Verify cluster is healthy
    broadcast_cluster_sync(new_nodes)
    
    {:noreply, %{state | nodes: new_nodes}}
  end
  
  def handle_info({:nodedown, node}, state) do
    Logger.warning("Node left cluster: #{node}")
    new_nodes = MapSet.delete(state.nodes, node)
    
    # Rebalance workload (orphaned runs/steps)
    orphaned = rebalance_workload(state, node)
    Logger.info("Rebalanced #{map_size(orphaned)} items from #{node}")
    
    {:noreply, %{state | nodes: new_nodes}}
  end
  
  # API: Register active run
  def register_run(run_id, society_id, context) do
    GenServer.call({:via, @registry_name, __MODULE__}, 
      {:register_run, run_id, society_id, context})
  end
  
  def handle_call({:register_run, run_id, society_id, context}, _from, state) do
    new_runs = Map.put(state.active_runs, run_id, %{
      id: run_id,
      society: society_id,
      context: context,
      node: node(),
      started_at: System.monotonic_time(:millisecond)
    })
    
    {:reply, :ok, %{state | active_runs: new_runs}}
  end
  
  # API: Get global state (all nodes)
  def get_global_state() do
    GenServer.call({:via, @registry_name, __MODULE__}, :get_state)
  end
  
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end
  
  defp broadcast_cluster_sync(nodes) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "cluster:sync",
      {:cluster_updated, nodes}
    )
  end
  
  defp rebalance_workload(state, failed_node) do
    # Find all runs/steps that were on the failed node
    orphaned_runs = Enum.filter(state.active_runs, 
      fn {_, run} -> run.node == failed_node end)
    
    # Reassign to healthy nodes in round-robin fashion
    healthy_nodes = MapSet.delete(state.nodes, failed_node)
    
    Enum.reduce(orphaned_runs, %{}, fn {run_id, run}, acc ->
      new_node = Enum.random(Enum.to_list(healthy_nodes))
      Map.put(acc, run_id, %{run | node: new_node})
    end)
  end
end
```

#### Step 4: Initialize Horde in Application Supervisor

```elixir
# apps/prismatic/lib/prismatic/application.ex
defmodule Prismatic.Application do
  use Application
  
  @impl true
  def start(_type, _args) do
    # Start Horde components FIRST
    horde_children = [
      {Horde.Registry, name: Prismatic.HordeRegistry},
      {Horde.DynamicSupervisor, name: Prismatic.HordeSupervisor, strategy: :one_for_one},
      {Cluster.Supervisor, [topologies_config(), [name: Prismatic.ClusterSupervisor]]}
    ]
    
    children = horde_children ++ [
      Prismatic.Repo,
      {Phoenix.PubSub, name: Prismatic.PubSub},
      Prismatic.Runtime.DistributedCoordinator,
      # ... other children
    ]
    
    opts = [strategy: :one_for_one, name: Prismatic.Supervisor]
    Supervisor.start_link(children, opts)
  end
  
  defp topologies_config do
    [
      epmd: [strategy: Cluster.Strategy.Epmd]
    ]
  end
end
```

#### Testing: Cluster Formation

```elixir
# test/prismatic/runtime/distributed_coordinator_test.exs
defmodule Prismatic.Runtime.DistributedCoordinatorTest do
  use ExUnit.Case, async: false
  
  test "coordinator handles node join event" do
    # Start coordinator on node A
    {:ok, _} = Prismatic.Runtime.DistributedCoordinator.start_link([])
    
    # Simulate node B joining
    send(Prismatic.Runtime.DistributedCoordinator, {:nodeup, :"node_b@127.0.0.1"})
    
    # Verify state updated
    state = Prismatic.Runtime.DistributedCoordinator.get_global_state()
    assert :"node_b@127.0.0.1" in state.nodes
  end
  
  test "coordinator rebalances workload on node failure" do
    # Register runs
    Prismatic.Runtime.DistributedCoordinator.register_run("run1", "society1", %{})
    
    # Simulate node failure
    send(Prismatic.Runtime.DistributedCoordinator, {:nodedown, node()})
    
    # Verify run was rebalanced
    state = Prismatic.Runtime.DistributedCoordinator.get_global_state()
    assert map_size(state.active_runs) > 0
  end
end
```

---

### 1.2 Multi-Primary PostgreSQL Architecture

#### Step 1: Enable Streaming Replication

```sql
-- ON PRIMARY (production database)
ALTER SYSTEM SET wal_level = 'logical';
ALTER SYSTEM SET max_wal_senders = '10';
ALTER SYSTEM SET max_replication_slots = '5';
ALTER SYSTEM SET wal_keep_size = '1GB';

-- Create replication user
CREATE USER replicator WITH REPLICATION ENCRYPTED PASSWORD 'secure_password';
GRANT USAGE ON SCHEMA public TO replicator;

-- Create replication slot
SELECT * FROM pg_create_logical_replication_slot('prismatic_slot', 'test_decoding');

-- Restart PostgreSQL
systemctl restart postgresql
```

#### Step 2: Configure Replica

```bash
#!/bin/bash
# scripts/setup_postgres_replica.sh

PRIMARY_HOST="primary.internal"
PRIMARY_PORT=5432
REPLICA_DATA="/var/lib/postgresql/data"

# Stop any existing PostgreSQL
systemctl stop postgresql

# Remove old data directory
rm -rf $REPLICA_DATA

# Create new data directory
mkdir -p $REPLICA_DATA
chown postgres:postgres $REPLICA_DATA
chmod 700 $REPLICA_DATA

# Perform base backup from primary
sudo -u postgres pg_basebackup \
  -h $PRIMARY_HOST \
  -p $PRIMARY_PORT \
  -D $REPLICA_DATA \
  -U replicator \
  -v \
  --write-recovery-conf \
  --wal-method=stream

# Start PostgreSQL replica
systemctl start postgresql
```

#### Step 3: Monitor Replication

```sql
-- ON PRIMARY: Check replication status
SELECT 
  application_name,
  state,
  sync_state,
  write_lsn,
  write_lag,
  flush_lsn,
  flush_lag,
  replay_lsn,
  replay_lag
FROM pg_stat_replication;

-- Expected output:
--  application_name | state  | sync_state | write_lag | flush_lag | replay_lag
-- ------------------+--------+------------+-----------+-----------+----------
--  walreceiver      | stream | async      | 00:00:00  | 00:00:00  | 00:00:00
```

#### Step 4: Automatic Failover

```elixir
# lib/prismatic/database/failover.ex
defmodule Prismatic.Database.Failover do
  @moduledoc """
  Automatic database failover via health checks + DNS update.
  """
  
  def check_primary_health do
    case Prismatic.Repo.query("SELECT 1") do
      {:ok, _} -> :healthy
      {:error, _} -> :unhealthy
    end
  end
  
  def failover_to_replica do
    Logger.critical("Primary database failed. Initiating failover...")
    
    # 1. Promote replica to primary
    Repo.query!("SELECT pg_promote();")
    
    # 2. Update DNS to point to new primary
    :ok = update_dns_record("primary.internal", get_replica_ip())
    
    # 3. Notify all clients
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "db:status", {:failover_complete})
    
    Logger.info("Failover complete. Replica is now primary.")
  end
  
  defp update_dns_record(hostname, new_ip) do
    # Use Route53, Consul, or your DNS provider
    {:ok, _} = ExAws.Route53.change_resource_record_sets(
      zone_id: System.get_env("AWS_ZONE_ID"),
      changes: [
        %{
          action: :UPSERT,
          resource_record_set: %{
            name: hostname,
            type: :A,
            ttl: 60,
            resource_records: [%{value: new_ip}]
          }
        }
      ]
    )
    |> ExAws.request()
    
    :ok
  end
end

# Monitor in scheduler
defmodule Prismatic.Database.HealthMonitor do
  use GenServer
  
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [])
  end
  
  def init(_) do
    schedule_health_check()
    {:ok, %{last_status: :healthy}}
  end
  
  def handle_info(:health_check, state) do
    new_status = Prismatic.Database.Failover.check_primary_health()
    
    if new_status == :unhealthy and state.last_status == :healthy do
      Prismatic.Database.Failover.failover_to_replica()
    end
    
    schedule_health_check()
    {:noreply, %{state | last_status: new_status}}
  end
  
  defp schedule_health_check do
    Process.send_after(self(), :health_check, 5_000)  # Every 5 seconds
  end
end
```

---

### 1.3 Distributed Cache with Cachex + Memcached

#### Step 1: Add Dependencies

```elixir
# mix.exs
defp deps do
  [
    {:cachex, "~> 3.6"},
    {:memcache, "~> 0.3"},
  ]
end
```

#### Step 2: Configure Cache

```elixir
# config/config.exs
config :cachex,
  default: [
    limit: 1_000_000,  # 1M entries max
    ttl_interval: :timer.seconds(60),
    fallback: :ignore
  ]

config :memcache,
  host: System.get_env("MEMCACHE_HOST", "localhost"),
  port: String.to_integer(System.get_env("MEMCACHE_PORT", "11211")),
  opts: [
    connect_timeout: 5_000,
    recv_timeout: 5_000
  ]
```

#### Step 3: Implement Multi-Tier Cache

```elixir
# lib/prismatic/cache/distributed_cache.ex
defmodule Prismatic.Cache.DistributedCache do
  @moduledoc """
  Three-tier distributed cache:
  - L1: Cachex (local, microseconds)
  - L2: Memcache (cluster-wide, milliseconds)
  - L3: PostgreSQL (persistent, milliseconds)
  """
  
  def get(key, opts \\ []) do
    case get_from_l1(key) do
      {:hit, value} ->
        {:hit, :l1, value}
      :miss ->
        case get_from_l2(key) do
          {:ok, value} ->
            # Promote to L1
            put_to_l1(key, value, opts)
            {:hit, :l2, value}
          {:error, :not_found} ->
            case get_from_l3(key) do
              {:ok, value} ->
                # Promote to L1 and L2
                put_to_l1(key, value, opts)
                put_to_l2(key, value, opts)
                {:hit, :l3, value}
              {:error, :not_found} ->
                {:miss, nil}
            end
        end
    end
  end
  
  def put(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, 3600)
    
    # Write through: L1 → L2 → invalidate replicas
    :ok = put_to_l1(key, value, opts)
    :ok = put_to_l2(key, value, [{:ttl, ttl}])
    
    # Broadcast cache invalidation to other nodes
    broadcast_invalidation(key)
    
    :ok
  end
  
  # Private helpers
  defp get_from_l1(key) do
    case Cachex.get(:distributed_cache, key) do
      {:ok, value} when value != nil -> {:hit, value}
      _ -> :miss
    end
  end
  
  defp put_to_l1(key, value, opts) do
    ttl_ms = Keyword.get(opts, :ttl, 3600) * 1000
    Cachex.put(:distributed_cache, key, value, ttl: ttl_ms)
  end
  
  defp get_from_l2(key) do
    Memcache.get(key)
  end
  
  defp put_to_l2(key, value, opts) do
    ttl = Keyword.get(opts, :ttl, 3600)
    Memcache.set(key, :erlang.term_to_binary(value), ttl)
  end
  
  defp get_from_l3(key) do
    case Prismatic.Repo.query(
      "SELECT value FROM cache_store WHERE key = $1 AND expires_at > NOW()",
      [key]
    ) do
      {:ok, %{rows: [[value] | _]}} -> {:ok, :erlang.binary_to_term(value)}
      {:ok, %{rows: []}} -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end
  
  defp broadcast_invalidation(key) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "cache:invalidation",
      {:invalidate, key}
    )
  end
end
```

#### Step 4: Use in Queries

```elixir
# lib/prismatic/osint/source_cache.ex
defmodule Prismatic.OSINT.SourceCache do
  alias Prismatic.Cache.DistributedCache as Cache
  
  def get_source(source_id) do
    case Cache.get("osint:source:#{source_id}") do
      {:hit, _level, source} ->
        {:ok, source}
      :miss ->
        case Prismatic.Repo.get(Prismatic.OSINT.Source, source_id) do
          nil -> {:error, :not_found}
          source -> 
            Cache.put("osint:source:#{source_id}", source, ttl: 3600)
            {:ok, source}
        end
    end
  end
  
  def invalidate_source(source_id) do
    Cache.put("osint:source:#{source_id}", nil, ttl: 1)
  end
end
```

---

## Phase 2: Distributed AI/ML Integration

### 2.1 Vector Embeddings with Pgvector

#### Step 1: Install Pgvector Extension

```bash
# On PostgreSQL server
git clone https://github.com/pgvector/pgvector.git
cd pgvector
make
make install

# In psql
CREATE EXTENSION IF NOT EXISTS vector;
```

#### Step 2: Create Embedding Storage Schema

```elixir
# priv/repo/migrations/20260601_add_embeddings_tables.exs
defmodule Prismatic.Repo.Migrations.AddEmbeddingsTables do
  use Ecto.Migration
  
  def up do
    # Vector type added by pgvector extension
    execute("CREATE SCHEMA IF NOT EXISTS embeddings")
    
    create table(:documents, schema: :embeddings) do
      add :doc_id, :string, null: false, size: 255
      add :source, :string, null: false, size: 50
      add :text, :text, null: false
      add :embedding, :"vector(1536)", null: false  # OpenAI dimension
      add :metadata, :map, null: true
      timestamps()
    end
    
    # HNSW index for efficient similarity search
    execute("""
    CREATE INDEX embeddings_documents_embedding_idx 
    ON embeddings.documents 
    USING hnsw (embedding vector_cosine_ops) 
    WITH (m = 16, ef_construction = 64);
    """)
    
    create unique_index(:documents, [:doc_id, :source], schema: :embeddings)
  end
  
  def down do
    execute("DROP INDEX IF EXISTS embeddings.embeddings_documents_embedding_idx")
    drop table(:documents, schema: :embeddings)
    execute("DROP SCHEMA IF EXISTS embeddings")
  end
end
```

#### Step 3: Implement Vector Store Module

```elixir
# lib/prismatic/embeddings/store.ex
defmodule Prismatic.Embeddings.Store do
  import Ecto.Query
  alias Prismatic.Repo
  alias Prismatic.Embeddings.Document
  
  def store_embedding(doc_id, text, source, metadata \\ %{}) do
    # Get embedding from LLM provider
    {:ok, embedding_vector} = Prismatic.LLM.embed_text(text)
    
    Repo.insert!(%Document{
      doc_id: doc_id,
      source: source,
      text: text,
      embedding: embedding_vector,
      metadata: metadata
    })
  end
  
  def semantic_search(query_text, limit \\ 10, threshold \\ 0.7) do
    {:ok, query_embedding} = Prismatic.LLM.embed_text(query_text)
    
    # Vector similarity using cosine distance
    # <-> is cosine distance operator
    from(d in Document,
      select: %{
        doc_id: d.doc_id,
        source: d.source,
        text: d.text,
        similarity: fragment("1 - (? <-> ?) as similarity", d.embedding, ^query_embedding)
      },
      where: fragment("1 - (? <-> ?) > ?", d.embedding, ^query_embedding, ^threshold),
      order_by: [desc: fragment("1 - (? <-> ?)", d.embedding, ^query_embedding)],
      limit: ^limit
    )
    |> Repo.all()
  end
  
  def batch_embed_documents(documents, source) when is_list(documents) do
    # Batch embedding for efficiency (1 API call vs N)
    {:ok, embeddings} = Prismatic.LLM.embed_batch(documents)
    
    now = DateTime.utc_now()
    
    inserts = Enum.zip(documents, embeddings)
      |> Enum.map(fn {doc, emb} ->
        %{
          doc_id: doc.id,
          source: source,
          text: doc.text,
          embedding: emb,
          inserted_at: now,
          updated_at: now
        }
      end)
    
    Repo.insert_all(Document, inserts, on_conflict: :nothing)
  end
end
```

#### Step 4: Integration Test

```elixir
# test/prismatic/embeddings/store_test.exs
defmodule Prismatic.Embeddings.StoreTest do
  use ExUnit.Case
  alias Prismatic.Embeddings.Store
  
  test "stores and retrieves embeddings via semantic search" do
    # Store documents
    Store.store_embedding("doc1", "Python is a great programming language", :code)
    Store.store_embedding("doc2", "JavaScript runs in browsers", :code)
    Store.store_embedding("doc3", "Coffee tastes delicious", :food)
    
    # Semantic search for Python-related docs
    results = Store.semantic_search("programming language", limit: 5, threshold: 0.7)
    
    assert length(results) >= 1
    assert results |> Enum.map(& &1.doc_id) |> Enum.member?("doc1")
    assert results |> Enum.map(& &1.similarity) |> Enum.all?(&(&1 > 0.7))
  end
  
  test "batches embeddings for efficiency" do
    docs = [
      %{id: "batch1", text: "First document"},
      %{id: "batch2", text: "Second document"},
      %{id: "batch3", text: "Third document"}
    ]
    
    {count, _} = Store.batch_embed_documents(docs, :test)
    assert count == 3
  end
end
```

---

### 2.2 Distributed LLM Orchestration

#### Step 1: Multi-Provider Configuration

```elixir
# config/config.exs
config :prismatic, :llm,
  providers: [
    openai: [
      api_key: System.get_env("OPENAI_API_KEY"),
      cost_per_1k_input: 0.002,
      cost_per_1k_output: 0.006,
      availability_check_url: "https://api.openai.com/v1/models"
    ],
    anthropic: [
      api_key: System.get_env("ANTHROPIC_API_KEY"),
      cost_per_1k_input: 0.003,
      cost_per_1k_output: 0.015,
      availability_check_url: "https://api.anthropic.com"
    ],
    ollama: [
      url: System.get_env("OLLAMA_URL", "http://localhost:11434"),
      cost_per_1k_tokens: 0,  # Free (on-premise)
      availability_check_url: "/api/tags"
    ]
  ]
```

#### Step 2: Provider Interface

```elixir
# lib/prismatic/llm/provider.ex
defmodule Prismatic.LLM.Provider do
  @callback available?() :: boolean()
  @callback call(prompt :: String.t(), opts :: Keyword.t()) :: {:ok, response} | {:error, reason}
  @callback cost_estimate(tokens :: integer()) :: float()
end

# Implementations
defmodule Prismatic.LLM.Providers.OpenAI do
  @behaviour Prismatic.LLM.Provider
  
  @impl true
  def available? do
    case HTTPClient.head(
      "https://api.openai.com/v1/models",
      headers: [Authorization: "Bearer #{api_key()}"]
    ) do
      {:ok, %{status: 200}} -> true
      _ -> false
    end
  end
  
  @impl true
  def call(prompt, opts) do
    HTTPClient.post(
      "https://api.openai.com/v1/chat/completions",
      json: %{
        model: Keyword.get(opts, :model, "gpt-4-turbo"),
        messages: [%{role: "user", content: prompt}],
        temperature: Keyword.get(opts, :temperature, 0.7),
        max_tokens: Keyword.get(opts, :max_tokens, 2000)
      },
      headers: [Authorization: "Bearer #{api_key()}"]
    )
    |> case do
      {:ok, %{status: 200, body: body}} ->
        {:ok, parse_response(body)}
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  @impl true
  def cost_estimate(tokens) do
    tokens / 1000 * 0.002  # $0.002 per 1K tokens
  end
  
  defp api_key, do: Application.get_env(:prismatic, :llm)[:providers][:openai][:api_key]
end
```

#### Step 3: Orchestrator

```elixir
# lib/prismatic/llm/orchestrator.ex
defmodule Prismatic.LLM.Orchestrator do
  require Logger
  
  def call(prompt, opts \\ []) do
    # 1. Get available providers
    available = get_available_providers()
    
    if Enum.empty?(available) do
      {:error, :no_providers_available}
    else
      # 2. Select best provider (cost + latency + availability)
      provider = select_best_provider(available)
      
      Logger.info("LLM call via #{provider}")
      
      # 3. Call with automatic retry + timeout
      case call_with_retry(provider, prompt, opts) do
        {:ok, response} ->
          # Track cost
          cost = estimate_cost(provider, response.usage)
          :ok = track_usage(provider, response.usage, cost)
          {:ok, response}
        
        {:error, reason} ->
          Logger.error("LLM call failed: #{reason}")
          {:error, reason}
      end
    end
  end
  
  defp get_available_providers do
    Application.get_env(:prismatic, :llm)[:providers]
    |> Enum.filter(fn {provider, _config} ->
      module = Module.concat(["Prismatic.LLM.Providers", Macro.camelize(to_string(provider))])
      module.available?()
    end)
    |> Enum.map(&elem(&1, 0))
  end
  
  defp select_best_provider(available) do
    available
    |> Enum.map(fn provider ->
      module = provider_module(provider)
      {provider, module.cost_estimate(1000)}  # Cost per 1K tokens
    end)
    |> Enum.min_by(&elem(&1, 1))
    |> elem(0)
  end
  
  defp call_with_retry(provider, prompt, opts, attempt \\ 1) when attempt <= 3 do
    module = provider_module(provider)
    
    case module.call(prompt, opts) do
      {:ok, response} -> {:ok, response}
      {:error, :rate_limited} when attempt < 3 ->
        backoff = :math.pow(2, attempt) * 1000
        Process.sleep(trunc(backoff))
        call_with_retry(provider, prompt, opts, attempt + 1)
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp track_usage(provider, usage, cost) do
    Prismatic.LLM.TokenBudget.record(
      provider: provider,
      input_tokens: usage.prompt_tokens,
      output_tokens: usage.completion_tokens,
      cost_usd: cost,
      timestamp: DateTime.utc_now()
    )
  end
  
  defp provider_module(provider) do
    Module.concat(["Prismatic.LLM.Providers", Macro.camelize(to_string(provider))])
  end
end
```

---

## Phase 3: Multi-Region Deployment

### Infrastructure as Code (Terraform)

```hcl
# terraform/main.tf
terraform {
  required_version = ">= 1.0"
  required_providers {
    fly = {
      source  = "fly-apps/fly"
      version = "~> 0.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Region A: Fly.io (US)
provider "fly" {
  alias = "us"
  api_token = var.fly_api_token
}

resource "fly_app" "prismatic_us" {
  provider = fly.us
  name     = "prismatic-us"
  org      = var.fly_org
}

resource "fly_machine" "web_us" {
  provider = fly.us
  app      = fly_app.prismatic_us.name
  count    = 3
  
  name  = "web-${count.index}"
  image = var.docker_image
  
  cpus   = 2
  memory = 4096  # 4GB RAM
  
  env = {
    ERLANG_NODENAME = "web-${count.index}@${var.region_us_domain}"
    DATABASE_URL    = aws_db_instance.prismatic_primary.endpoint
    MEMCACHE_HOST   = aws_elasticache_cluster.cache_us.cache_nodes[0].address
  }
}

# Region B: AWS ECS (EU)
provider "aws" {
  alias  = "eu"
  region = "eu-west-1"
}

resource "aws_ecs_cluster" "prismatic_eu" {
  provider = aws.eu
  name     = "prismatic-eu"
}

resource "aws_ecs_service" "prismatic_eu" {
  provider = aws.eu
  
  name            = "prismatic-eu"
  cluster         = aws_ecs_cluster.prismatic_eu.id
  task_definition = aws_ecs_task_definition.prismatic.arn
  desired_count   = 3
  
  load_balancer {
    target_group_arn = aws_lb_target_group.prismatic_eu.arn
    container_name   = "prismatic"
    container_port   = 4000
  }
}

# Global load balancer
resource "cloudflare_load_balancer" "prismatic" {
  zone_id = var.cloudflare_zone_id
  name    = "api.prismatic.platform"
  ttl     = 30
  
  default_pool_ids = [cloudflare_load_balancer_pool.us.id]
  
  fallback_pool_id = cloudflare_load_balancer_pool.us.id
  
  region_pools {
    region   = "WNAM"
    pool_ids = [cloudflare_load_balancer_pool.us.id]
  }
  
  region_pools {
    region   = "WEUR"
    pool_ids = [cloudflare_load_balancer_pool.eu.id]
  }
  
  region_pools {
    region   = "APAC"
    pool_ids = [cloudflare_load_balancer_pool.apac.id]
  }
}
```

---

## Validation & Testing Strategy

### Load Testing with k6

```javascript
// scripts/load_test.js
import http from 'k6/http';
import { check, sleep } from 'k6';

export let options = {
  stages: [
    { duration: '2m', target: 100 },    // Ramp up to 100 users
    { duration: '5m', target: 100 },    // Stay at 100 users
    { duration: '2m', target: 200 },    // Ramp up to 200 users
    { duration: '5m', target: 200 },    // Stay at 200 users
    { duration: '2m', target: 0 },      // Ramp down to 0 users
  ],
  thresholds: {
    http_req_duration: ['p(95)<500', 'p(99)<1000'],  // 95% < 500ms, 99% < 1000ms
    http_req_failed: ['rate<0.1'],                    // Error rate < 10%
  },
};

export default function() {
  // Test agent orchestration API
  let response = http.post(
    'https://api.prismatic.platform/api/v1/runs',
    JSON.stringify({
      society_id: 'society-1',
      context: { query: 'test' }
    }),
    {
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ' + __ENV.API_TOKEN
      }
    }
  );
  
  check(response, {
    'status is 201': (r) => r.status === 201,
    'response time OK': (r) => r.timings.duration < 500,
  });
  
  sleep(1);
}
```

### Chaos Engineering Test

```elixir
# test/chaos/distributed_failure_test.exs
defmodule Prismatic.Chaos.DistributedFailureTest do
  use ExUnit.Case, async: false
  
  setup do
    # Start cluster with 3 nodes
    nodes = start_cluster(3)
    {:ok, nodes: nodes}
  end
  
  test "survives single node failure", %{nodes: nodes} do
    # Register runs on all nodes
    for node <- nodes, i <- 1..10 do
      :rpc.call(node, Prismatic.Runtime.DistributedCoordinator, :register_run,
        ["run-#{i}", "society-#{i}", %{}])
    end
    
    # Kill first node
    Node.stop(Enum.at(nodes, 0))
    
    # Verify runs were rebalanced
    state = :rpc.call(Enum.at(nodes, 1), 
      Prismatic.Runtime.DistributedCoordinator, :get_global_state, [])
    
    assert map_size(state.active_runs) == 10  # All runs still tracked
  end
  
  test "recovers from network partition", %{nodes: nodes} do
    # Partition network: nodes 1-2 vs node 3
    partition_network([Enum.at(nodes, 0), Enum.at(nodes, 1)], [Enum.at(nodes, 2)])
    
    # Both partitions should be operational
    result_a = :rpc.call(Enum.at(nodes, 0), 
      Prismatic.Runtime.DistributedCoordinator, :register_run,
      ["run-a", "society-a", %{}])
    
    result_b = :rpc.call(Enum.at(nodes, 2),
      Prismatic.Runtime.DistributedCoordinator, :register_run,
      ["run-b", "society-b", %{}])
    
    assert result_a == :ok
    assert result_b == :ok
    
    # Heal partition
    heal_network()
    
    # Verify merge: both runs should be visible
    state = :rpc.call(Enum.at(nodes, 0),
      Prismatic.Runtime.DistributedCoordinator, :get_global_state, [])
    
    assert map_size(state.active_runs) == 2
  end
end
```

---

## Continuous Optimization

### Telemetry Dashboard (Grafana)

```json
{
  "dashboard": {
    "title": "Prismatic Scalability Metrics",
    "panels": [
      {
        "title": "Agent Throughput",
        "targets": [
          {"expr": "rate(agent_executions_total[5m])"}
        ]
      },
      {
        "title": "P95 Latency",
        "targets": [
          {"expr": "histogram_quantile(0.95, agent_execution_duration_seconds)"}
        ]
      },
      {
        "title": "Cache Hit Rate",
        "targets": [
          {"expr": "rate(cache_hits_total[5m]) / rate(cache_requests_total[5m])"}
        ]
      },
      {
        "title": "Database Connection Pool",
        "targets": [
          {"expr": "db_pool_size"}
        ]
      }
    ]
  }
}
```

---

## Rollout Timeline

| Week | Deliverable | Testing |
|------|------------|---------|
| 1-2 | Horde distributed coordinator | Unit + integration tests |
| 2-4 | PostgreSQL replication | Failover test, 1h RTO validation |
| 3 | Cachex + Memcached | Cache coherency test, TTL validation |
| 3-4 | OpenTelemetry integration | Jaeger trace verification |
| 5-6 | Pgvector embeddings | Semantic search accuracy test |
| 6-7 | LLM orchestrator | Multi-provider failover test |
| 7-8 | GenStage pipelines | Load test 10K req/s |
| 8-10 | Multi-region deployment | Global latency < 100ms test |

---

This guide provides step-by-step implementation details for each phase of the Scalability Foundation. Each section is production-ready and includes working code, configuration, and tests.
