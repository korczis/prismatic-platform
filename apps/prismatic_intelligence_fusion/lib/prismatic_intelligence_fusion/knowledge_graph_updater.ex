defmodule PrismaticIntelligenceFusion.KnowledgeGraphUpdater do
  @moduledoc """
  Live knowledge graph updater for intelligence fusion pipeline.

  Connects intelligence fusion results to the KuzuDB-backed PrismaticPowerGraph,
  enabling real-time knowledge graph updates as intelligence is gathered and
  correlated across OSINT, DD, and Academy systems.

  ## Integration Architecture

  ```
  IntelligenceFusion Session
       |
       +--> OSINT Results (entities, relationships, findings)
       |         |
       |         v
       |    KnowledgeGraphUpdater
       |         |
       |         +--> PrismaticPowerGraph.put_entity/2 (versioned store)
       |         |
       |         +--> PrismaticPowerGraph.KuzuSync.sync_entity/1 (KuzuDB)
       |         |
       |         +--> PubSub "intelligence:graph:{session_id}"
       |
       +--> DD Entity (correlated)
       |         |
       |         v
       |    Link intelligence entity ↔ DD entity in graph
       |
       +--> Academy Cases
                 |
                 v
            Link entities to learning contexts in graph
  ```

  ## Real-Time Updates

  All graph updates are broadcast to:
  - `"intelligence:graph:{session_id}"` - Session-specific graph events
  - `"intelligence:fusion:global"` - System-wide fusion events
  - `"power_graph:updated"` - Global graph update events

  ## Performance

  Target: <200ms per entity update, <500ms for full session graph persistence.
  Uses batch operations when updating multiple related entities.
  """

  use GenServer

  alias PrismaticPowerGraph
  alias PrismaticPowerGraph.KuzuSync

  require Logger

  @pubsub_module PrismaticWeb.PubSub
  @timeout 60_000

  # Client API

  @doc """
  Start the knowledge graph updater.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Update the knowledge graph from a completed fusion session.

  Persists all intelligence artifacts from the fusion session into the
  KuzuDB-backed power graph, creating entities, relationships, and
  cross-system links.

  ## Parameters
  - `session_id` - Fusion session UUID
  - `fusion_state` - Complete fusion session state map
  - `verification_result` - Trinity Gate verification result

  ## Returns
  - `{:ok, graph_update_summary}` - Graph update summary with entity/relationship counts
  - `{:error, reason}` - Graph update failure
  """
  @spec update_from_session(String.t(), map(), map()) :: {:ok, map()} | {:error, any()}
  def update_from_session(session_id, fusion_state, verification_result \\ %{}) do
    GenServer.call(
      __MODULE__,
      {:update_from_session, session_id, fusion_state, verification_result},
      @timeout
    )
  end

  @doc """
  Add a single intelligence entity to the knowledge graph.

  Used for incremental updates during session execution.

  ## Parameters
  - `entity_id` - Intelligence entity UUID
  - `entity_data` - Entity data map
  - `session_id` - Associated fusion session ID

  ## Returns
  - `{:ok, entity_id}` - Entity stored in graph
  - `{:error, reason}` - Storage failure
  """
  @spec add_entity(String.t(), map(), String.t()) :: {:ok, String.t()} | {:error, any()}
  def add_entity(entity_id, entity_data, session_id) do
    GenServer.call(__MODULE__, {:add_entity, entity_id, entity_data, session_id}, @timeout)
  end

  @doc """
  Get knowledge graph statistics for intelligence fusion.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("Starting Intelligence Fusion Knowledge Graph Updater")

    state = %{
      started_at: DateTime.utc_now(),
      entities_added: 0,
      relationships_created: 0,
      sessions_persisted: 0,
      updates_failed: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    {:reply, {:ok, %{status: :healthy, uptime_seconds: uptime}}, state}
  end

  @impl true
  def handle_call({:update_from_session, session_id, fusion_state, verification_result}, _from, state) do
    Logger.info("KnowledgeGraphUpdater: Persisting session #{session_id} to power graph")

    start_time = System.monotonic_time(:millisecond)
    result = do_update_from_session(session_id, fusion_state, verification_result)
    elapsed_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("Knowledge graph update completed in #{elapsed_ms}ms for session #{session_id}")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_intelligence_fusion, :knowledge_graph, :updated],
      %{duration_ms: elapsed_ms},
      %{session_id: session_id}
    )

    case result do
      {:ok, summary} ->
        new_state = %{
          state |
          entities_added: state.entities_added + Map.get(summary, :entities_added, 0),
          relationships_created: state.relationships_created + Map.get(summary, :relationships_created, 0),
          sessions_persisted: state.sessions_persisted + 1
        }
        {:reply, {:ok, summary}, new_state}

      {:error, reason} ->
        new_state = %{state | updates_failed: state.updates_failed + 1}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:add_entity, entity_id, entity_data, session_id}, _from, state) do
    result = do_add_entity(entity_id, entity_data, session_id)

    case result do
      {:ok, _} ->
        new_state = %{state | entities_added: state.entities_added + 1}
        {:reply, result, new_state}

      {:error, _} ->
        new_state = %{state | updates_failed: state.updates_failed + 1}
        {:reply, result, new_state}
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    # Get power graph statistics
    power_graph_stats =
      case PrismaticPowerGraph.get_statistics() do
        {:ok, stats} -> stats
        _ -> %{}
      end

    stats = %{
      entities_added: state.entities_added,
      relationships_created: state.relationships_created,
      sessions_persisted: state.sessions_persisted,
      updates_failed: state.updates_failed,
      uptime_seconds: uptime_seconds,
      power_graph: power_graph_stats
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("KnowledgeGraphUpdater unhandled: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, _state) do
    Logger.info("Intelligence Fusion Knowledge Graph Updater terminating: #{inspect(reason)}")
    :ok
  end

  # Private implementation

  @spec do_update_from_session(String.t(), map(), map()) :: {:ok, map()} | {:error, any()}
  defp do_update_from_session(session_id, fusion_state, verification_result) do
    entity = Map.get(fusion_state, :entity, %{})
    osint_results = Map.get(fusion_state, :osint_results, %{})
    dd_entity_id = Map.get(fusion_state, :dd_entity_id)
    academy_cases = fusion_state[:academy_cases] || []

    # Build the intelligence entity for the graph
    intel_entity_id = build_intelligence_entity_id(session_id, entity)
    intel_entity_data = build_intelligence_entity_data(session_id, entity, osint_results, verification_result)

    # Track results
    entities_added = []
    relationships_created = []

    # 1. Store the main intelligence entity
    {entities_added, relationships_created} =
      case do_add_entity(intel_entity_id, intel_entity_data, session_id) do
        {:ok, _} ->
          {[intel_entity_id | entities_added], relationships_created}

        {:error, reason} ->
          Logger.warning("Failed to add intelligence entity: #{inspect(reason)}")
          {entities_added, relationships_created}
      end

    # 2. Store DD entity reference if available
    {entities_added, relationships_created} =
      if dd_entity_id do
        dd_graph_entity = build_dd_reference_entity(dd_entity_id, entity, session_id)

        case do_add_entity(dd_entity_id, dd_graph_entity, session_id) do
          {:ok, _} ->
            # Create intelligence→DD link
            rel_id = create_intelligence_dd_link(intel_entity_id, dd_entity_id, session_id)
            {[dd_entity_id | entities_added], [rel_id | relationships_created]}

          {:error, _} ->
            {entities_added, relationships_created}
        end
      else
        {entities_added, relationships_created}
      end

    # 3. Link Academy cases to intelligence entity
    academy_relationships =
      Enum.flat_map(academy_cases, fn case_id ->
        case link_academy_case(intel_entity_id, case_id, session_id) do
          {:ok, rel_id} -> [rel_id]
          {:error, _} -> []
        end
      end)

    # 4. Trigger KuzuDB sync for all new entities
    all_entity_ids = entities_added
    spawn_kuzu_sync(all_entity_ids, session_id)

    # 5. Publish graph update events
    publish_graph_update_event(session_id, entities_added, relationships_created ++ academy_relationships)

    summary = %{
      session_id: session_id,
      entities_added: length(entities_added),
      relationships_created: length(relationships_created) + length(academy_relationships),
      intelligence_entity_id: intel_entity_id,
      dd_entity_id: dd_entity_id,
      academy_cases_linked: length(academy_cases),
      verification_passed: Map.get(verification_result, :status) == :passed
    }

    {:ok, summary}
  rescue
    error ->
      Logger.error("Knowledge graph update failed: #{inspect(error)}")
      {:error, error}
  end

  @spec do_add_entity(String.t(), map(), String.t()) :: {:ok, String.t()} | {:error, any()}
  defp do_add_entity(entity_id, entity_data, session_id) do
    case PrismaticPowerGraph.put_entity(entity_id, entity_data) do
      {:ok, {_version, _entity}} ->
        Logger.debug("Added entity #{entity_id} to knowledge graph for session #{session_id}")
        {:ok, entity_id}

      {:ok, entity} when is_map(entity) ->
        {:ok, entity_id}

      {:error, reason} ->
        Logger.warning("Failed to add entity #{entity_id} to graph: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.warning("Exception adding entity to graph: #{inspect(error)}")
      {:error, error}
  end

  @spec build_intelligence_entity_id(String.t(), map()) :: String.t()
  defp build_intelligence_entity_id(session_id, entity) do
    type = Map.get(entity, :type, :unknown)
    identifier = Map.get(entity, :identifier, "unknown")
    "intel-#{type}-#{:crypto.hash(:sha256, "#{session_id}:#{identifier}") |> Base.encode16(case: :lower) |> binary_part(0, 16)}"
  end

  @spec build_intelligence_entity_data(String.t(), map(), map(), map()) :: map()
  defp build_intelligence_entity_data(session_id, entity, osint_results, verification_result) do
    %{
      type: "intelligence_fusion_entity",
      source: "prismatic_intelligence_fusion",
      session_id: session_id,
      entity_type: Map.get(entity, :type, :unknown),
      entity_identifier: Map.get(entity, :identifier, "unknown"),
      osint_sources_count: map_size(osint_results),
      osint_run_ids: Map.keys(osint_results),
      verification_status: Map.get(verification_result, :status, :unverified),
      verification_confidence: Map.get(verification_result, :confidence, 0.0),
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      platform: "prismatic",
      version: "1.0"
    }
  end

  @spec build_dd_reference_entity(String.t(), map(), String.t()) :: map()
  defp build_dd_reference_entity(dd_entity_id, entity, session_id) do
    %{
      type: "dd_entity_reference",
      source: "prismatic_dd",
      dd_entity_id: dd_entity_id,
      entity_type: Map.get(entity, :type, :unknown),
      entity_identifier: Map.get(entity, :identifier, "unknown"),
      intelligence_session_id: session_id,
      created_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @spec create_intelligence_dd_link(String.t(), String.t(), String.t()) :: String.t()
  defp create_intelligence_dd_link(intel_entity_id, dd_entity_id, session_id) do
    relationship_id = "intel-dd-link-#{session_id}"

    # Attempt to create relationship in power graph
    Task.start(fn ->
      try do
        relationship_data = %{
          type: "intelligence_correlates_dd",
          from_id: intel_entity_id,
          to_id: dd_entity_id,
          session_id: session_id,
          created_at: DateTime.utc_now() |> DateTime.to_iso8601()
        }

        # Store as entity for now (PowerGraph relationship API TBD)
        PrismaticPowerGraph.put_entity(relationship_id, relationship_data)
      rescue
        error ->
          Logger.warning("Failed to create intel-DD link: #{inspect(error)}")
      end
    end)

    relationship_id
  end

  @spec link_academy_case(String.t(), String.t(), String.t()) :: {:ok, String.t()} | {:error, any()}
  defp link_academy_case(intel_entity_id, case_id, session_id) do
    link_id = "intel-academy-#{intel_entity_id}-#{case_id}"

    Task.start(fn ->
      try do
        link_data = %{
          type: "intelligence_generates_learning",
          intel_entity_id: intel_entity_id,
          academy_case_id: case_id,
          session_id: session_id,
          created_at: DateTime.utc_now() |> DateTime.to_iso8601()
        }

        PrismaticPowerGraph.put_entity(link_id, link_data)
      rescue
        error ->
          Logger.warning("Failed to link Academy case to graph: #{inspect(error)}")
      end
    end)

    {:ok, link_id}
  rescue
    error ->
      {:error, error}
  end

  @spec spawn_kuzu_sync([String.t()], String.t()) :: :ok
  defp spawn_kuzu_sync([], _session_id), do: :ok

  defp spawn_kuzu_sync(entity_ids, session_id) do
    Task.start(fn ->
      try do
        Logger.info("Syncing #{length(entity_ids)} entities to KuzuDB for session #{session_id}")

        case KuzuSync.sync_entities(entity_ids) do
          {:ok, result} ->
            Logger.info("KuzuDB sync complete for session #{session_id}: #{inspect(result)}")

          {:error, reason} ->
            Logger.warning("KuzuDB sync failed for session #{session_id}: #{inspect(reason)}")
        end
      rescue
        error ->
          Logger.warning("KuzuDB sync exception for session #{session_id}: #{inspect(error)}")
      end
    end)

    :ok
  end

  @spec publish_graph_update_event(String.t(), [String.t()], [String.t()]) :: :ok
  defp publish_graph_update_event(session_id, entity_ids, relationship_ids) do
    event = {:intelligence_graph_updated, session_id, %{
      entity_ids: entity_ids,
      relationship_ids: relationship_ids,
      updated_at: DateTime.utc_now()
    }}

    # Publish to session-specific topic
    Phoenix.PubSub.broadcast(@pubsub_module, "intelligence:graph:#{session_id}", event)

    # Publish to global intelligence fusion topic
    Phoenix.PubSub.broadcast(@pubsub_module, "intelligence:fusion:global", event)

    # Publish to global power graph topic
    Phoenix.PubSub.broadcast(@pubsub_module, "power_graph:updated", event)

    Logger.debug("Published graph update event for session #{session_id}")
    :ok
  rescue
    error ->
      Logger.warning("Failed to publish graph update event: #{inspect(error)}")
      :ok
  end
end
