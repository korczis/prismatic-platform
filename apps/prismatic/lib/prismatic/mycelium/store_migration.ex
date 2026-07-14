defmodule Prismatic.Mycelium.StoreMigration do
  @moduledoc """
  Utilities for migrating data between MemoryStore (ETS) and KuzuStore (KuzuDB).

  Provides seamless fallback and bi-directional migration capabilities for
  the Epistemic Graph storage layer.

  ## Features

  - **Fallback Strategy** - Automatically fallback to MemoryStore when KuzuDB unavailable
  - **Bidirectional Migration** - Migrate data between ETS and KuzuDB
  - **Batch Operations** - Efficient bulk migration with progress tracking
  - **Data Verification** - Integrity checks after migration
  - **Zero Downtime** - Migrate while system is running

  ## Usage

      # Check if KuzuDB is available
      if StoreMigration.kuzu_available?() do
        # Use KuzuStore
      else
        # Fallback to MemoryStore
      end

      # Migrate from ETS to KuzuDB
      {:ok, stats} = StoreMigration.migrate_to_kuzu(batch_size: 100)

      # Migrate from KuzuDB to ETS (for testing/development)
      {:ok, stats} = StoreMigration.migrate_to_memory()

      # Verify data consistency
      {:ok, report} = StoreMigration.verify_consistency()

  ## Configuration

      config :prismatic, Prismatic.Mycelium,
        # Primary store: :kuzu or :memory
        primary_store: :kuzu,
        # Fallback to memory if KuzuDB unavailable
        fallback_enabled: true,
        # Auto-migrate on startup
        auto_migrate: false

  ## Migration Strategy

  1. **Development** - Use MemoryStore for fast iteration
  2. **Testing** - Use KuzuStore for integration tests
  3. **Production** - Use KuzuStore with MemoryStore fallback
  """

  alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
  alias Prismatic.Mycelium.KuzuStore
  require Logger

  defmodule StoreUnavailableError do
    @moduledoc """
    Raised when the configured primary graph store (KuzuDB) is unavailable
    and fallback to `Prismatic.Mycelium.EpistemicGraph.MemoryStore` is disabled
    via `config :prismatic, Prismatic.Mycelium, fallback_enabled: false`.
    """
    defexception [:message]
  end

  @type store_type :: :memory | :kuzu
  @type migration_stats :: %{
          nodes_migrated: non_neg_integer(),
          edges_migrated: non_neg_integer(),
          duration_ms: non_neg_integer(),
          errors: [term()]
        }

  @doc """
  Checks if KuzuDB is available and operational.

  ## Returns

  - `true` if KuzuDB can be reached and queried
  - `false` if KuzuDB is unavailable or misconfigured

  ## Examples

      iex> StoreMigration.kuzu_available?()
      true
  """
  @spec kuzu_available?() :: boolean()
  def kuzu_available? do
    adapter = Application.get_env(:prismatic, Prismatic.Mycelium.KuzuStore)[:adapter]

    if adapter do
      # Try a simple query to verify connectivity
      case PrismaticStorageKuzudb.query(adapter, {:cypher, "RETURN 1 as result"}) do
        {:ok, _} -> true
        {:error, _} -> false
      end
    else
      false
    end
  rescue
    _ in [FunctionClauseError, ArgumentError, RuntimeError] -> false
  end

  @doc """
  Gets the configured primary store type.

  ## Returns

  - `:kuzu` - Use KuzuDB (persistent)
  - `:memory` - Use ETS (in-memory)

  Defaults to `:kuzu` if not configured.
  """
  @spec primary_store() :: store_type()
  def primary_store do
    Application.get_env(:prismatic, Prismatic.Mycelium, [])
    |> Keyword.get(:primary_store, :kuzu)
  end

  @doc """
  Gets the active store module based on availability and configuration.

  ## Returns

  - `Prismatic.Mycelium.KuzuStore` if KuzuDB available and configured
  - `Prismatic.Mycelium.EpistemicGraph.MemoryStore` as fallback

  ## Examples

      iex> store_module = StoreMigration.active_store()
      iex> {:ok, node} = store_module.insert_node(:belief, %{claim: "test"})
  """
  @spec active_store() :: module()
  def active_store do
    fallback_enabled =
      Application.get_env(:prismatic, Prismatic.Mycelium, [])
      |> Keyword.get(:fallback_enabled, true)

    case {primary_store(), kuzu_available?()} do
      {:kuzu, true} ->
        KuzuStore

      {:kuzu, false} when fallback_enabled ->
        Logger.warning("[StoreMigration] KuzuDB unavailable, falling back to MemoryStore")

        MemoryStore

      {:kuzu, false} ->
        raise StoreUnavailableError, message: "KuzuDB unavailable and fallback disabled"

      {:memory, _} ->
        MemoryStore
    end
  end

  @doc """
  Migrates all data from MemoryStore (ETS) to KuzuStore (KuzuDB).

  ## Options

  - `:batch_size` - Number of nodes to migrate per batch (default: 100)
  - `:verify` - Verify data after migration (default: true)

  ## Returns

  - `{:ok, migration_stats}` on success
  - `{:error, reason}` on failure

  ## Examples

      iex> {:ok, stats} = StoreMigration.migrate_to_kuzu(batch_size: 50)
      iex> stats.nodes_migrated
      150
  """
  @spec migrate_to_kuzu(keyword()) :: {:ok, migration_stats()} | {:error, term()}
  def migrate_to_kuzu(opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    verify = Keyword.get(opts, :verify, true)

    Logger.info("[StoreMigration] Starting migration: MemoryStore -> KuzuStore")

    start_time = System.monotonic_time(:millisecond)

    with {:ok, nodes} <- MemoryStore.list_nodes(),
         {:ok, edges} <- get_all_edges_from_memory() do
      # Migrate nodes in batches
      {nodes_migrated, node_errors} = migrate_nodes_to_kuzu(nodes, batch_size)

      # Migrate edges in batches
      {edges_migrated, edge_errors} = migrate_edges_to_kuzu(edges, batch_size)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      stats = %{
        nodes_migrated: nodes_migrated,
        edges_migrated: edges_migrated,
        duration_ms: duration_ms,
        errors: node_errors ++ edge_errors
      }

      Logger.info(
        "[StoreMigration] Migration complete: #{nodes_migrated} nodes, #{edges_migrated} edges in #{duration_ms}ms"
      )

      if verify do
        case verify_consistency() do
          {:ok, _report} ->
            {:ok, stats}

          {:error, reason} ->
            Logger.error("[StoreMigration] Verification failed: #{inspect(reason)}")
            {:error, {:verification_failed, reason}}
        end
      else
        {:ok, stats}
      end
    else
      error ->
        Logger.error("[StoreMigration] Migration failed: #{inspect(error)}")
        error
    end
  end

  @doc """
  Migrates all data from KuzuStore (KuzuDB) to MemoryStore (ETS).

  Useful for:
  - Switching back to in-memory storage for development
  - Creating snapshots for testing
  - Emergency fallback scenarios

  ## Options

  - `:batch_size` - Number of nodes to migrate per batch (default: 100)
  - `:clear_target` - Clear MemoryStore before migration (default: true)

  ## Returns

  - `{:ok, migration_stats}` on success
  - `{:error, reason}` on failure
  """
  @spec migrate_to_memory(keyword()) :: {:ok, migration_stats()} | {:error, term()}
  def migrate_to_memory(opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    clear_target = Keyword.get(opts, :clear_target, true)

    Logger.info("[StoreMigration] Starting migration: KuzuStore -> MemoryStore")

    if clear_target do
      MemoryStore.clear()
    end

    start_time = System.monotonic_time(:millisecond)

    with {:ok, nodes} <- KuzuStore.list_nodes(),
         {:ok, edges} <- get_all_edges_from_kuzu(nodes) do
      # Migrate nodes
      {nodes_migrated, node_errors} = migrate_nodes_to_memory(nodes, batch_size)

      # Migrate edges
      {edges_migrated, edge_errors} = migrate_edges_to_memory(edges, batch_size)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      stats = %{
        nodes_migrated: nodes_migrated,
        edges_migrated: edges_migrated,
        duration_ms: duration_ms,
        errors: node_errors ++ edge_errors
      }

      Logger.info(
        "[StoreMigration] Migration complete: #{nodes_migrated} nodes, #{edges_migrated} edges in #{duration_ms}ms"
      )

      {:ok, stats}
    else
      error ->
        Logger.error("[StoreMigration] Migration failed: #{inspect(error)}")
        error
    end
  end

  @doc """
  Verifies data consistency between MemoryStore and KuzuStore.

  ## Returns

  - `{:ok, report}` with consistency metrics
  - `{:error, reason}` if verification cannot be performed

  ## Report Fields

  - `:total_nodes` - Total nodes in each store
  - `:total_edges` - Total edges in each store
  - `:node_diff` - Difference in node counts
  - `:edge_diff` - Difference in edge counts
  - `:consistent?` - Boolean indicating if stores are consistent
  """
  @spec verify_consistency() :: {:ok, map()} | {:error, term()}
  def verify_consistency do
    with {:ok, memory_nodes} <- MemoryStore.list_nodes(),
         {:ok, kuzu_nodes} <- KuzuStore.list_nodes() do
      memory_node_count = length(memory_nodes)
      kuzu_node_count = length(kuzu_nodes)

      # Get edge counts
      memory_edge_count = count_edges_in_memory(memory_nodes)
      kuzu_edge_count = count_edges_in_kuzu(kuzu_nodes)

      node_diff = kuzu_node_count - memory_node_count
      edge_diff = kuzu_edge_count - memory_edge_count

      report = %{
        total_nodes: %{memory: memory_node_count, kuzu: kuzu_node_count},
        total_edges: %{memory: memory_edge_count, kuzu: kuzu_edge_count},
        node_diff: node_diff,
        edge_diff: edge_diff,
        consistent?: node_diff == 0 && edge_diff == 0
      }

      if report.consistent? do
        Logger.info(
          "[StoreMigration] Stores are consistent: #{memory_node_count} nodes, #{memory_edge_count} edges"
        )
      else
        Logger.warning(
          "[StoreMigration] Stores are INCONSISTENT: node_diff=#{node_diff}, edge_diff=#{edge_diff}"
        )
      end

      {:ok, report}
    else
      error ->
        Logger.error("[StoreMigration] Verification failed: #{inspect(error)}")
        error
    end
  end

  # Private Helper Functions

  defp get_all_edges_from_memory do
    {:ok, nodes} = MemoryStore.list_nodes()

    edges =
      nodes
      |> Enum.flat_map(fn node ->
        {:ok, node_edges} = MemoryStore.get_edges(node.id)
        node_edges
      end)
      |> Enum.uniq_by(fn edge -> {edge.from, edge.to, edge.relation} end)

    {:ok, edges}
  end

  defp get_all_edges_from_kuzu(nodes) do
    edges =
      nodes
      |> Enum.flat_map(fn node ->
        case KuzuStore.get_edges(node.id) do
          {:ok, node_edges} -> node_edges
          {:error, _} -> []
        end
      end)
      |> Enum.uniq_by(fn edge -> {edge.from, edge.to, edge.relation} end)

    {:ok, edges}
  end

  defp migrate_nodes_to_kuzu(nodes, batch_size) do
    nodes
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce({0, []}, fn batch, {count, errors} ->
      results =
        Enum.map(batch, fn node ->
          KuzuStore.insert_node(
            node.type,
            node.content,
            confidence: node.confidence,
            entropy: node.entropy,
            source: node.source,
            context: node.context,
            provenance: node.provenance,
            metadata: node.metadata
          )
        end)

      successful = Enum.count(results, fn {:ok, _} -> true end)
      failed = Enum.filter(results, fn {:error, _} -> true end)

      {count + successful, errors ++ failed}
    end)
  end

  defp migrate_edges_to_kuzu(edges, batch_size) do
    edges
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce({0, []}, fn batch, {count, errors} ->
      results =
        Enum.map(batch, fn edge ->
          KuzuStore.link_nodes(
            edge.from,
            edge.to,
            edge.relation,
            edge.weight,
            edge.metadata
          )
        end)

      successful = Enum.count(results, fn {:ok, _} -> true end)
      failed = Enum.filter(results, fn {:error, _} -> true end)

      {count + successful, errors ++ failed}
    end)
  end

  defp migrate_nodes_to_memory(nodes, batch_size) do
    nodes
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce({0, []}, fn batch, {count, errors} ->
      results =
        Enum.map(batch, fn node ->
          MemoryStore.insert_node(
            node.type,
            node.content,
            confidence: node.confidence,
            entropy: node.entropy,
            source: node.source,
            context: node.context,
            provenance: node.provenance,
            metadata: node.metadata
          )
        end)

      successful = Enum.count(results, fn {:ok, _} -> true end)
      failed = Enum.filter(results, fn {:error, _} -> true end)

      {count + successful, errors ++ failed}
    end)
  end

  defp migrate_edges_to_memory(edges, batch_size) do
    edges
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce({0, []}, fn batch, {count, errors} ->
      results =
        Enum.map(batch, fn edge ->
          MemoryStore.link_nodes(
            edge.from,
            edge.to,
            edge.relation,
            edge.weight,
            edge.metadata
          )
        end)

      successful = Enum.count(results, fn {:ok, _} -> true end)
      failed = Enum.filter(results, fn {:error, _} -> true end)

      {count + successful, errors ++ failed}
    end)
  end

  defp count_edges_in_memory(_nodes) do
    {:ok, edges} = get_all_edges_from_memory()
    length(edges)
  end

  defp count_edges_in_kuzu(_nodes) do
    case KuzuStore.stats() do
      {:ok, stats} -> stats.edge_count
      {:error, _} -> 0
    end
  end
end
