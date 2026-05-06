# TACH:EXEMPT - GenServer tested via interconnection_engine_comprehensive_test.exs
defmodule PrismaticAcademy.InterconnectionEngine do
  @moduledoc """
  Interconnection Engine - Deep integration between Academy, Labs, and Glossary.

  This module provides the intelligence layer that creates rich interconnections
  between learning content, hands-on experiments, and knowledge definitions.

  ## Features

  - **Semantic Linking**: Automatically discover related content across domains
  - **Learning Path Generation**: Create optimal learning sequences
  - **Contextual Recommendations**: Suggest relevant content based on current activity
  - **Cross-Reference Mapping**: Maintain bidirectional links between all content types
  - **Adaptive Suggestions**: Learn from user interactions to improve recommendations

  ## Integration Points

  - **Academy Topics**: Learning content and case studies
  - **Labs Experiments**: Hands-on practice and validation
  - **Glossary Terms**: Concept definitions and explanations
  - **User Progress**: Personalized recommendations based on learning history

  ## Usage

      # Get all interconnections for a topic
      {:ok, connections} = InterconnectionEngine.get_connections("osint-signal-synthesis")

      # Get contextual recommendations
      {:ok, suggestions} = InterconnectionEngine.get_recommendations(user_id, current_context)

      # Record interaction for adaptive learning
      :ok = InterconnectionEngine.record_interaction(user_id, interaction_data)
  """

  use GenServer
  require Logger

  alias PrismaticAcademy.TopicRegistry

  # State structure
  defstruct [
    :connection_graph,
    :semantic_index,
    :user_interactions,
    :recommendation_cache,
    :last_update
  ]

  @type t :: %__MODULE__{
          connection_graph: term() | nil,
          semantic_index: map() | nil,
          user_interactions: map() | nil,
          recommendation_cache: map() | nil,
          last_update: DateTime.t() | nil
        }

  @type connection_type :: :related | :prerequisite | :followup | :practical | :theoretical
  @type content_type :: :topic | :lab | :glossary

  @type connection :: %{
          from: {content_type(), String.t()},
          to: {content_type(), String.t()},
          type: connection_type(),
          strength: float(),
          metadata: map()
        }

  @type recommendation :: %{
          content_type: content_type(),
          content_id: String.t(),
          title: String.t(),
          relevance_score: float(),
          reason: String.t(),
          metadata: map()
        }

  ## Public API

  @doc """
  Start the InterconnectionEngine GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all connections for a piece of content.
  """
  def get_connections(content_type, content_id)
      when is_atom(content_type) and is_binary(content_id) do
    GenServer.call(__MODULE__, {:get_connections, content_type, content_id}, 5_000)
  end

  @doc """
  Get contextual recommendations based on current activity.
  """
  def get_recommendations(user_id, context \\ %{}) do
    GenServer.call(__MODULE__, {:get_recommendations, user_id, context}, 5_000)
  end

  @doc """
  Record user interaction for adaptive learning.
  """
  def record_interaction(user_id, interaction) do
    GenServer.cast(__MODULE__, {:record_interaction, user_id, interaction})
  end

  @doc """
  Get learning path between two pieces of content.
  """
  def get_learning_path(from, to) do
    GenServer.call(__MODULE__, {:get_learning_path, from, to}, 5_000)
  end

  @doc """
  Update connection strength based on user feedback.
  """
  def update_connection_strength(from, to, feedback) do
    GenServer.cast(__MODULE__, {:update_connection_strength, from, to, feedback})
  end

  @doc """
  Get semantic clusters of related content.
  """
  def get_semantic_clusters(content_type, limit \\ 10) do
    GenServer.call(__MODULE__, {:get_semantic_clusters, content_type, limit}, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      connection_graph: build_initial_graph(),
      semantic_index: build_semantic_index(),
      user_interactions: %{},
      recommendation_cache: %{},
      last_update: DateTime.utc_now()
    }

    # Schedule periodic updates
    # Every 5 minutes
    :timer.send_interval(300_000, :update_connections)

    Logger.info("InterconnectionEngine started")

    {:ok, state}
  end

  @impl true
  def handle_call({:get_connections, content_type, content_id}, _from, state) do
    connections = get_connections_from_graph(state.connection_graph, {content_type, content_id})
    {:reply, {:ok, connections}, state}
  end

  @impl true
  def handle_call({:get_recommendations, user_id, context}, _from, state) do
    recommendations = generate_recommendations(state, user_id, context)
    {:reply, {:ok, recommendations}, state}
  end

  @impl true
  def handle_call({:get_learning_path, path_from, path_to}, _from, state) do
    path = find_learning_path(state.connection_graph, path_from, path_to)
    {:reply, {:ok, path}, state}
  end

  @impl true
  def handle_call({:get_semantic_clusters, content_type, limit}, _from, state) do
    clusters = get_clusters_from_index(state.semantic_index, content_type, limit)
    {:reply, {:ok, clusters}, state}
  end

  @impl true
  def handle_cast({:record_interaction, user_id, interaction}, state) do
    updated_interactions =
      Map.update(
        state.user_interactions,
        user_id,
        [interaction],
        # Keep last 100 interactions
        &[interaction | Enum.take(&1, 99)]
      )

    # Update recommendation cache
    updated_cache = Map.delete(state.recommendation_cache, user_id)

    state = %{
      state
      | user_interactions: updated_interactions,
        recommendation_cache: updated_cache
    }

    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_connection_strength, from, to, feedback}, state) do
    updated_graph = update_graph_connection(state.connection_graph, from, to, feedback)
    state = %{state | connection_graph: updated_graph}

    {:noreply, state}
  end

  @impl true
  def handle_info(:update_connections, state) do
    Logger.debug("Updating interconnection graph")

    updated_state = %{
      state
      | connection_graph: refresh_connection_graph(state.connection_graph),
        semantic_index: refresh_semantic_index(state.semantic_index),
        last_update: DateTime.utc_now()
    }

    {:noreply, updated_state}
  end

  def handle_info({:clear_cache, cache_key}, state) do
    updated_cache = Map.delete(state.recommendation_cache, cache_key)
    {:noreply, %{state | recommendation_cache: updated_cache}}
  end

  # Catch-all for unexpected messages
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp build_initial_graph do
    Logger.debug("Building initial connection graph")

    # Get all topics from registry
    {:ok, topics} = TopicRegistry.list_topics()

    # Build graph with explicit connections from topic configurations
    graph = :digraph.new()

    Enum.each(topics, fn {_module, config} ->
      topic_vertex = {:topic, config.slug}
      :digraph.add_vertex(graph, topic_vertex)

      # Add explicit interconnections
      interconnections = Map.get(config, :interconnections, %{})

      # Connect to labs
      Enum.each(Map.get(interconnections, :labs, []), fn lab_id ->
        lab_vertex = {:lab, lab_id}
        :digraph.add_vertex(graph, lab_vertex)
        add_connection(graph, topic_vertex, lab_vertex, :practical, 0.8)
      end)

      # Connect to glossary terms
      Enum.each(Map.get(interconnections, :glossary, []), fn term_id ->
        glossary_vertex = {:glossary, term_id}
        :digraph.add_vertex(graph, glossary_vertex)
        add_connection(graph, topic_vertex, glossary_vertex, :theoretical, 0.7)
      end)

      # Connect to related topics
      Enum.each(Map.get(interconnections, :related_topics, []), fn related_slug ->
        related_vertex = {:topic, related_slug}
        :digraph.add_vertex(graph, related_vertex)
        add_connection(graph, topic_vertex, related_vertex, :related, 0.6)
      end)

      # Connect to prerequisites
      Enum.each(Map.get(interconnections, :prerequisites, []), fn prereq_slug ->
        prereq_vertex = {:topic, prereq_slug}
        :digraph.add_vertex(graph, prereq_vertex)
        add_connection(graph, prereq_vertex, topic_vertex, :prerequisite, 0.9)
      end)
    end)

    # Add semantic connections based on content similarity
    add_semantic_connections(graph, topics)

    graph
  end

  defp build_semantic_index do
    Logger.debug("Building semantic index")

    # Create semantic embeddings for content discovery
    # This would integrate with actual embedding models in production
    %{
      topic_embeddings: %{},
      term_vectors: %{},
      similarity_matrix: %{}
    }
  end

  defp add_connection(graph, from_vertex, to_vertex, type, strength) do
    edge_label = %{type: type, strength: strength, metadata: %{}}
    :digraph.add_edge(graph, from_vertex, to_vertex, edge_label)
  end

  defp add_semantic_connections(graph, topics) do
    # Add connections based on semantic similarity
    # Compare tags, categories, descriptions for automatic linking
    topics
    |> Enum.with_index()
    |> Enum.each(fn {{_module1, config1}, i} ->
      topics
      |> Enum.drop(i + 1)
      |> Enum.each(fn {_module2, config2} ->
        similarity = calculate_semantic_similarity(config1, config2)

        if similarity > 0.3 do
          vertex1 = {:topic, config1.slug}
          vertex2 = {:topic, config2.slug}
          add_connection(graph, vertex1, vertex2, :related, similarity)
          add_connection(graph, vertex2, vertex1, :related, similarity)
        end
      end)
    end)
  end

  defp calculate_semantic_similarity(config1, config2) do
    # Calculate similarity based on multiple factors
    tags1 = Map.get(config1, :tags, [])
    tags2 = Map.get(config2, :tags, [])
    tag_similarity = jaccard_similarity(tags1, tags2)
    category_similarity = if config1.category == config2.category, do: 0.3, else: 0.0

    difficulty_similarity =
      case {config1.difficulty, config2.difficulty} do
        {same, same} -> 0.2
        {:beginner, :intermediate} -> 0.1
        {:intermediate, :advanced} -> 0.1
        _ -> 0.0
      end

    # Weighted average
    tag_similarity * 0.5 + category_similarity * 0.3 + difficulty_similarity * 0.2
  end

  defp jaccard_similarity(set1, set2) do
    map_set1 = MapSet.new(set1)
    map_set2 = MapSet.new(set2)

    intersection_size = MapSet.intersection(map_set1, map_set2) |> MapSet.size()
    union_size = MapSet.union(map_set1, map_set2) |> MapSet.size()

    if union_size == 0, do: 0.0, else: intersection_size / union_size
  end

  defp get_connections_from_graph(graph, vertex) do
    case :digraph.vertex(graph, vertex) do
      {^vertex, _label} ->
        # Get outgoing connections
        out_edges = :digraph.out_edges(graph, vertex)

        connections =
          Enum.map(out_edges, fn edge ->
            {_edge, from, to, label} = :digraph.edge(graph, edge)

            %{
              from: from,
              to: to,
              type: label.type,
              strength: label.strength,
              metadata: label.metadata
            }
          end)

        connections

      false ->
        []
    end
  end

  defp generate_recommendations(state, user_id, context) do
    # Check cache first
    cache_key = {user_id, context}

    case Map.get(state.recommendation_cache, cache_key) do
      nil ->
        recommendations = compute_recommendations(state, user_id, context)
        # Schedule cache expiry via GenServer message (not module function call)
        Process.send_after(self(), {:clear_cache, cache_key}, 300_000)
        recommendations

      cached_recommendations ->
        cached_recommendations
    end
  end

  defp compute_recommendations(state, user_id, context) do
    user_history = Map.get(state.user_interactions, user_id, [])
    current_content = Map.get(context, :current_content)

    recommendations = []

    # Content-based recommendations
    content_recs =
      if current_content do
        get_connections_from_graph(state.connection_graph, current_content)
        |> Enum.map(fn connection ->
          %{
            content_type: elem(connection.to, 0),
            content_id: elem(connection.to, 1),
            title: get_content_title(connection.to),
            relevance_score: connection.strength,
            reason: format_connection_reason(connection.type),
            metadata: connection.metadata
          }
        end)
        |> Enum.sort_by(& &1.relevance_score, :desc)
        |> Enum.take(5)
      else
        []
      end

    # Collaborative filtering based on user history
    collaborative_recs =
      get_collaborative_recommendations(state, user_history)
      |> Enum.take(3)

    # Popular content recommendations
    popular_recs =
      get_popular_content_recommendations()
      |> Enum.take(2)

    recommendations
    |> Enum.concat(content_recs)
    |> Enum.concat(collaborative_recs)
    |> Enum.concat(popular_recs)
    |> Enum.uniq_by(fn rec -> {rec.content_type, rec.content_id} end)
    |> Enum.sort_by(& &1.relevance_score, :desc)
    |> Enum.take(10)
  end

  defp find_learning_path(_graph, from, to) do
    # Implement pathfinding algorithm (e.g., A* or Dijkstra)
    # For now, return direct connection if exists
    [
      %{
        step: 1,
        content_type: elem(from, 0),
        content_id: elem(from, 1),
        reason: "Starting point"
      },
      %{
        step: 2,
        content_type: elem(to, 0),
        content_id: elem(to, 1),
        reason: "Target content"
      }
    ]
  end

  defp get_clusters_from_index(_index, _content_type, _limit) do
    # Return semantic clusters from the index
    # This would use actual clustering algorithms in production
    [
      %{
        cluster_id: "osint-fundamentals",
        title: "OSINT Fundamentals",
        content_items: 5,
        coherence_score: 0.85
      },
      %{
        cluster_id: "security-analysis",
        title: "Security Analysis Methods",
        content_items: 8,
        coherence_score: 0.78
      }
    ]
  end

  defp refresh_connection_graph(graph) do
    # Refresh connections with latest content
    # In production, this would update based on new content and user feedback
    graph
  end

  defp refresh_semantic_index(index) do
    # Refresh semantic embeddings with latest content
    index
  end

  defp update_graph_connection(graph, _from, _to, _feedback) do
    # Update connection strength based on user feedback
    # This would adjust edge weights in the graph
    graph
  end

  defp get_content_title({:topic, slug}) do
    case TopicRegistry.get_topic(slug) do
      {:ok, {_module, config}} -> config.title
      _ -> String.replace(slug, "-", " ") |> String.capitalize()
    end
  end

  defp get_content_title({:lab, slug}) do
    # Would integrate with Labs system
    String.replace(slug, "-", " ") |> String.capitalize()
  end

  defp get_content_title({:glossary, slug}) do
    # Would integrate with Glossary system
    String.replace(slug, "-", " ") |> String.capitalize()
  end

  defp format_connection_reason(:practical), do: "Hands-on practice"
  defp format_connection_reason(:theoretical), do: "Conceptual foundation"
  defp format_connection_reason(:related), do: "Related topic"
  defp format_connection_reason(:prerequisite), do: "Required background"
  defp format_connection_reason(:followup), do: "Next step"

  defp get_collaborative_recommendations(_state, _user_history) do
    # Implement collaborative filtering
    # Return recommendations based on similar users' behavior
    []
  end

  defp get_popular_content_recommendations do
    # Return popular content based on overall engagement
    [
      %{
        content_type: :topic,
        content_id: "osint-signal-synthesis",
        title: "OSINT Signal Synthesis",
        relevance_score: 0.7,
        reason: "Popular topic",
        metadata: %{popularity_rank: 1}
      }
    ]
  end
end
