defmodule PrismaticTracking.Telemetry do
  @moduledoc """
  Telemetry supervisor for the Passive Tracking Detection System.

  Manages telemetry event handlers and metrics collection for tracking
  analysis operations.

  ## Events

  The following telemetry events are emitted:

  - `[:prismatic, :tracking, :session, :started]` - New session started
  - `[:prismatic, :tracking, :session, :completed]` - Session completed
  - `[:prismatic, :tracking, :fingerprint, :collected]` - Fingerprint collected
  - `[:prismatic, :tracking, :trackers, :detected]` - Trackers detected
  - `[:prismatic, :tracking, :privacy, :assessed]` - Privacy assessed
  - `[:prismatic, :tracking, :osint_risk, :calculated]` - OSINT risk calculated
  """

  use Supervisor
  require Logger

  @handler_id "prismatic-tracking-handler"
  @metrics_table :prismatic_tracking_telemetry_metrics
  @throughput_window_seconds 60

  @tracked_events [
    [:prismatic, :tracking, :session, :started],
    [:prismatic, :tracking, :session, :completed],
    [:prismatic, :tracking, :fingerprint, :collected],
    [:prismatic, :tracking, :trackers, :detected],
    [:prismatic, :tracking, :privacy, :assessed],
    [:prismatic, :tracking, :osint_risk, :calculated],
    [:prismatic, :tracking, :detection_engine, :session_started],
    [:prismatic, :tracking, :detection_engine, :session_stopped],
    [:prismatic, :tracking, :detection_engine, :trackers_detected],
    [:prismatic, :tracking, :detection_engine, :comprehensive_analysis_completed]
  ]

  @internal_events [
    [:prismatic, :tracking, :handler, :error],
    [:prismatic, :tracking, :handler, :recovered]
  ]

  @doc """
  Start the telemetry supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    ensure_metrics_table()
    :ets.insert_new(@metrics_table, {:start_time, System.monotonic_time(:second)})

    children = [
      # Telemetry handler registration will be added here
    ]

    attach_handlers()

    Supervisor.init(children, strategy: :one_for_one)
  end

  defp ensure_metrics_table do
    if :ets.whereis(@metrics_table) == :undefined do
      :ets.new(@metrics_table, [:named_table, :public, :set])
    end
  end

  @doc "List of the tracking events this module records metrics for."
  def tracked_events, do: @tracked_events

  @doc "List of internal handler-lifecycle events (not counted as tracking metrics)."
  def internal_events, do: @internal_events

  @doc "The `:telemetry` handler id used by this module."
  def handler_id, do: @handler_id

  @doc "The ETS table name backing the in-memory metrics store."
  def metrics_table, do: @metrics_table

  @doc """
  Attach telemetry event handlers.
  """
  def attach_handlers do
    # Detach existing handler first to avoid duplicate attachment errors on restart
    _ = :telemetry.detach(@handler_id)

    # Use function capture - telemetry 1.3.0 requires actual function, not MFA tuple
    :telemetry.attach_many(
      @handler_id,
      @tracked_events ++ @internal_events,
      &__MODULE__.handle_event/4,
      nil
    )

    Logger.debug("[PrismaticTracking.Telemetry] Event handlers attached")
    :ok
  end

  @doc """
  Detach all telemetry handlers.
  """
  def detach_handlers do
    :telemetry.detach(@handler_id)
  end

  @doc "Whether the telemetry handler is currently attached."
  def handler_healthy? do
    ensure_metrics_table()

    case :telemetry.list_handlers([:prismatic, :tracking, :session, :started]) do
      handlers when is_list(handlers) -> Enum.any?(handlers, &(&1.id == @handler_id))
    end
  end

  @doc """
  Reattaches the handler if it isn't currently healthy.

  Returns `:ok` if already healthy, or `{:recovered, :reattached}` if it had
  to be reattached.
  """
  def recover_handler do
    if handler_healthy?() do
      :ok
    else
      attach_handlers()
      :telemetry.execute([:prismatic, :tracking, :handler, :recovered], %{count: 1}, %{})
      {:recovered, :reattached}
    end
  end

  @doc """
  Emits one of the tracked telemetry events.

  Returns `{:error, :unknown_event}` for any event not in `tracked_events/0`.
  """
  def emit(event, measurements \\ %{}, metadata \\ %{})

  def emit(event, measurements, metadata) when is_list(event) do
    if event in @tracked_events do
      :telemetry.execute(event, measurements, metadata)
      :ok
    else
      {:error, :unknown_event}
    end
  end

  @doc """
  Handle telemetry events, recording metrics for tracked events.

  Never raises: any unexpected error while recording metrics is caught and
  counted separately so a misbehaving measurement/metadata payload cannot
  bring down the telemetry handler.
  """
  def handle_event(event, measurements, metadata, _config) do
    ensure_metrics_table()

    try do
      cond do
        event in @tracked_events -> record_event(event, measurements, metadata)
        event in @internal_events -> :ok
        true -> :ok
      end
    rescue
      # ZERO:BARE_RESCUE_OK - a misbehaving measurement/metadata payload
      # from any handler must not crash the telemetry dispatch pipeline,
      # per the moduledoc above; must catch any exception type.
      error ->
        Logger.warning(
          "[PrismaticTracking.Telemetry] Error handling event #{inspect(event)}: #{Exception.message(error)}"
        )

        :ets.update_counter(@metrics_table, :handler_errors, {2, 1}, {:handler_errors, 0})
    end

    :ok
  end

  defp record_event(event, measurements, metadata) do
    key = Enum.join(event, ".")

    :ets.update_counter(@metrics_table, {:event_count, key}, {2, 1}, {{:event_count, key}, 0})

    record_timing(key, measurements)
    record_session(key, metadata)
  end

  defp record_timing(key, measurements) do
    duration =
      Enum.find_value([:duration, :duration_ms, :latency], fn field ->
        case Map.get(measurements, field) do
          value when is_number(value) -> value
          _ -> nil
        end
      end)

    if duration do
      timing_key = {:timing, key}

      new_stats =
        case :ets.lookup(@metrics_table, timing_key) do
          [{^timing_key, %{count: count, min_ms: min_ms, max_ms: max_ms, sum_ms: sum_ms}}] ->
            %{
              count: count + 1,
              min_ms: min(min_ms, duration),
              max_ms: max(max_ms, duration),
              sum_ms: sum_ms + duration,
              last_ms: duration
            }

          [] ->
            %{count: 1, min_ms: duration, max_ms: duration, sum_ms: duration, last_ms: duration}
        end

      :ets.insert(@metrics_table, {timing_key, new_stats})
    end
  end

  defp record_session(key, metadata) do
    case metadata do
      %{session_id: session_id} when is_binary(session_id) ->
        session_key = {:session, session_id}
        :ets.update_counter(@metrics_table, session_key, {2, 1}, {session_key, 0})

        detail_key = {:session_detail, session_id}
        timestamp = System.system_time(:millisecond)

        existing =
          case :ets.lookup(@metrics_table, detail_key) do
            [{^detail_key, events}] -> events
            [] -> []
          end

        :ets.insert(@metrics_table, {detail_key, [{key, timestamp} | existing]})

      _ ->
        :ok
    end
  end

  @doc """
  Returns the current accumulated metrics.
  """
  def get_metrics do
    ensure_metrics_table()

    event_counts =
      for {{:event_count, key}, count} <- :ets.tab2list(@metrics_table), into: %{} do
        {key, count}
      end

    timing_stats =
      for {{:timing, key}, %{count: count, min_ms: min_ms, max_ms: max_ms, sum_ms: sum_ms, last_ms: last_ms}} <-
            :ets.tab2list(@metrics_table),
          into: %{} do
        {key, %{count: count, min_ms: min_ms, max_ms: max_ms, avg_ms: sum_ms / count, last_ms: last_ms}}
      end

    session_events =
      for {{:session, session_id}, count} <- :ets.tab2list(@metrics_table), into: %{} do
        {session_id, count}
      end

    total_events = event_counts |> Map.values() |> Enum.sum()

    handler_errors =
      case :ets.lookup(@metrics_table, :handler_errors) do
        [{:handler_errors, count}] -> count
        [] -> 0
      end

    start_time =
      case :ets.lookup(@metrics_table, :start_time) do
        [{:start_time, t}] -> t
        [] -> System.monotonic_time(:second)
      end

    {:ok,
     %{
       event_counts: event_counts,
       timing_stats: timing_stats,
       session_events: session_events,
       collected_at: DateTime.utc_now(),
       handler_healthy: handler_healthy?(),
       handler_errors: handler_errors,
       uptime_seconds: max(System.monotonic_time(:second) - start_time, 0),
       throughput: %{
         total_events: total_events,
         events_per_second: total_events / @throughput_window_seconds * 1.0,
         events_per_minute: total_events * 1.0,
         window_seconds: @throughput_window_seconds
       }
     }}
  end

  @doc """
  Returns the recorded events for a given session, most-recent-first.
  """
  def get_session_details(session_id) do
    ensure_metrics_table()

    case :ets.lookup(@metrics_table, {:session_detail, session_id}) do
      [{{:session_detail, ^session_id}, events}] -> {:ok, events}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Clears all accumulated metrics (event counts, timing stats, session data).

  Preserves the handler start time so uptime tracking is unaffected.
  """
  def reset_metrics do
    ensure_metrics_table()

    :ets.tab2list(@metrics_table)
    |> Enum.each(fn
      {:start_time, _} -> :ok
      {key, _} -> :ets.delete(@metrics_table, key)
    end)

    :ok
  end
end
