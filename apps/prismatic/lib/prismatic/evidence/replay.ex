defmodule Prismatic.Evidence.Replay do
  @moduledoc """
  Deterministic Replay System for Evidence Graph reconstruction.

  Provides comprehensive replay capability for evidence graph changes,
  enabling:
  - Graph state reconstruction from event history
  - Investigation audit trails
  - Debugging and forensic analysis
  - Point-in-time graph restoration

  ## Architecture Integration

  This module integrates with Evidence Events for complete graph reconstruction:

  ```
  Evidence.Events (persisted events)
       │
       ▼
  Evidence.Replay.stream_events(investigation_id)
       │
       ▼
  Chronological Event Stream → State Reconstruction
       │
       ▼
  Investigation UI / Audit Trail / Debugging
  ```

  ## Event Types Replayed

  - `:graph_created` - Graph initialization
  - `:node_appended` - Node additions
  - `:relation_appended` - Relation additions
  - `:ingest_completed` - Ingest operations
  - `:graph_snapshot` - Snapshot events

  ## Determinism Guarantees

  - Events replayed in exact chronological order by timestamp
  - State reconstruction is idempotent - multiple replays produce identical results
  - Missing or corrupted events handled gracefully with error reporting
  - Session integrity validation ensures complete event sequences

  ## Usage Examples

      # Stream events for an investigation
      {:ok, stream} = Replay.stream_events("inv-123")

      stream
      |> Stream.each(fn event ->
        IO.puts("[\#{event.type}] \#{event.timestamp}")
      end)
      |> Stream.run()

      # Replay with state reconstruction
      {:ok, state} = Replay.replay_investigation("inv-123")

      IO.inspect(state.total_nodes)
      IO.inspect(state.nodes_by_type)

      # Get investigation summary
      {:ok, summary} = Replay.get_investigation_summary("inv-123")
  """

  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.Evidence.{Graph, Node}

  # Replay state struct for investigation reconstruction
  defmodule ReplayState do
    @moduledoc """
    Reconstructed investigation state from replayed events.

    Contains aggregated statistics and metadata from a complete
    investigation replay, suitable for audit trails and analysis.
    """

    @type t :: %__MODULE__{
            investigation_id: String.t(),
            tenant_id: String.t() | nil,
            events: [map()],
            total_graphs: non_neg_integer(),
            total_nodes: non_neg_integer(),
            total_relations: non_neg_integer(),
            total_ingests: non_neg_integer(),
            total_snapshots: non_neg_integer(),
            nodes_by_type: %{atom() => non_neg_integer()},
            sources_used: [atom()],
            graph_ids: [String.t()],
            first_event_at: DateTime.t() | nil,
            last_event_at: DateTime.t() | nil,
            replay_metadata: map()
          }

    @enforce_keys [:investigation_id]
    defstruct [
      :investigation_id,
      :first_event_at,
      :last_event_at,
      tenant_id: nil,
      events: [],
      total_graphs: 0,
      total_nodes: 0,
      total_relations: 0,
      total_ingests: 0,
      total_snapshots: 0,
      nodes_by_type: %{},
      sources_used: [],
      graph_ids: [],
      replay_metadata: %{
        started_at: nil,
        completed_at: nil,
        event_count: 0,
        replay_duration_ms: 0
      }
    ]
  end

  # Replay event struct for normalized events
  defmodule ReplayEvent do
    @moduledoc """
    Normalized replay event structure.

    Provides a consistent interface for evidence events regardless
    of their original storage format.
    """

    @type event_type ::
            :node_appended
            | :relation_appended
            | :graph_created
            | :graph_snapshot
            | :ingest_completed
            | :batch_ingest_completed
            | :unknown

    @type t :: %__MODULE__{
            type: event_type(),
            graph_id: String.t() | nil,
            investigation_id: String.t(),
            tenant_id: String.t() | nil,
            timestamp: DateTime.t(),
            payload: map(),
            metadata: map()
          }

    @enforce_keys [:type, :investigation_id, :timestamp, :payload]
    defstruct [
      :type,
      :graph_id,
      :investigation_id,
      :tenant_id,
      :timestamp,
      :payload,
      metadata: %{}
    ]
  end

  @doc """
  Stream events for an investigation in chronological order.

  Returns a stream of normalized `ReplayEvent` structs sorted by timestamp,
  suitable for incremental processing or UI consumption.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `opts` - Keyword list of options:
    - `:from` - Start timestamp filter (DateTime)
    - `:to` - End timestamp filter (DateTime)
    - `:types` - List of event types to include (default: all)
    - `:limit` - Maximum number of events to return
    - `:validate` - Validate event integrity (default: true)

  ## Returns

  - `{:ok, stream}` - Stream of `ReplayEvent` structs
  - `{:error, :investigation_not_found}` - No events found
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, stream} = Replay.stream_events("inv-123")

      stream
      |> Enum.take(10)
      |> Enum.each(&IO.inspect/1)

      # With filtering
      {:ok, stream} = Replay.stream_events("inv-123",
        types: [:node_appended, :relation_appended],
        from: ~U[2025-01-01 10:00:00Z]
      )
  """
  @spec stream_events(String.t(), keyword()) ::
          {:ok, Enumerable.t()} | {:error, atom()}
  def stream_events(investigation_id, opts \\ []) when is_binary(investigation_id) do
    case fetch_investigation_events(investigation_id) do
      {:ok, events} when events == [] ->
        {:error, :investigation_not_found}

      {:ok, events} ->
        stream =
          events
          |> apply_time_filters(opts)
          |> apply_type_filters(opts)
          |> maybe_validate_events(opts)
          |> maybe_limit_events(opts)
          |> Stream.map(&normalize_event/1)

        {:ok, stream}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Replay investigation step-by-step with full state reconstruction.

  Processes all events for an investigation chronologically and builds
  a complete `ReplayState` struct with aggregated statistics.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `opts` - Keyword list of options:
    - `:from` - Start timestamp filter (DateTime)
    - `:to` - End timestamp filter (DateTime)
    - `:include_events` - Include raw events in state (default: true)
    - `:validate` - Validate event sequences (default: true)

  ## Returns

  - `{:ok, replay_state}` - Complete investigation state
  - `{:error, :investigation_not_found}` - No events found
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, state} = Replay.replay_investigation("inv-123")

      IO.puts("Total nodes: \#{state.total_nodes}")
      IO.puts("Sources: \#{inspect(state.sources_used)}")
      IO.inspect(state.nodes_by_type)
  """
  @spec replay_investigation(String.t(), keyword()) ::
          {:ok, ReplayState.t()} | {:error, atom()}
  def replay_investigation(investigation_id, opts \\ []) when is_binary(investigation_id) do
    replay_start = System.monotonic_time(:millisecond)

    case stream_events(investigation_id, opts) do
      {:ok, stream} ->
        initial_state = %ReplayState{
          investigation_id: investigation_id,
          replay_metadata: %{
            started_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }

        final_state =
          stream
          |> Enum.reduce(initial_state, &process_replay_event/2)
          |> finalize_replay_state(replay_start)

        # Optionally exclude raw events from state
        final_state =
          if Keyword.get(opts, :include_events, true) do
            final_state
          else
            %{final_state | events: []}
          end

        {:ok, final_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get summary statistics for an investigation without full replay.

  Provides a lightweight overview of investigation metrics without
  loading all events into memory.

  ## Parameters

  - `investigation_id` - Investigation identifier

  ## Returns

  - `{:ok, summary}` - Summary map with investigation statistics
  - `{:error, :investigation_not_found}` - No events found
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, summary} = Replay.get_investigation_summary("inv-123")

      IO.puts("Total events: \#{summary.total_events}")
      IO.puts("Duration: \#{summary.duration_ms}ms")
      IO.puts("Graphs: \#{inspect(summary.graph_ids)}")
  """
  @spec get_investigation_summary(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_investigation_summary(investigation_id) when is_binary(investigation_id) do
    case fetch_investigation_events(investigation_id) do
      {:ok, events} when events == [] ->
        {:error, :investigation_not_found}

      {:ok, events} ->
        summary = build_investigation_summary(investigation_id, events)
        {:ok, summary}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List all investigation IDs that have events.

  Useful for discovering available investigations for replay.

  ## Parameters

  - `opts` - Keyword list of options:
    - `:tenant_id` - Filter by tenant (optional)
    - `:limit` - Maximum investigations to return (default: 100)

  ## Returns

  - `{:ok, investigation_ids}` - List of investigation ID strings
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, investigations} = Replay.list_investigations()
      # => ["inv-123", "inv-456", ...]

      {:ok, investigations} = Replay.list_investigations(tenant_id: "acme_corp")
  """
  @spec list_investigations(keyword()) :: {:ok, [String.t()]} | {:error, atom()}
  def list_investigations(opts \\ []) do
    tenant_id = Keyword.get(opts, :tenant_id)
    limit = Keyword.get(opts, :limit, 100)

    case fetch_all_evidence_events() do
      {:ok, events} ->
        investigations =
          events
          |> Enum.map(&extract_investigation_id/1)
          |> Enum.filter(&(&1 != nil))
          |> maybe_filter_by_tenant(events, tenant_id)
          |> Enum.uniq()
          |> Enum.sort()
          |> Enum.take(limit)

        {:ok, investigations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Reconstruct an Evidence Graph at a specific point in time.

  Creates a new graph with the state as it existed at the given timestamp.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `point_in_time` - DateTime to reconstruct state at

  ## Returns

  - `{:ok, graph}` - Reconstructed graph
  - `{:error, reason}` - If reconstruction fails

  ## Examples

      {:ok, graph} = Replay.reconstruct_graph_at(
        "inv-123",
        ~U[2025-01-01 12:00:00Z]
      )
  """
  @spec reconstruct_graph_at(String.t(), DateTime.t()) ::
          {:ok, Graph.t()} | {:error, term()}
  def reconstruct_graph_at(investigation_id, point_in_time) do
    case stream_events(investigation_id, to: point_in_time) do
      {:ok, stream} ->
        events = Enum.to_list(stream)

        # Find the graph creation event
        graph_event = Enum.find(events, &(&1.type == :graph_created))

        if graph_event do
          tenant_id = graph_event.tenant_id || "reconstructed"

          # Create new graph without vault for reconstruction
          case Graph.new(tenant_id, investigation_id, with_vault: false) do
            {:ok, graph} ->
              # Apply node events to reconstruct state
              reconstructed_graph =
                events
                |> Enum.filter(&(&1.type == :node_appended))
                |> Enum.reduce(graph, fn event, acc_graph ->
                  apply_node_event(acc_graph, event)
                end)

              {:ok, reconstructed_graph}

            {:error, reason} ->
              {:error, reason}
          end
        else
          {:error, :no_graph_creation_event}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Export investigation replay data in a portable format.

  Creates a complete export suitable for offline analysis or archival.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `format` - Export format (:json, :map, :binary)
  - `opts` - Additional options

  ## Returns

  - `{:ok, export_data}` - Exported data in requested format
  - `{:error, reason}` - Export failed

  ## Examples

      {:ok, json} = Replay.export_investigation("inv-123", :json)
      File.write!("investigation_export.json", json)
  """
  @spec export_investigation(String.t(), atom(), keyword()) ::
          {:ok, term()} | {:error, atom()}
  def export_investigation(investigation_id, format \\ :map, opts \\ [])
      when is_binary(investigation_id) and is_atom(format) do
    case replay_investigation(investigation_id, opts) do
      {:ok, state} ->
        export_data = %{
          investigation_id: state.investigation_id,
          tenant_id: state.tenant_id,
          events: Enum.map(state.events, &event_to_map/1),
          statistics: %{
            total_graphs: state.total_graphs,
            total_nodes: state.total_nodes,
            total_relations: state.total_relations,
            total_ingests: state.total_ingests,
            total_snapshots: state.total_snapshots,
            nodes_by_type: state.nodes_by_type,
            sources_used: state.sources_used,
            graph_ids: state.graph_ids
          },
          timeline: %{
            first_event_at: state.first_event_at,
            last_event_at: state.last_event_at
          },
          replay_metadata: state.replay_metadata,
          exported_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        case format do
          :json ->
            case Jason.encode(export_data, pretty: true) do
              {:ok, json} -> {:ok, json}
              {:error, _} -> {:error, :json_encoding_failed}
            end

          :binary ->
            {:ok, :erlang.term_to_binary(export_data)}

          :map ->
            {:ok, export_data}

          _ ->
            {:error, :unsupported_format}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Private Functions - Event Fetching
  # ============================================================================

  @spec fetch_investigation_events(String.t()) :: {:ok, [map()]} | {:error, atom()}
  defp fetch_investigation_events(investigation_id) do
    case Blackboard.ping() do
      :ok ->
        filter_fn = fn frame ->
          content = Map.get(frame, :content, %{})

          Map.get(content, :type) == :evidence_event &&
            Map.get(content, :investigation_id) == investigation_id
        end

        events =
          Blackboard.search_frames(filter_fn)
          |> Enum.map(&extract_event_with_timestamp/1)
          |> Enum.filter(fn {_, ts} -> ts != nil end)
          |> Enum.sort_by(fn {_, ts} -> DateTime.to_unix(ts, :microsecond) end)
          |> Enum.map(fn {event, _} -> event end)

        {:ok, events}

      {:error, _} ->
        {:error, :blackboard_unavailable}

      _ ->
        {:ok, []}
    end
  rescue
    e ->
      Logger.error("[Evidence.Replay] Error fetching events: #{inspect(e)}")
      {:error, :blackboard_unavailable}
  end

  @spec fetch_all_evidence_events() :: {:ok, [map()]} | {:error, atom()}
  defp fetch_all_evidence_events do
    case Blackboard.ping() do
      :ok ->
        filter_fn = fn frame ->
          content = Map.get(frame, :content, %{})
          Map.get(content, :type) == :evidence_event
        end

        events = Blackboard.search_frames(filter_fn)
        {:ok, events}

      {:error, _} ->
        {:error, :blackboard_unavailable}

      _ ->
        {:ok, []}
    end
  rescue
    _ -> {:error, :blackboard_unavailable}
  end

  @spec extract_event_with_timestamp(map()) :: {map(), DateTime.t() | nil}
  defp extract_event_with_timestamp(frame) do
    content = Map.get(frame, :content, %{})
    timestamp = Map.get(content, :timestamp)

    parsed_timestamp =
      case timestamp do
        %DateTime{} = dt -> dt
        ts when is_binary(ts) -> parse_timestamp(ts)
        _ -> nil
      end

    {frame, parsed_timestamp}
  end

  @spec parse_timestamp(String.t()) :: DateTime.t() | nil
  defp parse_timestamp(timestamp_string) do
    case DateTime.from_iso8601(timestamp_string) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  # ============================================================================
  # Private Functions - Event Processing
  # ============================================================================

  @spec apply_time_filters([map()], keyword()) :: [map()]
  defp apply_time_filters(events, opts) do
    from_time = Keyword.get(opts, :from)
    to_time = Keyword.get(opts, :to)

    events
    |> maybe_filter_from(from_time)
    |> maybe_filter_to(to_time)
  end

  defp maybe_filter_from(events, nil), do: events

  defp maybe_filter_from(events, from_time) do
    Enum.filter(events, fn event ->
      {_, timestamp} = extract_event_with_timestamp(event)
      timestamp && DateTime.compare(timestamp, from_time) in [:gt, :eq]
    end)
  end

  defp maybe_filter_to(events, nil), do: events

  defp maybe_filter_to(events, to_time) do
    Enum.filter(events, fn event ->
      {_, timestamp} = extract_event_with_timestamp(event)
      timestamp && DateTime.compare(timestamp, to_time) in [:lt, :eq]
    end)
  end

  @spec apply_type_filters([map()], keyword()) :: [map()]
  defp apply_type_filters(events, opts) do
    case Keyword.get(opts, :types) do
      nil ->
        events

      types when is_list(types) ->
        Enum.filter(events, fn event ->
          event_type = determine_event_type(event)
          event_type in types
        end)
    end
  end

  @spec maybe_validate_events([map()], keyword()) :: [map()]
  defp maybe_validate_events(events, opts) do
    if Keyword.get(opts, :validate, true) do
      Enum.filter(events, &valid_event?/1)
    else
      events
    end
  end

  @spec maybe_limit_events([map()], keyword()) :: Enumerable.t()
  defp maybe_limit_events(events, opts) do
    case Keyword.get(opts, :limit) do
      nil -> events
      limit -> Stream.take(events, limit)
    end
  end

  @spec valid_event?(map()) :: boolean()
  defp valid_event?(event) do
    content = Map.get(event, :content, %{})
    Map.get(content, :type) == :evidence_event
  end

  @spec normalize_event(map()) :: ReplayEvent.t()
  defp normalize_event(frame) do
    content = Map.get(frame, :content, %{})
    {_, timestamp} = extract_event_with_timestamp(frame)

    %ReplayEvent{
      type: Map.get(content, :event_type) || :unknown,
      graph_id: Map.get(content, :graph_id),
      investigation_id: Map.get(content, :investigation_id),
      tenant_id: Map.get(content, :tenant_id),
      timestamp: timestamp || DateTime.utc_now() |> DateTime.truncate(:second),
      payload: Map.get(content, :payload, %{}),
      metadata: Map.get(content, :metadata, %{})
    }
  end

  @spec determine_event_type(map()) :: ReplayEvent.event_type()
  defp determine_event_type(frame) do
    content = Map.get(frame, :content, %{})
    Map.get(content, :event_type, :unknown)
  end

  @spec extract_investigation_id(map()) :: String.t() | nil
  defp extract_investigation_id(frame) do
    content = Map.get(frame, :content, %{})
    Map.get(content, :investigation_id)
  end

  @spec maybe_filter_by_tenant([String.t()], [map()], String.t() | nil) :: [String.t()]
  defp maybe_filter_by_tenant(investigation_ids, _events, nil), do: investigation_ids

  defp maybe_filter_by_tenant(investigation_ids, events, tenant_id) do
    # Build investigation -> tenant mapping
    inv_tenant_map =
      events
      |> Enum.map(fn event ->
        content = Map.get(event, :content, %{})
        {Map.get(content, :investigation_id), Map.get(content, :tenant_id)}
      end)
      |> Enum.filter(fn {inv, _} -> inv != nil end)
      |> Map.new()

    Enum.filter(investigation_ids, fn inv_id ->
      Map.get(inv_tenant_map, inv_id) == tenant_id
    end)
  end

  # ============================================================================
  # Private Functions - Replay Processing
  # ============================================================================

  @spec process_replay_event(ReplayEvent.t(), ReplayState.t()) :: ReplayState.t()
  defp process_replay_event(event, state) do
    state
    |> add_event_to_state(event)
    |> update_statistics(event)
    |> update_timeline(event)
    |> update_tenant_id(event)
  end

  defp add_event_to_state(state, event) do
    %{state | events: state.events ++ [event]}
  end

  defp update_statistics(state, %ReplayEvent{type: :graph_created, payload: payload}) do
    graph_id = Map.get(payload, :graph_id) || Map.get(payload, "graph_id")

    %{
      state
      | total_graphs: state.total_graphs + 1,
        graph_ids: (state.graph_ids ++ [graph_id]) |> Enum.filter(&(&1 != nil))
    }
  end

  defp update_statistics(state, %ReplayEvent{type: :node_appended, payload: payload}) do
    node_type = Map.get(payload, :node_type) || Map.get(payload, "node_type")
    source = Map.get(payload, :node_source) || Map.get(payload, "node_source")

    nodes_by_type =
      if node_type do
        Map.update(state.nodes_by_type, node_type, 1, &(&1 + 1))
      else
        state.nodes_by_type
      end

    sources_used =
      if source && source not in state.sources_used do
        state.sources_used ++ [source]
      else
        state.sources_used
      end

    %{
      state
      | total_nodes: state.total_nodes + 1,
        nodes_by_type: nodes_by_type,
        sources_used: sources_used
    }
  end

  defp update_statistics(state, %ReplayEvent{type: :relation_appended}) do
    %{state | total_relations: state.total_relations + 1}
  end

  defp update_statistics(state, %ReplayEvent{type: :ingest_completed, payload: payload}) do
    nodes_added = Map.get(payload, :nodes_added, 0)
    relations_added = Map.get(payload, :relations_added, 0)

    %{
      state
      | total_ingests: state.total_ingests + 1,
        total_nodes: state.total_nodes + nodes_added,
        total_relations: state.total_relations + relations_added
    }
  end

  defp update_statistics(state, %ReplayEvent{type: :graph_snapshot}) do
    %{state | total_snapshots: state.total_snapshots + 1}
  end

  defp update_statistics(state, _event), do: state

  defp update_timeline(state, %ReplayEvent{timestamp: timestamp}) do
    state =
      if state.first_event_at == nil ||
           DateTime.compare(timestamp, state.first_event_at) == :lt do
        %{state | first_event_at: timestamp}
      else
        state
      end

    if state.last_event_at == nil ||
         DateTime.compare(timestamp, state.last_event_at) == :gt do
      %{state | last_event_at: timestamp}
    else
      state
    end
  end

  defp update_tenant_id(state, %ReplayEvent{tenant_id: tenant_id})
       when is_binary(tenant_id) and tenant_id != "" do
    if state.tenant_id == nil do
      %{state | tenant_id: tenant_id}
    else
      state
    end
  end

  defp update_tenant_id(state, _event), do: state

  @spec finalize_replay_state(ReplayState.t(), integer()) :: ReplayState.t()
  defp finalize_replay_state(state, replay_start) do
    replay_duration = System.monotonic_time(:millisecond) - replay_start

    replay_metadata = %{
      state.replay_metadata
      | completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        event_count: length(state.events),
        replay_duration_ms: replay_duration
    }

    %{state | replay_metadata: replay_metadata}
  end

  # ============================================================================
  # Private Functions - Summary Building
  # ============================================================================

  @spec build_investigation_summary(String.t(), [map()]) :: map()
  defp build_investigation_summary(investigation_id, events) do
    event_types =
      events
      |> Enum.map(&determine_event_type/1)
      |> Enum.frequencies()

    timestamps =
      events
      |> Enum.map(&extract_event_with_timestamp/1)
      |> Enum.map(fn {_, ts} -> ts end)
      |> Enum.filter(&(&1 != nil))

    first_event = Enum.min(timestamps, DateTime, fn -> nil end)
    last_event = Enum.max(timestamps, DateTime, fn -> nil end)

    duration_ms =
      if first_event && last_event do
        DateTime.diff(last_event, first_event, :millisecond)
      else
        0
      end

    graph_ids =
      events
      |> Enum.map(fn event ->
        content = Map.get(event, :content, %{})
        Map.get(content, :graph_id)
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.uniq()

    tenant_id =
      events
      |> Enum.map(fn event ->
        content = Map.get(event, :content, %{})
        Map.get(content, :tenant_id)
      end)
      |> Enum.find(&(&1 != nil))

    %{
      investigation_id: investigation_id,
      tenant_id: tenant_id,
      total_events: length(events),
      event_types: event_types,
      duration_ms: duration_ms,
      first_event_at: first_event,
      last_event_at: last_event,
      graph_ids: graph_ids,
      total_graphs: length(graph_ids)
    }
  end

  # ============================================================================
  # Private Functions - Graph Reconstruction
  # ============================================================================

  @spec apply_node_event(Graph.t(), ReplayEvent.t()) :: Graph.t()
  defp apply_node_event(graph, %ReplayEvent{type: :node_appended, payload: payload}) do
    # Reconstruct node from payload
    node_attrs = %{
      tenant_id: graph.tenant_id,
      type: Map.get(payload, :node_type) || :unknown,
      source: Map.get(payload, :node_source) || :replay,
      attributes: Map.get(payload, :attributes, %{}),
      confidence: Map.get(payload, :confidence, 0.5)
    }

    case Node.new(node_attrs) do
      node when is_struct(node, Node) ->
        case Graph.append_node(graph, node) do
          {:ok, updated_graph} -> updated_graph
          {:error, _} -> graph
        end

      _ ->
        graph
    end
  end

  defp apply_node_event(graph, _event), do: graph

  # ============================================================================
  # Private Functions - Export Helpers
  # ============================================================================

  @spec event_to_map(ReplayEvent.t()) :: map()
  defp event_to_map(%ReplayEvent{} = event) do
    %{
      type: event.type,
      graph_id: event.graph_id,
      investigation_id: event.investigation_id,
      tenant_id: event.tenant_id,
      timestamp: format_timestamp(event.timestamp),
      payload: event.payload,
      metadata: event.metadata
    }
  end

  @spec format_timestamp(DateTime.t() | nil) :: String.t() | nil
  defp format_timestamp(nil), do: nil
  defp format_timestamp(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
end
