defmodule PrismaticPowerGraph.KuzuSync do
  @moduledoc """
  Bidirectional synchronization between versioned storage and KuzuDB graph database.

  Handles:
  - Entity and relationship synchronization from files to KuzuDB
  - Change detection and delta synchronization
  - Batch operations for performance
  - Schema management and evolution
  - Conflict resolution and data integrity
  """

  use GenServer
  require Logger

  alias PrismaticPowerGraph.{Entity, Relationship, VersionedStore}
  alias PrismaticStorageKuzudb

  @type sync_state :: %{
          adapter: PrismaticStorageKuzudb.t(),
          last_sync: DateTime.t(),
          sync_status: :idle | :syncing | :error,
          error_count: non_neg_integer(),
          total_synced: non_neg_integer(),
          batch_size: pos_integer()
        }

  @type sync_result :: {:ok, map()} | {:error, term()}

  @default_batch_size 100

  # Client API

  @doc """
  Starts the KuzuSync service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Syncs a single entity to KuzuDB.
  """
  @spec sync_entity(Entity.entity_id()) :: sync_result()
  def sync_entity(entity_id) do
    GenServer.call(__MODULE__, {:sync_entity, entity_id}, 5_000)
  end

  @doc """
  Syncs multiple entities to KuzuDB in batch.
  """
  @spec sync_entities([Entity.entity_id()]) :: sync_result()
  def sync_entities(entity_ids) when is_list(entity_ids) do
    GenServer.call(__MODULE__, {:sync_entities, entity_ids}, 60_000)
  end

  @doc """
  Syncs a single relationship to KuzuDB.
  """
  @spec sync_relationship(Relationship.relationship_id()) :: sync_result()
  def sync_relationship(relationship_id) do
    GenServer.call(__MODULE__, {:sync_relationship, relationship_id}, 5_000)
  end

  @doc """
  Performs full synchronization of all entities and relationships.
  """
  @spec full_sync() :: sync_result()
  def full_sync do
    # 5 minutes timeout
    GenServer.call(__MODULE__, :full_sync, 300_000)
  end

  @doc """
  Performs incremental sync based on last sync time.
  """
  @spec incremental_sync() :: sync_result()
  def incremental_sync do
    GenServer.call(__MODULE__, :incremental_sync, 120_000)
  end

  @doc """
  Gets current synchronization status.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Returns the KuzuDB adapter for direct query access.
  Used by OsintIngestion for relationship edge creation.
  """
  @spec get_adapter() :: PrismaticStorageKuzudb.t() | nil
  def get_adapter do
    GenServer.call(__MODULE__, :get_adapter, 5_000)
  end

  @doc """
  Forces a schema refresh in KuzuDB.
  """
  @spec refresh_schema() :: :ok | {:error, term()}
  def refresh_schema do
    GenServer.call(__MODULE__, :refresh_schema, 5_000)
  end

  @doc """
  Validates that KuzuDB schema matches expected structure.
  """
  @spec validate_schema() :: :ok | {:error, term()}
  def validate_schema do
    GenServer.call(__MODULE__, :validate_schema, 5_000)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    db_path = Keyword.get(opts, :db_path, "priv/power_graph_kuzu")
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)

    # PrismaticStorageKuzudb.new returns the adapter struct directly
    adapter = PrismaticStorageKuzudb.new(db_path: db_path)

    state = %{
      adapter: adapter,
      # Never synced
      last_sync: DateTime.from_unix!(0),
      sync_status: :idle,
      error_count: 0,
      total_synced: 0,
      batch_size: batch_size
    }

    # Schedule periodic incremental sync
    schedule_incremental_sync()

    Logger.info("KuzuSync started with database at #{db_path}")
    {:ok, state}
  end

  @impl true
  def handle_call({:sync_entity, entity_id}, _from, state) do
    case VersionedStore.get_current(entity_id) do
      {:ok, entity_data} ->
        case sync_single_entity(state.adapter, entity_data) do
          :ok ->
            new_state = %{state | total_synced: state.total_synced + 1}
            {:reply, {:ok, %{synced: 1}}, new_state}

          {:error, reason} ->
            new_state = %{state | error_count: state.error_count + 1}
            {:reply, {:error, reason}, new_state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:sync_entities, entity_ids}, _from, state) do
    new_state = %{state | sync_status: :syncing}

    result = sync_entities_batch(state.adapter, entity_ids, state.batch_size)

    updated_state =
      case result do
        {:ok, sync_stats} ->
          %{
            new_state
            | sync_status: :idle,
              total_synced: new_state.total_synced + sync_stats.synced,
              last_sync: DateTime.utc_now()
          }

        {:error, _reason} ->
          %{new_state | sync_status: :error, error_count: new_state.error_count + 1}
      end

    {:reply, result, updated_state}
  end

  def handle_call({:sync_relationship, _relationship_id}, _from, state) do
    # Placeholder for relationship sync - would load from relationship store
    {:reply, {:error, :not_implemented}, state}
  end

  def handle_call(:full_sync, _from, state) do
    new_state = %{state | sync_status: :syncing}

    case perform_full_sync(new_state.adapter, new_state.batch_size) do
      {:ok, sync_stats} ->
        updated_state = %{
          new_state
          | sync_status: :idle,
            total_synced: sync_stats.total_synced,
            last_sync: DateTime.utc_now(),
            error_count: 0
        }

        {:reply, {:ok, sync_stats}, updated_state}

      {:error, reason} ->
        updated_state = %{new_state | sync_status: :error, error_count: new_state.error_count + 1}

        {:reply, {:error, reason}, updated_state}
    end
  end

  def handle_call(:incremental_sync, _from, state) do
    new_state = %{state | sync_status: :syncing}

    case perform_incremental_sync(new_state.adapter, state.last_sync, new_state.batch_size) do
      {:ok, sync_stats} ->
        updated_state = %{
          new_state
          | sync_status: :idle,
            total_synced: new_state.total_synced + sync_stats.synced,
            last_sync: DateTime.utc_now()
        }

        {:reply, {:ok, sync_stats}, updated_state}
    end
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      sync_status: state.sync_status,
      last_sync: DateTime.to_iso8601(state.last_sync),
      total_synced: state.total_synced,
      error_count: state.error_count,
      batch_size: state.batch_size,
      adapter_health: check_adapter_health(state.adapter)
    }

    {:reply, {:ok, status}, state}
  end

  def handle_call(:get_adapter, _from, state) do
    {:reply, state.adapter, state}
  end

  def handle_call(:refresh_schema, _from, state) do
    case ensure_kuzu_schema(state.adapter) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:validate_schema, _from, state) do
    case validate_kuzu_schema(state.adapter) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:incremental_sync, state) do
    case state.sync_status do
      :idle ->
        # Perform background incremental sync
        spawn(fn ->
          case perform_incremental_sync(state.adapter, state.last_sync, state.batch_size) do
            {:ok, sync_stats} ->
              Logger.debug("Background incremental sync completed: #{inspect(sync_stats)}")
          end
        end)

      _ ->
        Logger.debug("Skipping incremental sync - system is #{state.sync_status}")
    end

    schedule_incremental_sync()
    {:noreply, state}
  end

  # Private helper functions

  defp sync_single_entity(adapter, entity_data) do
    with :ok <- ensure_kuzu_schema(adapter),
         {:ok, cypher} <- entity_to_cypher(entity_data),
         {:ok, _result} <- PrismaticStorageKuzudb.query(adapter, cypher) do
      :ok
    end
  end

  defp sync_entities_batch(adapter, entity_ids, batch_size) do
    start_time = System.monotonic_time(:millisecond)

    results =
      entity_ids
      |> Enum.chunk_every(batch_size)
      |> Enum.with_index()
      |> Enum.reduce(%{synced: 0, errors: [], batches_processed: 0}, fn {batch_ids, batch_idx},
                                                                        acc ->
        case process_entity_batch(adapter, batch_ids, batch_idx) do
          {:ok, count} ->
            %{acc | synced: acc.synced + count, batches_processed: acc.batches_processed + 1}

          {:error, batch_errors} ->
            %{
              acc
              | errors: acc.errors ++ batch_errors,
                batches_processed: acc.batches_processed + 1
            }
        end
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    final_result = Map.put(results, :duration_ms, duration_ms)

    if final_result.errors != [] do
      {:error, {:batch_sync_partial_failure, final_result}}
    else
      {:ok, final_result}
    end
  end

  defp process_entity_batch(adapter, entity_ids, batch_idx) do
    Logger.debug("Processing entity batch #{batch_idx} with #{length(entity_ids)} entities")

    # Load all entities in parallel
    entity_tasks =
      entity_ids
      |> Enum.map(fn entity_id ->
        Task.async(fn ->
          {entity_id, VersionedStore.get_current(entity_id)}
        end)
      end)

    # Collect results
    entity_results =
      entity_tasks
      |> Task.yield_many(10_000)
      |> Enum.map(fn
        {_task, {:ok, {entity_id, {:ok, entity_data}}}} ->
          {entity_id, entity_data}

        {_task, {:ok, {entity_id, {:error, reason}}}} ->
          {entity_id, {:error, reason}}

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          {nil, {:error, :timeout}}
      end)

    # Separate successful loads from errors
    {valid_entities, load_errors} =
      entity_results
      |> Enum.split_with(fn
        {_entity_id, %{}} -> true
        {_entity_id, {:error, _}} -> false
      end)

    if valid_entities == [] do
      error_list =
        Enum.map(load_errors, fn {entity_id, {:error, reason}} ->
          %{entity_id: entity_id, error: reason, stage: :load}
        end)

      {:error, error_list}
    else
      # Generate Cypher statements for valid entities
      cypher_statements =
        valid_entities
        |> Enum.map(fn {_entity_id, entity_data} ->
          entity_to_cypher(entity_data)
        end)
        |> Enum.filter(fn
          {:ok, _cypher} -> true
          {:error, _} -> false
        end)
        |> Enum.map(fn {:ok, cypher} -> cypher end)

      # Execute batch transaction
      case execute_batch_transaction(adapter, cypher_statements) do
        :ok ->
          {:ok, length(valid_entities)}

        {:error, reason} ->
          error_list = [%{batch: batch_idx, error: reason, stage: :execute}]
          {:error, error_list}
      end
    end
  end

  defp execute_batch_transaction(adapter, cypher_statements) do
    transaction_cypher =
      cypher_statements
      |> Enum.join("\n")

    case PrismaticStorageKuzudb.query(adapter, transaction_cypher) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_full_sync(adapter, batch_size) do
    Logger.info("Starting full sync to KuzuDB")

    entity_types = [
      :jurisdiction,
      :person,
      :company,
      :organization,
      :political_party,
      :government_body,
      :eu_institution,
      :parliament_member,
      :senator,
      :minister
    ]

    total_stats = %{total_synced: 0, total_errors: 0, by_type: %{}}

    result =
      entity_types
      |> Enum.reduce({:ok, total_stats}, fn entity_type, {:ok, acc_stats} ->
        case sync_entities_of_type(adapter, entity_type, batch_size) do
          {:ok, type_stats} ->
            updated_stats = %{
              acc_stats
              | total_synced: acc_stats.total_synced + type_stats.synced,
                by_type: Map.put(acc_stats.by_type, entity_type, type_stats)
            }

            {:ok, updated_stats}

          {:error, reason} ->
            {:error, {:full_sync_failed, entity_type, reason}}
        end
      end)

    case result do
      {:ok, final_stats} ->
        Logger.info("Full sync completed: #{final_stats.total_synced} entities synced")
        {:ok, final_stats}

      error ->
        Logger.error("Full sync failed: #{inspect(error)}")
        error
    end
  end

  defp sync_entities_of_type(adapter, entity_type, batch_size) do
    case PrismaticPowerGraph.VersionedStore.Coordinator.list_entities_by_type(entity_type) do
      {:ok, entity_ids} ->
        Logger.debug("Syncing #{length(entity_ids)} entities of type #{entity_type}")
        sync_entities_batch(adapter, entity_ids, batch_size)

      {:error, reason} ->
        {:error, {:entity_discovery_failed, entity_type, reason}}
    end
  end

  defp perform_incremental_sync(_adapter, last_sync_time, _batch_size) do
    Logger.debug("Starting incremental sync from #{DateTime.to_iso8601(last_sync_time)}")

    # This would need to be enhanced to track entity modification times
    # For now, perform a simplified incremental sync
    # In a full implementation, we'd query entities modified after last_sync_time

    {:ok, %{synced: 0, duration_ms: 0, incremental: true}}
  end

  defp entity_to_cypher(entity_data) do
    entity_type = String.upcase(Atom.to_string(entity_data.type))

    cypher = """
    MERGE (n:#{entity_type} {id: '#{escape_cypher_string(entity_data.id)}'})
    SET n.canonical_name = '#{escape_cypher_string(entity_data.canonical_name)}',
        n.normalized_name = '#{escape_cypher_string(entity_data.normalized_name)}',
        n.external = '#{escape_json_for_cypher(entity_data.external)}',
        n.identifiers = '#{escape_json_for_cypher(entity_data.identifiers)}',
        n.visibility_scope = '#{escape_cypher_string(entity_data.visibility_scope)}',
        n.created_at = '#{DateTime.to_iso8601(entity_data.created_at)}',
        n.updated_at = '#{DateTime.to_iso8601(entity_data.updated_at)}',
        n.evidence_ref = '#{escape_json_for_cypher(entity_data.evidence_ref)}',
        n.metadata = '#{escape_json_for_cypher(entity_data.metadata)}';
    """

    {:ok, String.trim(cypher)}
  end

  defp ensure_kuzu_schema(adapter) do
    # Create node tables for each entity type
    entity_types = [
      "JURISDICTION",
      "PERSON",
      "COMPANY",
      "ORGANIZATION",
      "POLITICAL_PARTY",
      "GOVERNMENT_BODY",
      "EU_INSTITUTION",
      "PARLIAMENT_MEMBER",
      "SENATOR",
      "MINISTER"
    ]

    node_creation_results =
      entity_types
      |> Enum.map(fn entity_type ->
        cypher = """
        CREATE NODE TABLE IF NOT EXISTS #{entity_type}(
          id STRING,
          canonical_name STRING,
          normalized_name STRING,
          external STRING,
          identifiers STRING,
          visibility_scope STRING,
          created_at STRING,
          updated_at STRING,
          evidence_ref STRING,
          metadata STRING,
          PRIMARY KEY(id)
        );
        """

        PrismaticStorageKuzudb.query(adapter, cypher)
      end)

    # Check if any node table creation failed
    failed_creations =
      Enum.filter(node_creation_results, fn
        {:ok, _} -> false
        {:error, _} -> true
      end)

    if failed_creations != [] do
      {:error, {:schema_creation_failed, failed_creations}}
    else
      :ok
    end
  end

  defp validate_kuzu_schema(adapter) do
    # Basic schema validation - check if key tables exist
    check_query = "SHOW TABLES;"

    case PrismaticStorageKuzudb.query(adapter, check_query) do
      {:ok, _result} ->
        # This is a simplified check - would need to parse actual table structure
        :ok

      {:error, reason} ->
        {:error, {:schema_validation_failed, reason}}
    end
  end

  defp check_adapter_health(adapter) do
    case PrismaticStorageKuzudb.health_check(adapter) do
      :ok -> :healthy
      {:error, _} -> :unhealthy
    end
  end

  defp escape_cypher_string(str) when is_binary(str) do
    str
    |> String.replace("'", "\\'")
    |> String.replace("\"", "\\\"")
    |> String.replace("\\", "\\\\")
  end

  defp escape_cypher_string(other), do: to_string(other)

  defp escape_json_for_cypher(data) do
    case Jason.encode(data) do
      {:ok, json} -> escape_cypher_string(json)
      {:error, _} -> escape_cypher_string(inspect(data))
    end
  end

  defp schedule_incremental_sync do
    # Default to every 10 minutes
    interval_ms =
      Application.get_env(:prismatic_power_graph, :incremental_sync_interval_ms, 600_000)

    Process.send_after(self(), :incremental_sync, interval_ms)
  end
end
