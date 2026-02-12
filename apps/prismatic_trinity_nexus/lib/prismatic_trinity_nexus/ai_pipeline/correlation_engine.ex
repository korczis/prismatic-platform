defmodule PrismaticTrinityNexus.AIPipeline.CorrelationEngine do
  @moduledoc """
  Cross-reference and correlation detection engine for AI analysis results.

  Builds an in-memory knowledge graph of entities, relationships, and evidence
  discovered during investigations, then detects correlations across:

  - Entity co-occurrence (same person/org/domain across multiple sources)
  - Temporal patterns (events clustered in time windows)
  - Network topology (shared infrastructure, DNS, certificates)
  - Behavioral patterns (similar activity signatures)

  Uses `libgraph` for graph-based correlation analysis and
  PubSub for broadcasting discovered correlations in real-time.
  """

  use GenServer
  require Logger

  @correlation_threshold 0.6
  @max_graph_nodes 10_000
  @prune_interval 300_000
  @entity_types [:person, :organization, :domain, :ip_address, :email, :certificate, :service]

  defstruct [
    :graph,
    :entity_index,
    :correlation_cache,
    :investigation_entities,
    :statistics
  ]

  # --- Public API ---

  @doc """
  Adds an entity discovered during analysis to the correlation graph.

  Returns detected correlations with existing entities, if any.
  """
  @spec add_entity(String.t(), atom(), String.t(), map()) ::
          {:ok, [map()]} | {:error, term()}
  def add_entity(investigation_id, entity_type, entity_value, metadata \\ %{})
      when entity_type in @entity_types do
    GenServer.call(__MODULE__, {:add_entity, investigation_id, entity_type, entity_value, metadata})
  end

  @doc """
  Adds a relationship between two entities.
  """
  @spec add_relationship(String.t(), String.t(), atom(), map()) :: :ok
  def add_relationship(source_entity_id, target_entity_id, relationship_type, metadata \\ %{}) do
    GenServer.cast(
      __MODULE__,
      {:add_relationship, source_entity_id, target_entity_id, relationship_type, metadata}
    )
  end

  @doc """
  Finds all correlations for a given investigation.
  """
  @spec find_correlations(String.t()) :: {:ok, [map()]}
  def find_correlations(investigation_id) do
    GenServer.call(__MODULE__, {:find_correlations, investigation_id})
  end

  @doc """
  Gets the entity graph neighborhood for a specific entity.

  Returns the entity and all directly connected entities up to `depth` hops.
  """
  @spec get_entity_neighborhood(String.t(), non_neg_integer()) :: {:ok, map()}
  def get_entity_neighborhood(entity_id, depth \\ 2) do
    GenServer.call(__MODULE__, {:get_neighborhood, entity_id, depth})
  end

  @doc """
  Returns correlation engine statistics.
  """
  @spec get_statistics() :: map()
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      graph: Graph.new(type: :undirected),
      entity_index: %{},
      correlation_cache: %{},
      investigation_entities: %{},
      statistics: %{
        total_entities: 0,
        total_relationships: 0,
        total_correlations_detected: 0,
        entities_by_type: Enum.into(@entity_types, %{}, &{&1, 0})
      }
    }

    schedule_prune()

    Logger.info("CorrelationEngine initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:add_entity, investigation_id, entity_type, entity_value, metadata}, _from, state) do
    entity_id = build_entity_id(entity_type, entity_value)

    {existing?, entity_node} =
      case Map.get(state.entity_index, entity_id) do
        nil ->
          node = %{
            id: entity_id,
            type: entity_type,
            value: entity_value,
            investigations: MapSet.new([investigation_id]),
            metadata: metadata,
            first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
            occurrence_count: 1
          }

          {false, node}

        existing ->
          updated = %{
            existing
            | investigations: MapSet.put(existing.investigations, investigation_id),
              metadata: Map.merge(existing.metadata, metadata),
              last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
              occurrence_count: existing.occurrence_count + 1
          }

          {true, updated}
      end

    # Update graph
    new_graph =
      if existing? do
        state.graph
      else
        if Graph.num_vertices(state.graph) < @max_graph_nodes do
          Graph.add_vertex(state.graph, entity_id, entity_node)
        else
          state.graph
        end
      end

    # Update indexes
    new_entity_index = Map.put(state.entity_index, entity_id, entity_node)

    inv_entities = Map.get(state.investigation_entities, investigation_id, MapSet.new())
    new_inv_entities = Map.put(state.investigation_entities, investigation_id, MapSet.put(inv_entities, entity_id))

    # Detect correlations with other entities
    correlations = detect_correlations(entity_id, entity_node, state)

    # Update statistics
    new_stats = update_entity_statistics(state.statistics, entity_type, existing?, length(correlations))

    new_state = %{
      state
      | graph: new_graph,
        entity_index: new_entity_index,
        investigation_entities: new_inv_entities,
        statistics: new_stats
    }

    # Broadcast correlations if found
    if correlations != [] do
      broadcast_correlations(investigation_id, correlations)
    end

    {:reply, {:ok, correlations}, new_state}
  end

  @impl true
  def handle_call({:find_correlations, investigation_id}, _from, state) do
    entity_ids = Map.get(state.investigation_entities, investigation_id, MapSet.new())

    correlations =
      entity_ids
      |> Enum.flat_map(fn entity_id ->
        case Map.get(state.entity_index, entity_id) do
          nil -> []
          entity -> detect_correlations(entity_id, entity, state)
        end
      end)
      |> Enum.uniq_by(fn c -> {c.source_entity, c.target_entity} end)
      |> Enum.sort_by(& &1.confidence, :desc)

    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_call({:get_neighborhood, entity_id, depth}, _from, state) do
    neighborhood = build_neighborhood(entity_id, depth, state)
    {:reply, {:ok, neighborhood}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = Map.merge(state.statistics, %{
      graph_vertices: Graph.num_vertices(state.graph),
      graph_edges: Graph.num_edges(state.graph),
      active_investigations: map_size(state.investigation_entities),
      cache_entries: map_size(state.correlation_cache)
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:add_relationship, source_id, target_id, rel_type, metadata}, state) do
    edge_label = %{
      type: rel_type,
      metadata: metadata,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_graph = Graph.add_edge(state.graph, source_id, target_id, label: edge_label)

    new_stats = %{
      state.statistics
      | total_relationships: state.statistics.total_relationships + 1
    }

    {:noreply, %{state | graph: new_graph, statistics: new_stats}}
  end

  @impl true
  def handle_info(:prune_graph, state) do
    new_state = prune_stale_entities(state)
    schedule_prune()
    {:noreply, new_state}
  end

  # --- Private implementation ---

  @spec detect_correlations(String.t(), map(), %__MODULE__{}) :: [map()]
  defp detect_correlations(entity_id, entity, state) do
    state.entity_index
    |> Enum.reject(fn {id, _} -> id == entity_id end)
    |> Enum.flat_map(fn {other_id, other_entity} ->
      score = calculate_correlation_score(entity, other_entity)

      if score >= @correlation_threshold do
        [
          %{
            source_entity: entity_id,
            target_entity: other_id,
            correlation_type: determine_correlation_type(entity, other_entity),
            confidence: score,
            evidence: build_correlation_evidence(entity, other_entity),
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
    |> Enum.take(20)
  end

  @spec calculate_correlation_score(map(), map()) :: float()
  defp calculate_correlation_score(entity_a, entity_b) do
    scores = [
      value_similarity_score(entity_a.value, entity_b.value) * 0.4,
      investigation_overlap_score(entity_a.investigations, entity_b.investigations) * 0.3,
      type_affinity_score(entity_a.type, entity_b.type) * 0.2,
      temporal_proximity_score(entity_a.last_seen, entity_b.last_seen) * 0.1
    ]

    Enum.sum(scores)
  end

  defp value_similarity_score(val_a, val_b) do
    a_lower = String.downcase(val_a)
    b_lower = String.downcase(val_b)

    cond do
      a_lower == b_lower -> 1.0
      String.contains?(a_lower, b_lower) or String.contains?(b_lower, a_lower) -> 0.7
      shared_token_ratio(a_lower, b_lower) > 0.5 -> 0.5
      true -> 0.0
    end
  end

  defp shared_token_ratio(a, b) do
    tokens_a = String.split(a, ~r/[\s\.\-@_]+/) |> MapSet.new()
    tokens_b = String.split(b, ~r/[\s\.\-@_]+/) |> MapSet.new()

    shared = MapSet.intersection(tokens_a, tokens_b) |> MapSet.size()
    total = MapSet.union(tokens_a, tokens_b) |> MapSet.size()

    if total > 0, do: shared / total, else: 0.0
  end

  defp investigation_overlap_score(inv_a, inv_b) do
    shared = MapSet.intersection(inv_a, inv_b) |> MapSet.size()
    total = MapSet.union(inv_a, inv_b) |> MapSet.size()

    if total > 0, do: shared / total, else: 0.0
  end

  defp type_affinity_score(type_a, type_b) do
    affinities = %{
      {:email, :person} => 0.8,
      {:person, :organization} => 0.7,
      {:domain, :ip_address} => 0.9,
      {:domain, :certificate} => 0.8,
      {:ip_address, :service} => 0.9,
      {:email, :domain} => 0.7
    }

    key = if type_a <= type_b, do: {type_a, type_b}, else: {type_b, type_a}

    cond do
      type_a == type_b -> 0.6
      true -> Map.get(affinities, key, 0.3)
    end
  end

  defp temporal_proximity_score(time_a, time_b) do
    diff_seconds = abs(DateTime.diff(time_a, time_b, :second))

    cond do
      diff_seconds < 60 -> 1.0
      diff_seconds < 3600 -> 0.8
      diff_seconds < 86_400 -> 0.5
      true -> 0.2
    end
  end

  defp determine_correlation_type(entity_a, entity_b) do
    shared_investigations = MapSet.intersection(entity_a.investigations, entity_b.investigations)

    cond do
      entity_a.type == entity_b.type -> :same_type_co_occurrence
      MapSet.size(shared_investigations) > 0 -> :cross_investigation_link
      true -> :entity_relationship
    end
  end

  defp build_correlation_evidence(entity_a, entity_b) do
    shared = MapSet.intersection(entity_a.investigations, entity_b.investigations)

    %{
      shared_investigations: MapSet.to_list(shared),
      entity_types: [entity_a.type, entity_b.type],
      total_occurrences: entity_a.occurrence_count + entity_b.occurrence_count,
      temporal_gap_seconds: abs(DateTime.diff(entity_a.last_seen, entity_b.last_seen, :second))
    }
  end

  defp build_neighborhood(entity_id, depth, state) do
    case Map.get(state.entity_index, entity_id) do
      nil ->
        %{entity: nil, neighbors: [], depth: depth}

      entity ->
        neighbors = collect_neighbors(entity_id, depth, state, MapSet.new([entity_id]))

        %{
          entity: entity,
          neighbors: neighbors,
          depth: depth,
          total_connections: length(neighbors)
        }
    end
  end

  defp collect_neighbors(_entity_id, 0, _state, _visited), do: []

  defp collect_neighbors(entity_id, depth, state, visited) do
    direct_neighbors =
      Graph.neighbors(state.graph, entity_id)
      |> Enum.reject(&MapSet.member?(visited, &1))

    direct_entities =
      Enum.flat_map(direct_neighbors, fn neighbor_id ->
        case Map.get(state.entity_index, neighbor_id) do
          nil -> []
          neighbor -> [%{entity: neighbor, distance: depth}]
        end
      end)

    new_visited = Enum.reduce(direct_neighbors, visited, &MapSet.put(&2, &1))

    deeper_entities =
      if depth > 1 do
        Enum.flat_map(direct_neighbors, fn neighbor_id ->
          collect_neighbors(neighbor_id, depth - 1, state, new_visited)
        end)
      else
        []
      end

    direct_entities ++ deeper_entities
  end

  defp broadcast_correlations(investigation_id, correlations) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "ai_insights:#{investigation_id}",
      {:correlations_detected, investigation_id, correlations}
    )
  end

  defp update_entity_statistics(stats, entity_type, existing?, correlation_count) do
    type_counts = stats.entities_by_type

    new_type_counts =
      if existing? do
        type_counts
      else
        Map.update(type_counts, entity_type, 1, &(&1 + 1))
      end

    %{
      stats
      | total_entities:
          if(existing?, do: stats.total_entities, else: stats.total_entities + 1),
        total_correlations_detected: stats.total_correlations_detected + correlation_count,
        entities_by_type: new_type_counts
    }
  end

  defp prune_stale_entities(state) do
    cutoff = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)

    stale_ids =
      state.entity_index
      |> Enum.filter(fn {_id, entity} ->
        DateTime.compare(entity.last_seen, cutoff) == :lt and
          entity.occurrence_count <= 1
      end)
      |> Enum.map(fn {id, _} -> id end)

    if stale_ids != [] do
      new_index = Map.drop(state.entity_index, stale_ids)

      new_graph =
        Enum.reduce(stale_ids, state.graph, fn id, g ->
          Graph.delete_vertex(g, id)
        end)

      Logger.debug("Pruned #{length(stale_ids)} stale entities from correlation graph")

      %{state | entity_index: new_index, graph: new_graph}
    else
      state
    end
  end

  defp build_entity_id(type, value) do
    normalized = value |> String.downcase() |> String.trim()
    "#{type}:#{normalized}"
  end

  defp schedule_prune do
    Process.send_after(self(), :prune_graph, @prune_interval)
  end
end
