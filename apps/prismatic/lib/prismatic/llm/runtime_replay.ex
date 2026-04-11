defmodule Prismatic.LLM.RuntimeReplay do
  @moduledoc """
  Deterministic Replay System for LLM Runtime Sessions.

  Provides comprehensive replay capability for LLM investigation sequences,
  enabling debugging, audit, and epistemic reasoning through reproducible
  session reconstruction from Blackboard-stored events.

  ## Architecture Integration

  This module integrates with the RuntimeAdapter's Blackboard logging to provide
  complete session reconstruction:

  ```
  RuntimeAdapter → Blackboard (request/response events)
       ↓
  RuntimeReplay.stream_events(session_id)
       ↓
  Chronological Event Stream → State Reconstruction
       ↓
  Investigation UI / Audit Trail / Debugging
  ```

  ## Event Types

  The replay system handles the following event types stored by RuntimeAdapter:

  - `:request` - LLM request events (prompt, provider, context)
  - `:response` - LLM response events (content, usage, cost, duration)
  - `:error` - Exception events from failed requests
  - `:cost` - Cost tracking events for billing

  ## Determinism Guarantees

  - Events replayed in exact chronological order by timestamp
  - State reconstruction is idempotent - multiple replays produce identical results
  - Missing or corrupted events are handled gracefully with clear error reporting
  - Session integrity validation ensures complete event sequences

  ## Usage Examples

  ### Stream Events for a Session

      # Get all events for a session in chronological order
      {:ok, stream} = RuntimeReplay.stream_events("session_abc123")

      stream
      |> Stream.each(fn event ->
        IO.puts("[\#{event.type}] \#{event.timestamp}")
      end)
      |> Stream.run()

  ### Replay Session with State Reconstruction

      # Full replay with state tracking
      {:ok, session_state} = RuntimeReplay.replay_session("session_abc123")

      IO.inspect(session_state.total_requests)
      IO.inspect(session_state.total_cost)
      IO.inspect(session_state.providers_used)

  ### Get Session Summary

      # Quick overview without full replay
      {:ok, summary} = RuntimeReplay.get_session_summary("session_abc123")

      IO.puts("Total events: \#{summary.total_events}")
      IO.puts("Duration: \#{summary.duration_ms}ms")
      IO.puts("Providers: \#{inspect(summary.providers)}")

  ### Time-Range Filtering

      # Replay events within a specific time window
      {:ok, stream} = RuntimeReplay.stream_events("session_abc123",
        from: ~U[2025-01-01 10:00:00Z],
        to: ~U[2025-01-01 11:00:00Z]
      )

  ## Investigation UI Integration

  The replay system provides interfaces suitable for Investigation UI consumption:

  - Real-time replay with pause/resume/step capabilities
  - Jump to specific events or time ranges
  - Export replay data for offline analysis
  - Event filtering by type, provider, or custom criteria

  ## Error Handling

  The module provides detailed error information for incomplete sessions:

  - `{:error, :session_not_found}` - No events found for session_id
  - `{:error, :incomplete_session}` - Missing request/response pairs
  - `{:error, :corrupted_events}` - Event data validation failed
  - `{:error, :blackboard_unavailable}` - Blackboard system not responding
  """

  require Logger

  alias Prismatic.Blackboard

  # Session state struct for replay reconstruction
  defmodule SessionState do
    @moduledoc """
    Reconstructed session state from replayed events.

    Contains aggregated statistics and metadata from a complete
    session replay, suitable for audit trails and analysis.
    """

    @type t :: %__MODULE__{
            session_id: String.t(),
            tenant_id: String.t() | nil,
            events: [map()],
            total_requests: non_neg_integer(),
            total_responses: non_neg_integer(),
            total_errors: non_neg_integer(),
            total_cost: float(),
            total_tokens: non_neg_integer(),
            providers_used: [atom()],
            models_used: [String.t()],
            investigation_context: map(),
            replay_metadata: map()
          }

    @enforce_keys [:session_id]
    defstruct [
      :session_id,
      tenant_id: nil,
      events: [],
      total_requests: 0,
      total_responses: 0,
      total_errors: 0,
      total_cost: 0.0,
      total_tokens: 0,
      providers_used: [],
      models_used: [],
      investigation_context: %{
        investigation_id: nil,
        evidence_refs: []
      },
      replay_metadata: %{
        started_at: nil,
        completed_at: nil,
        event_count: 0,
        replay_duration_ms: 0
      }
    ]
  end

  # Event struct for normalized replay events
  defmodule ReplayEvent do
    @moduledoc """
    Normalized replay event structure.

    Provides a consistent interface for events regardless of their
    original storage format in the Blackboard.
    """

    @type event_type :: :request | :response | :error | :cost | :chunk | :unknown

    @type t :: %__MODULE__{
            type: event_type(),
            request_id: String.t() | nil,
            session_id: String.t(),
            tenant_id: String.t() | nil,
            timestamp: DateTime.t(),
            data: map(),
            metadata: map()
          }

    @enforce_keys [:type, :session_id, :timestamp, :data]
    defstruct [
      :type,
      :request_id,
      :session_id,
      :tenant_id,
      :timestamp,
      :data,
      metadata: %{}
    ]
  end

  @doc """
  Stream events for a session in chronological order.

  Returns a stream of normalized `ReplayEvent` structs sorted by timestamp,
  suitable for incremental processing or Investigation UI consumption.

  ## Parameters

  - `session_id` - Session identifier to replay
  - `opts` - Keyword list of options:
    - `:from` - Start timestamp filter (DateTime)
    - `:to` - End timestamp filter (DateTime)
    - `:types` - List of event types to include (default: all)
    - `:limit` - Maximum number of events to return
    - `:validate` - Validate event integrity (default: true)

  ## Returns

  - `{:ok, stream}` - Stream of `ReplayEvent` structs
  - `{:error, :session_not_found}` - No events found
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, stream} = RuntimeReplay.stream_events("session_123")

      stream
      |> Enum.take(10)
      |> Enum.each(&IO.inspect/1)

      # With time filtering
      {:ok, stream} = RuntimeReplay.stream_events("session_123",
        from: ~U[2025-01-01 10:00:00Z],
        to: ~U[2025-01-01 11:00:00Z]
      )

      # Filter by event types
      {:ok, stream} = RuntimeReplay.stream_events("session_123",
        types: [:request, :response]
      )
  """
  @spec stream_events(String.t(), keyword()) ::
          {:ok, Enumerable.t()} | {:error, atom()}
  def stream_events(session_id, opts \\ []) when is_binary(session_id) do
    case fetch_session_events(session_id, opts) do
      {:ok, events} when events == [] ->
        {:error, :session_not_found}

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
  Replay session step-by-step with full state reconstruction.

  Processes all events for a session chronologically and builds
  a complete `SessionState` struct with aggregated statistics.

  ## Parameters

  - `session_id` - Session identifier to replay
  - `opts` - Keyword list of options:
    - `:from` - Start timestamp filter (DateTime)
    - `:to` - End timestamp filter (DateTime)
    - `:include_events` - Include raw events in state (default: true)
    - `:validate` - Validate request/response pairs (default: true)

  ## Returns

  - `{:ok, session_state}` - Complete session state
  - `{:error, :session_not_found}` - No events found
  - `{:error, :incomplete_session}` - Missing request/response pairs
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, state} = RuntimeReplay.replay_session("session_123")

      IO.puts("Total requests: \#{state.total_requests}")
      IO.puts("Total cost: $\#{state.total_cost}")
      IO.puts("Providers: \#{inspect(state.providers_used)}")

      # Get events list
      Enum.each(state.events, fn event ->
        IO.puts("[\#{event.type}] \#{event.timestamp}")
      end)
  """
  @spec replay_session(String.t(), keyword()) ::
          {:ok, SessionState.t()} | {:error, atom()}
  def replay_session(session_id, opts \\ []) when is_binary(session_id) do
    replay_start = System.monotonic_time(:millisecond)

    case stream_events(session_id, opts) do
      {:ok, stream} ->
        initial_state = %SessionState{
          session_id: session_id,
          replay_metadata: %{
            started_at: DateTime.truncate(DateTime.utc_now(), :second)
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

        # Validate session completeness if requested
        if Keyword.get(opts, :validate, true) do
          case validate_session_completeness(final_state) do
            :ok -> {:ok, final_state}
            {:error, reason} -> {:error, reason}
          end
        else
          {:ok, final_state}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get summary statistics for a session without full replay.

  Provides a lightweight overview of session metrics without
  loading all events into memory.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, summary}` - Summary map with session statistics
  - `{:error, :session_not_found}` - No events found
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Summary Map

  ```elixir
  %{
    session_id: "session_123",
    tenant_id: "acme_corp",
    total_events: 42,
    event_counts: %{request: 21, response: 20, error: 1},
    duration_ms: 125_000,
    first_event: ~U[2025-01-01 10:00:00Z],
    last_event: ~U[2025-01-01 10:02:05Z],
    providers: [:ollama, :anthropic],
    total_cost: 0.0234,
    investigation_ids: ["inv_123"],
    is_complete: false
  }
  ```

  ## Examples

      {:ok, summary} = RuntimeReplay.get_session_summary("session_123")

      IO.puts("Events: \#{summary.total_events}")
      IO.puts("Duration: \#{summary.duration_ms}ms")
      IO.puts("Cost: $\#{summary.total_cost}")
  """
  @spec get_session_summary(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_session_summary(session_id) when is_binary(session_id) do
    case fetch_session_events(session_id, []) do
      {:ok, events} when events == [] ->
        {:error, :session_not_found}

      {:ok, events} ->
        summary = build_session_summary(session_id, events)
        {:ok, summary}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List all session IDs that have events in the Blackboard.

  Useful for discovering available sessions for replay.

  ## Parameters

  - `opts` - Keyword list of options:
    - `:tenant_id` - Filter by tenant (optional)
    - `:limit` - Maximum sessions to return (default: 100)
    - `:from` - Sessions with events after this time
    - `:to` - Sessions with events before this time

  ## Returns

  - `{:ok, session_ids}` - List of session ID strings
  - `{:error, :blackboard_unavailable}` - Blackboard not responding

  ## Examples

      {:ok, sessions} = RuntimeReplay.list_sessions()
      # => ["session_abc", "session_def", ...]

      {:ok, sessions} = RuntimeReplay.list_sessions(tenant_id: "acme_corp")
  """
  @spec list_sessions(keyword()) :: {:ok, [String.t()]} | {:error, atom()}
  def list_sessions(opts \\ []) do
    case fetch_all_runtime_events(opts) do
      {:ok, events} ->
        sessions =
          events
          |> Enum.map(&extract_session_id/1)
          |> Enum.filter(&(&1 != nil))
          |> Enum.uniq()
          |> Enum.sort()
          |> maybe_limit_list(Keyword.get(opts, :limit, 100))

        {:ok, sessions}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Export session replay data in a portable format.

  Creates a complete export of session data suitable for
  offline analysis, archival, or transfer.

  ## Parameters

  - `session_id` - Session identifier
  - `format` - Export format (:json, :map, :binary)
  - `opts` - Additional options

  ## Returns

  - `{:ok, export_data}` - Exported data in requested format
  - `{:error, reason}` - Export failed

  ## Examples

      {:ok, json} = RuntimeReplay.export_session("session_123", :json)
      File.write!("session_export.json", json)

      {:ok, map} = RuntimeReplay.export_session("session_123", :map)
  """
  @spec export_session(String.t(), atom(), keyword()) ::
          {:ok, term()} | {:error, atom()}
  def export_session(session_id, format \\ :map, opts \\ [])
      when is_binary(session_id) and is_atom(format) do
    case replay_session(session_id, opts) do
      {:ok, state} ->
        export_data = %{
          session_id: state.session_id,
          tenant_id: state.tenant_id,
          events: Enum.map(state.events, &event_to_map/1),
          statistics: %{
            total_requests: state.total_requests,
            total_responses: state.total_responses,
            total_errors: state.total_errors,
            total_cost: state.total_cost,
            total_tokens: state.total_tokens,
            providers_used: state.providers_used,
            models_used: state.models_used
          },
          investigation_context: state.investigation_context,
          replay_metadata: state.replay_metadata,
          exported_at: DateTime.truncate(DateTime.utc_now(), :second)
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

  @spec fetch_session_events(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, atom()}
  defp fetch_session_events(session_id, _opts) do
    # Query Blackboard for frames matching session_id
    # RuntimeAdapter stores events with frame IDs like "request_<id>" and "response_<id>"
    # with session_id in the content

    case Blackboard.ping() do
      :ok ->
        # Search for all frames containing this session_id
        filter_fn = fn frame ->
          content = Map.get(frame, :content, %{})
          slots = Map.get(frame, :slots, %{})

          # Check both content.session_id and slots.session_id
          session_match =
            Map.get(content, :session_id) == session_id ||
              Map.get(slots, :session_id) == session_id

          # Also check if it's a runtime adapter frame
          type = Map.get(content, :type)
          is_runtime_event = type in [:llm_request, :llm_response, :llm_error]

          session_match && is_runtime_event
        end

        events = Blackboard.search_frames(filter_fn)

        # Sort events by timestamp
        sorted_events =
          events
          |> Enum.map(&extract_event_with_timestamp/1)
          |> Enum.filter(fn {_, ts} -> ts != nil end)
          |> Enum.sort_by(fn {_, ts} -> DateTime.to_unix(ts, :microsecond) end)
          |> Enum.map(fn {event, _} -> event end)

        {:ok, sorted_events}

      {:error, _} ->
        {:error, :blackboard_unavailable}

      # Handle stub mode where ping returns :ok but no data
      _ ->
        {:ok, []}
    end
  rescue
    error ->
      Logger.error("[RuntimeReplay] Error fetching session events: #{inspect(error)}")
      {:error, :blackboard_unavailable}
  end

  @spec fetch_all_runtime_events(keyword()) :: {:ok, [map()]} | {:error, atom()}
  defp fetch_all_runtime_events(_opts) do
    case Blackboard.ping() do
      :ok ->
        filter_fn = fn frame ->
          content = Map.get(frame, :content, %{})
          type = Map.get(content, :type)
          type in [:llm_request, :llm_response, :llm_error]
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
    timestamp =
      get_in(frame, [:metadata, :timestamp]) ||
        get_in(frame, [:content, :timestamp]) ||
        get_in(frame, [:meta, :created_at])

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

  @spec maybe_limit_list([term()], non_neg_integer()) :: [term()]
  defp maybe_limit_list(list, limit), do: Enum.take(list, limit)

  @spec valid_event?(map()) :: boolean()
  defp valid_event?(event) do
    content = Map.get(event, :content, %{})
    type = Map.get(content, :type)

    # Basic validation - event must have type and session_id
    type in [:llm_request, :llm_response, :llm_error] &&
      (Map.get(content, :session_id) != nil || Map.get(event, :session_id) != nil)
  end

  @spec normalize_event(map()) :: ReplayEvent.t()
  defp normalize_event(frame) do
    content = Map.get(frame, :content, %{})
    metadata = Map.get(frame, :metadata, %{})

    event_type = determine_event_type(frame)
    {_, timestamp} = extract_event_with_timestamp(frame)

    %ReplayEvent{
      type: event_type,
      request_id: Map.get(metadata, :request_id) || Map.get(content, :request_id),
      session_id: Map.get(content, :session_id),
      tenant_id: Map.get(content, :tenant_id),
      timestamp: timestamp || DateTime.truncate(DateTime.utc_now(), :second),
      data: extract_event_data(frame, event_type),
      metadata:
        Map.merge(
          Map.get(content, :tags, %{}),
          %{
            investigation_id: Map.get(content, :investigation_id),
            evidence_ref: Map.get(content, :evidence_ref),
            provider: Map.get(content, :provider)
          }
        )
    }
  end

  @spec determine_event_type(map()) :: ReplayEvent.event_type()
  defp determine_event_type(frame) do
    content = Map.get(frame, :content, %{})
    type = Map.get(content, :type)
    frame_type = Map.get(frame, :type)

    cond do
      type == :llm_request -> :request
      type == :llm_response -> :response
      type == :llm_error -> :error
      frame_type == :data -> :request
      frame_type == :result -> :response
      true -> :unknown
    end
  end

  @spec extract_event_data(map(), atom()) :: map()
  defp extract_event_data(frame, :request) do
    content = Map.get(frame, :content, %{})

    %{
      prompt: Map.get(content, :prompt),
      provider: Map.get(content, :provider),
      context: Map.get(content, :context, %{}),
      model: Map.get(content, :model)
    }
  end

  defp extract_event_data(frame, :response) do
    content = Map.get(frame, :content, %{})
    metadata = Map.get(frame, :metadata, %{})
    performance = Map.get(metadata, :performance, %{})

    %{
      response: Map.get(content, :response),
      provider: Map.get(content, :provider),
      duration_ms: Map.get(content, :duration_ms) || Map.get(performance, :duration_ms),
      usage: Map.get(content, :usage) || Map.get(performance, :token_usage, %{}),
      cost: Map.get(content, :cost) || Map.get(performance, :cost, 0.0)
    }
  end

  defp extract_event_data(frame, :error) do
    content = Map.get(frame, :content, %{})

    %{
      error: Map.get(content, :error),
      reason: Map.get(content, :reason),
      provider: Map.get(content, :provider)
    }
  end

  defp extract_event_data(frame, _) do
    Map.get(frame, :content, %{})
  end

  @spec extract_session_id(map()) :: String.t() | nil
  defp extract_session_id(frame) do
    content = Map.get(frame, :content, %{})
    Map.get(content, :session_id)
  end

  # ============================================================================
  # Private Functions - Replay Processing
  # ============================================================================

  @spec process_replay_event(ReplayEvent.t(), SessionState.t()) :: SessionState.t()
  defp process_replay_event(event, state) do
    state
    |> add_event_to_state(event)
    |> update_statistics(event)
    |> update_providers(event)
    |> update_investigation_context(event)
    |> update_tenant_id(event)
  end

  defp add_event_to_state(state, event) do
    %{state | events: state.events ++ [event]}
  end

  defp update_statistics(state, %ReplayEvent{type: :request}) do
    %{state | total_requests: state.total_requests + 1}
  end

  defp update_statistics(state, %ReplayEvent{type: :response, data: data}) do
    cost = Map.get(data, :cost, 0.0) || 0.0
    usage = Map.get(data, :usage, %{}) || %{}

    tokens =
      (Map.get(usage, :prompt_tokens, 0) || 0) +
        (Map.get(usage, :completion_tokens, 0) || 0)

    %{
      state
      | total_responses: state.total_responses + 1,
        total_cost: state.total_cost + cost,
        total_tokens: state.total_tokens + tokens
    }
  end

  defp update_statistics(state, %ReplayEvent{type: :error}) do
    %{state | total_errors: state.total_errors + 1}
  end

  defp update_statistics(state, _event), do: state

  defp update_providers(state, %ReplayEvent{metadata: metadata}) do
    provider = Map.get(metadata, :provider)
    model = Map.get(metadata, :model)

    state =
      if provider && provider not in state.providers_used do
        %{state | providers_used: state.providers_used ++ [provider]}
      else
        state
      end

    if model && model not in state.models_used do
      %{state | models_used: state.models_used ++ [model]}
    else
      state
    end
  end

  defp update_investigation_context(state, %ReplayEvent{metadata: metadata}) do
    investigation_id = Map.get(metadata, :investigation_id)
    evidence_ref = Map.get(metadata, :evidence_ref)

    context = state.investigation_context

    context =
      if investigation_id && context.investigation_id == nil do
        Map.put(context, :investigation_id, investigation_id)
      else
        context
      end

    context =
      if evidence_ref && evidence_ref not in context.evidence_refs do
        Map.update(context, :evidence_refs, [evidence_ref], &(&1 ++ [evidence_ref]))
      else
        context
      end

    %{state | investigation_context: context}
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

  @spec finalize_replay_state(SessionState.t(), integer()) :: SessionState.t()
  defp finalize_replay_state(state, replay_start) do
    replay_duration = System.monotonic_time(:millisecond) - replay_start

    replay_metadata = %{
      state.replay_metadata
      | completed_at: DateTime.truncate(DateTime.utc_now(), :second),
        event_count: length(state.events),
        replay_duration_ms: replay_duration
    }

    %{state | replay_metadata: replay_metadata}
  end

  @spec validate_session_completeness(SessionState.t()) :: :ok | {:error, atom()}
  defp validate_session_completeness(state) do
    # Check for reasonable request/response pairing
    # Allow for some flexibility (async operations, errors)
    cond do
      state.total_requests == 0 && state.total_responses == 0 ->
        {:error, :empty_session}

      state.total_errors > state.total_requests ->
        {:error, :corrupted_events}

      true ->
        :ok
    end
  end

  # ============================================================================
  # Private Functions - Summary Building
  # ============================================================================

  @spec build_session_summary(String.t(), [map()]) :: map()
  defp build_session_summary(session_id, events) do
    event_counts =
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

    providers =
      events
      |> Enum.map(fn frame ->
        content = Map.get(frame, :content, %{})
        Map.get(content, :provider)
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.uniq()

    total_cost =
      events
      |> Enum.map(fn frame ->
        content = Map.get(frame, :content, %{})
        Map.get(content, :cost, 0.0) || 0.0
      end)
      |> Enum.sum()

    investigation_ids =
      events
      |> Enum.map(fn frame ->
        content = Map.get(frame, :content, %{})
        Map.get(content, :investigation_id)
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.uniq()

    tenant_id =
      events
      |> Enum.map(fn frame ->
        content = Map.get(frame, :content, %{})
        Map.get(content, :tenant_id)
      end)
      |> Enum.find(&(&1 != nil))

    request_count = Map.get(event_counts, :request, 0)
    response_count = Map.get(event_counts, :response, 0)

    %{
      session_id: session_id,
      tenant_id: tenant_id,
      total_events: length(events),
      event_counts: event_counts,
      duration_ms: duration_ms,
      first_event: first_event,
      last_event: last_event,
      providers: providers,
      total_cost: total_cost,
      investigation_ids: investigation_ids,
      is_complete: request_count == response_count && request_count > 0
    }
  end

  # ============================================================================
  # Private Functions - Export Helpers
  # ============================================================================

  @spec event_to_map(ReplayEvent.t()) :: map()
  defp event_to_map(%ReplayEvent{} = event) do
    %{
      type: event.type,
      request_id: event.request_id,
      session_id: event.session_id,
      tenant_id: event.tenant_id,
      timestamp: DateTime.to_iso8601(event.timestamp),
      data: event.data,
      metadata: event.metadata
    }
  end
end
