defmodule Prismatic.Evidence.Events do
  @moduledoc """
  Event system for Evidence Graph operations with PubSub integration.

  This module provides real-time event broadcasting for evidence graph changes,
  enabling:
  - UI updates when nodes/relations are added
  - Event persistence for replay capability
  - Multi-tenant event isolation
  - Investigation scoped event streams

  ## Architecture

  ```
  Evidence Graph Operations
           │
           ▼
    Events.broadcast_*
           │
           ▼
    Phoenix.PubSub ───────▶ LiveView Subscribers
           │
           ▼
    Event Persistence ───▶ Replay.stream_events/2
  ```

  ## PubSub Topics

  - `evidence:graph:<graph_id>` - Graph-level events
  - `evidence:investigation:<inv_id>` - Investigation scoped events
  - `evidence:tenant:<tenant_id>` - Tenant-wide events
  - `evidence:all` - All evidence events (admin/monitoring)

  ## Event Types

  - `:node_appended` - New node added to graph
  - `:relation_appended` - New relation added between nodes
  - `:graph_created` - New evidence graph created
  - `:graph_snapshot` - Graph snapshot created
  - `:ingest_completed` - OSINT ingest pipeline completed
  - `:batch_ingest_completed` - Batch ingest completed

  ## Usage

      # Subscribe to investigation events
      Events.subscribe(:investigation, "inv-123")

      # Broadcast node addition
      Events.broadcast_node_appended(graph, node)

      # Handle in LiveView
      def handle_info({:evidence_event, event}, socket) do
        # Update UI
      end
  """

  require Logger

  alias Prismatic.Evidence.{Node, Relation, Graph}
  alias Prismatic.Blackboard

  @pubsub Prismatic.PubSub

  # Event Types
  @type event_type ::
          :node_appended
          | :relation_appended
          | :graph_created
          | :graph_snapshot
          | :ingest_completed
          | :batch_ingest_completed
          | :node_updated
          | :graph_diff

  @type event :: %{
          type: event_type(),
          graph_id: String.t(),
          tenant_id: String.t(),
          investigation_id: String.t() | nil,
          timestamp: DateTime.t(),
          payload: map(),
          metadata: map()
        }

  # ============================================================================
  # SUBSCRIPTION
  # ============================================================================

  @doc """
  Subscribe to evidence events for a specific scope.

  ## Parameters

  - `scope` - One of `:graph`, `:investigation`, `:tenant`, or `:all`
  - `id` - The identifier for the scope (graph_id, investigation_id, tenant_id)

  ## Examples

      Events.subscribe(:investigation, "inv-123")
      Events.subscribe(:tenant, "acme_corp")
      Events.subscribe(:all, nil)

  """
  @spec subscribe(atom(), String.t() | nil) :: :ok | {:error, term()}
  def subscribe(scope, id \\ nil) do
    topic = build_topic(scope, id)
    Phoenix.PubSub.subscribe(@pubsub, topic)
  end

  @doc """
  Unsubscribe from evidence events.
  """
  @spec unsubscribe(atom(), String.t() | nil) :: :ok | {:error, term()}
  def unsubscribe(scope, id \\ nil) do
    topic = build_topic(scope, id)
    Phoenix.PubSub.unsubscribe(@pubsub, topic)
  end

  @doc """
  Subscribe to all events for an evidence graph.
  """
  @spec subscribe_graph(String.t()) :: :ok
  def subscribe_graph(graph_id), do: subscribe(:graph, graph_id)

  @doc """
  Subscribe to all events for an investigation.
  """
  @spec subscribe_investigation(String.t()) :: :ok
  def subscribe_investigation(investigation_id), do: subscribe(:investigation, investigation_id)

  @doc """
  Subscribe to all events for a tenant.
  """
  @spec subscribe_tenant(String.t()) :: :ok
  def subscribe_tenant(tenant_id), do: subscribe(:tenant, tenant_id)

  # ============================================================================
  # BROADCASTING
  # ============================================================================

  @doc """
  Broadcasts a node appended event.

  Called after a node is successfully added to the Evidence Graph.
  """
  @spec broadcast_node_appended(Graph.t(), Node.t()) :: :ok
  def broadcast_node_appended(%Graph{} = graph, %Node{} = node) do
    event =
      build_event(:node_appended, graph, %{
        node_id: node.id,
        node_type: node.type,
        node_source: node.source,
        confidence: node.confidence,
        attributes: sanitize_attributes(node.attributes)
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts a relation appended event.

  Called after a relation is successfully added between nodes.
  """
  @spec broadcast_relation_appended(Graph.t(), String.t(), Relation.t()) :: :ok
  def broadcast_relation_appended(%Graph{} = graph, source_node_id, %Relation{} = relation) do
    event =
      build_event(:relation_appended, graph, %{
        relation_id: relation.id,
        source_node_id: source_node_id,
        target_node_id: relation.target_node_id,
        edge_type: relation.edge_type,
        confidence: relation.confidence
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts a graph created event.

  Called when a new Evidence Graph is instantiated.
  """
  @spec broadcast_graph_created(Graph.t()) :: :ok
  def broadcast_graph_created(%Graph{} = graph) do
    event =
      build_event(:graph_created, graph, %{
        initial_node_count: graph.node_count,
        initial_relation_count: graph.relation_count,
        has_vault: not is_nil(graph.vault_pid)
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts a graph snapshot event.

  Called when a cryptographic snapshot is created.
  """
  @spec broadcast_graph_snapshot(Graph.t(), String.t(), String.t()) :: :ok
  def broadcast_graph_snapshot(%Graph{} = graph, snapshot_id, merkle_hash) do
    event =
      build_event(:graph_snapshot, graph, %{
        snapshot_id: snapshot_id,
        merkle_hash: merkle_hash,
        node_count: graph.node_count,
        relation_count: graph.relation_count,
        version: graph.version
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts an ingest completed event.

  Called after OSINT data is successfully ingested into the graph.
  """
  @spec broadcast_ingest_completed(Graph.t(), module(), [Node.t()], [Relation.t()]) :: :ok
  def broadcast_ingest_completed(%Graph{} = graph, ingestor_module, nodes, relations) do
    event =
      build_event(:ingest_completed, graph, %{
        ingestor: inspect(ingestor_module),
        nodes_added: length(nodes),
        relations_added: length(relations),
        node_types: nodes |> Enum.map(& &1.type) |> Enum.uniq(),
        node_ids: Enum.map(nodes, & &1.id)
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts a batch ingest completed event.

  Called after multiple OSINT sources are ingested.
  """
  @spec broadcast_batch_ingest_completed(Graph.t(), map()) :: :ok
  def broadcast_batch_ingest_completed(%Graph{} = graph, summary) do
    event =
      build_event(:batch_ingest_completed, graph, %{
        sources_processed: Map.get(summary, :sources_processed, 0),
        nodes_added: Map.get(summary, :nodes_added, 0),
        relations_added: Map.get(summary, :relations_added, 0)
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  @doc """
  Broadcasts a graph diff event.

  Called when comparing two graph states.
  """
  @spec broadcast_graph_diff(Graph.t(), map()) :: :ok
  def broadcast_graph_diff(%Graph{} = graph, diff) do
    event =
      build_event(:graph_diff, graph, %{
        added_nodes: Map.get(diff, :added_nodes, []),
        removed_nodes: Map.get(diff, :removed_nodes, []),
        node_count_change: Map.get(diff, :node_count_change, 0),
        relation_count_change: Map.get(diff, :relation_count_change, 0)
      })

    broadcast_event(event)
    persist_event(event)

    :ok
  end

  # ============================================================================
  # EVENT RETRIEVAL
  # ============================================================================

  @doc """
  Lists recent events for an investigation.

  Retrieves persisted events from the Blackboard for replay or display.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `opts` - Options:
    - `:limit` - Maximum number of events (default: 100)
    - `:types` - Filter by event types
    - `:from` - Start timestamp
    - `:to` - End timestamp

  ## Returns

  - `{:ok, events}` - List of events in chronological order
  - `{:error, reason}` - If retrieval fails
  """
  @spec list_events(String.t(), keyword()) :: {:ok, [event()]} | {:error, term()}
  def list_events(investigation_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    types = Keyword.get(opts, :types, nil)
    from_ts = Keyword.get(opts, :from)
    to_ts = Keyword.get(opts, :to)

    case fetch_events_from_blackboard(investigation_id) do
      {:ok, events} ->
        filtered =
          events
          |> filter_by_types(types)
          |> filter_by_time_range(from_ts, to_ts)
          |> Enum.sort_by(& &1.timestamp, {:asc, DateTime})
          |> Enum.take(limit)

        {:ok, filtered}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets the count of events for an investigation.
  """
  @spec event_count(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def event_count(investigation_id) do
    case list_events(investigation_id, limit: 10_000) do
      {:ok, events} -> {:ok, length(events)}
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  @spec build_topic(atom(), String.t() | nil) :: String.t()
  defp build_topic(:graph, id) when is_binary(id), do: "evidence:graph:#{id}"
  defp build_topic(:investigation, id) when is_binary(id), do: "evidence:investigation:#{id}"
  defp build_topic(:tenant, id) when is_binary(id), do: "evidence:tenant:#{id}"
  defp build_topic(:all, _), do: "evidence:all"
  defp build_topic(_, _), do: "evidence:all"

  @spec build_event(event_type(), Graph.t(), map()) :: event()
  defp build_event(type, %Graph{} = graph, payload) do
    %{
      type: type,
      graph_id: graph.id,
      tenant_id: graph.tenant_id,
      investigation_id: graph.investigation_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      payload: payload,
      metadata: %{
        graph_version: graph.version,
        node_count: graph.node_count,
        relation_count: graph.relation_count
      }
    }
  end

  @spec broadcast_event(event()) :: :ok
  defp broadcast_event(event) do
    # Broadcast to all relevant topics
    topics = [
      build_topic(:graph, event.graph_id),
      build_topic(:tenant, event.tenant_id),
      build_topic(:all, nil)
    ]

    # Add investigation topic if present
    topics =
      if event.investigation_id do
        [build_topic(:investigation, event.investigation_id) | topics]
      else
        topics
      end

    Enum.each(topics, fn topic ->
      Phoenix.PubSub.broadcast(@pubsub, topic, {:evidence_event, event})
    end)

    Logger.debug("[Evidence.Events] Broadcasted #{event.type} for graph #{event.graph_id}")

    :ok
  end

  @spec persist_event(event()) :: :ok
  defp persist_event(event) do
    # Store in Blackboard for replay capability
    frame_id =
      "evidence_event:#{event.investigation_id}:#{event.type}:#{System.unique_integer([:positive])}"

    blackboard_data = %{
      type: :evidence_event,
      event_type: event.type,
      graph_id: event.graph_id,
      tenant_id: event.tenant_id,
      investigation_id: event.investigation_id,
      timestamp: event.timestamp,
      payload: event.payload,
      metadata: event.metadata
    }

    case Blackboard.write_frame(frame_id, blackboard_data) do
      {:ok, _} ->
        Logger.debug("[Evidence.Events] Persisted event #{frame_id}")

      {:error, reason} ->
        Logger.warning("[Evidence.Events] Failed to persist event: #{inspect(reason)}")
    end

    :ok
  rescue
    e ->
      Logger.warning("[Evidence.Events] Exception persisting event: #{inspect(e)}")
      :ok
  end

  @spec fetch_events_from_blackboard(String.t()) :: {:ok, [event()]} | {:error, term()}
  defp fetch_events_from_blackboard(investigation_id) do
    case Blackboard.ping() do
      :ok ->
        filter_fn = fn frame ->
          content = Map.get(frame, :content, %{})

          Map.get(content, :type) == :evidence_event &&
            Map.get(content, :investigation_id) == investigation_id
        end

        events =
          Blackboard.search_frames(filter_fn)
          |> Enum.map(&frame_to_event/1)
          |> Enum.filter(&(&1 != nil))

        {:ok, events}

      {:error, _} ->
        {:error, :blackboard_unavailable}

      _ ->
        {:ok, []}
    end
  rescue
    e ->
      Logger.warning("[Evidence.Events] Exception fetching events: #{inspect(e)}")
      {:ok, []}
  end

  @spec frame_to_event(map()) :: event() | nil
  defp frame_to_event(frame) do
    content = Map.get(frame, :content, %{})

    if Map.get(content, :type) == :evidence_event do
      %{
        type: Map.get(content, :event_type),
        graph_id: Map.get(content, :graph_id),
        tenant_id: Map.get(content, :tenant_id),
        investigation_id: Map.get(content, :investigation_id),
        timestamp: parse_timestamp(Map.get(content, :timestamp)),
        payload: Map.get(content, :payload, %{}),
        metadata: Map.get(content, :metadata, %{})
      }
    else
      nil
    end
  end

  @spec parse_timestamp(term()) :: DateTime.t()
  defp parse_timestamp(%DateTime{} = dt), do: dt

  defp parse_timestamp(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp parse_timestamp(_), do: DateTime.utc_now() |> DateTime.truncate(:second)

  @spec filter_by_types([event()], [event_type()] | nil) :: [event()]
  defp filter_by_types(events, nil), do: events

  defp filter_by_types(events, types) when is_list(types) do
    Enum.filter(events, fn event -> event.type in types end)
  end

  @spec filter_by_time_range([event()], DateTime.t() | nil, DateTime.t() | nil) :: [event()]
  defp filter_by_time_range(events, nil, nil), do: events

  defp filter_by_time_range(events, from_ts, to_ts) do
    events
    |> maybe_filter_from(from_ts)
    |> maybe_filter_to(to_ts)
  end

  defp maybe_filter_from(events, nil), do: events

  defp maybe_filter_from(events, from_ts) do
    Enum.filter(events, fn event ->
      DateTime.compare(event.timestamp, from_ts) in [:gt, :eq]
    end)
  end

  defp maybe_filter_to(events, nil), do: events

  defp maybe_filter_to(events, to_ts) do
    Enum.filter(events, fn event ->
      DateTime.compare(event.timestamp, to_ts) in [:lt, :eq]
    end)
  end

  @spec sanitize_attributes(map()) :: map()
  defp sanitize_attributes(attrs) when is_map(attrs) do
    # Remove potentially large nested data for event payload
    attrs
    |> Map.drop([:raw_data, :binary_data, :full_text])
    |> Map.take([:name, :ico, :type, :status, :email, :domain, :phone, :address])
  end

  defp sanitize_attributes(_), do: %{}
end
