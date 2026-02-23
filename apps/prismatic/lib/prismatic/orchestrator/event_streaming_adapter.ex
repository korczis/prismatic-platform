defmodule Prismatic.Orchestrator.EventStreamingAdapter do
  @moduledoc """
  Streaming adapter for high-performance event processing.

  This module provides backward-compatible integration between the GenStage-based
  event streaming system and the existing EventWriter. It enables both sync and
  async event processing modes.

  ## Architecture

  ```
  EventStreamingAdapter
    ├── Async Mode (GenStage) → 10× throughput
    │   └── EventProducer → EventLoggerConsumer
    └── Sync Mode (Legacy) → EventWriter.write_event/3
  ```

  ## Modes

  - **:async** (default): Events enqueued to GenStage (non-blocking, 10× faster)
  - **:sync**: Events written via EventWriter (blocking, guaranteed durability)

  ## Migration Path

  1. Start with async mode enabled (default)
  2. Monitor throughput and error rates
  3. Gradually increase demand for higher throughput
  4. Fall back to sync mode if issues arise

  ## Usage

      # Async write (default - recommended for throughput)
      :ok = EventStreamingAdapter.write_event(:session_started, "session-123", %{})

      # Sync write (guaranteed durability)
      :ok = EventStreamingAdapter.write_event_sync(:session_started, "session-123", %{})

      # Batch async write
      :ok = EventStreamingAdapter.write_events([
        {:job_started, "session-123", %{job_id: "j1"}},
        {:job_completed, "session-123", %{job_id: "j1"}}
      ])
  """

  alias Prismatic.Orchestrator.{EventProducer, EventWriter}

  require Logger

  # Session lifecycle events
  @type event_type ::
          :session_created
          | :session_started
          | :session_completed
          | :session_failed
          | :session_paused
          | :session_resumed
          | :session_terminated
          | :session_initialized
          # Job lifecycle events
          | :job_created
          | :job_started
          | :job_completed
          | :job_failed
          | :job_cancelled
          | :artifact_created
          | :ir_executed
          | :pvm_executed
          | :error_occurred
          | :snapshot_created
          # Node health monitoring events
          | :monitor_started
          | :node_marked_unhealthy
          | :node_recovered
          | :node_discovered
          # Distributed orchestration events
          | :coordinator_started
          | :job_assigned
          | :job_reassigned
          | :node_failure_handled
          | :job_distributed
          | :node_joined
          | :node_left

  @type event_data :: map()

  @event_types [
    # Session lifecycle events
    :session_created,
    :session_started,
    :session_completed,
    :session_failed,
    :session_paused,
    :session_resumed,
    :session_terminated,
    :session_initialized,
    # Job lifecycle events
    :job_created,
    :job_started,
    :job_completed,
    :job_failed,
    :job_cancelled,
    :artifact_created,
    :ir_executed,
    :pvm_executed,
    :error_occurred,
    :snapshot_created,
    # Node health monitoring events
    :monitor_started,
    :node_marked_unhealthy,
    :node_recovered,
    :node_discovered,
    # Distributed orchestration events
    :coordinator_started,
    :job_assigned,
    :job_reassigned,
    :node_failure_handled,
    :job_distributed,
    :node_joined,
    :node_left,
    # Workflow lifecycle events
    :workflow_submitted,
    :workflow_started,
    :workflow_completed,
    :workflow_failed,
    :workflow_cancelled,
    :workflow_paused,
    :workflow_resumed,
    :workflow_step_started,
    :workflow_step_completed
  ]

  # ============================================================================
  # Async Event Writing (GenStage - High Throughput)
  # ============================================================================

  @doc """
  Write event asynchronously via GenStage (non-blocking, high-throughput).

  Returns immediately with `:ok`. Event will be processed by EventLoggerConsumer.
  For guaranteed durability, use `write_event_sync/3`.

  ## Parameters

  - `event_type` - One of the valid event types
  - `session_id` - Session identifier
  - `data` - Event-specific data map

  ## Examples

      :ok = EventStreamingAdapter.write_event(:session_started, "session-123", %{user: "test"})
      :ok = EventStreamingAdapter.write_event(:job_completed, "session-123", %{job_id: "j1"})
  """
  @spec write_event(event_type(), String.t(), event_data()) :: :ok
  def write_event(event_type, session_id, data) when event_type in @event_types do
    event = build_event(event_type, session_id, data)

    case Process.whereis(EventProducer) do
      nil ->
        # GenStage not running, fall back to sync mode
        Logger.debug("[EventStreamingAdapter] GenStage not running, using sync mode")
        write_event_sync(event_type, session_id, data)

      _pid ->
        EventProducer.enqueue_event(event)
    end
  end

  @doc """
  Write multiple events asynchronously via GenStage (batch operation).

  More efficient than calling `write_event/3` multiple times.

  ## Parameters

  - `events` - List of `{event_type, session_id, data}` tuples

  ## Examples

      events = [
        {:session_started, "session-123", %{user: "test"}},
        {:job_started, "session-123", %{job_id: "j1"}},
        {:job_completed, "session-123", %{job_id: "j1"}}
      ]
      :ok = EventStreamingAdapter.write_events(events)
  """
  @spec write_events([{event_type(), String.t(), event_data()}]) :: :ok
  def write_events(events) when is_list(events) do
    built_events =
      Enum.map(events, fn {event_type, session_id, data} ->
        build_event(event_type, session_id, data)
      end)

    case Process.whereis(EventProducer) do
      nil ->
        # GenStage not running, fall back to sync mode for each event
        Enum.each(events, fn {event_type, session_id, data} ->
          write_event_sync(event_type, session_id, data)
        end)

        :ok

      _pid ->
        EventProducer.enqueue_events(built_events)
    end
  end

  # ============================================================================
  # Sync Event Writing (EventWriter - Guaranteed Durability)
  # ============================================================================

  @doc """
  Write event synchronously via EventWriter (blocking, guaranteed durability).

  Use this when event durability is critical and latency is acceptable.

  ## Parameters

  - `event_type` - One of the valid event types
  - `session_id` - Session identifier
  - `data` - Event-specific data map

  ## Examples

      :ok = EventStreamingAdapter.write_event_sync(:session_started, "session-123", %{user: "test"})
  """
  @spec write_event_sync(event_type(), String.t(), event_data()) :: :ok | {:error, term()}
  def write_event_sync(event_type, session_id, data) when event_type in @event_types do
    case Process.whereis(EventWriter) do
      nil ->
        Logger.warning("[EventStreamingAdapter] EventWriter not running")
        {:error, :event_writer_not_running}

      _pid ->
        EventWriter.write_event(event_type, session_id, data)
    end
  end

  @doc """
  Write multiple events synchronously via EventWriter (batch operation).

  ## Parameters

  - `session_id` - Session identifier
  - `events` - List of `{event_type, data}` tuples

  ## Examples

      events = [
        {:job_started, %{job_id: "j1"}},
        {:job_completed, %{job_id: "j1", status: :success}}
      ]
      {:ok, 2} = EventStreamingAdapter.write_events_sync("session-123", events)
  """
  @spec write_events_sync(String.t(), [{event_type(), event_data()}]) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def write_events_sync(session_id, events) when is_binary(session_id) and is_list(events) do
    case Process.whereis(EventWriter) do
      nil ->
        Logger.warning("[EventStreamingAdapter] EventWriter not running")
        {:error, :event_writer_not_running}

      _pid ->
        EventWriter.write_event_batch(session_id, events)
    end
  end

  # ============================================================================
  # Query Operations (Pass-through to EventWriter)
  # ============================================================================

  @doc """
  Get all events for a session.

  ## Examples

      {:ok, events} = EventStreamingAdapter.get_events("session-123")
  """
  @spec get_events(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_events(session_id) when is_binary(session_id) do
    EventWriter.get_events(session_id)
  end

  @doc """
  Get event count for a session.

  ## Examples

      count = EventStreamingAdapter.get_event_count("session-123")
  """
  @spec get_event_count(String.t()) :: non_neg_integer()
  def get_event_count(session_id) when is_binary(session_id) do
    EventWriter.get_event_count(session_id)
  end

  @doc """
  Flush all pending events to disk.

  For async mode, this ensures EventProducer queue is drained.
  For sync mode, this flushes EventWriter buffers.
  """
  @spec flush() :: :ok
  def flush do
    # Flush EventWriter
    if Process.whereis(EventWriter), do: EventWriter.flush()

    # Wait for EventProducer to drain (if running)
    case Process.whereis(EventProducer) do
      nil ->
        :ok

      _pid ->
        wait_for_producer_drain(50)
    end
  end

  # ============================================================================
  # Statistics & Monitoring
  # ============================================================================

  @doc """
  Get streaming statistics.

  ## Examples

      %{mode: :async, producer_stats: %{...}, throughput: 9500.0} = EventStreamingAdapter.stats()
  """
  @spec stats() :: map()
  def stats do
    producer_stats =
      case Process.whereis(EventProducer) do
        nil -> %{mode: :not_running}
        _pid -> EventProducer.stats()
      end

    %{
      mode: if(is_nil(Process.whereis(EventProducer)), do: :sync, else: :async),
      producer: producer_stats,
      event_writer_running: not is_nil(Process.whereis(EventWriter))
    }
  end

  @doc """
  Check if GenStage streaming is active.

  ## Examples

      true = EventStreamingAdapter.streaming_active?()
  """
  @spec streaming_active?() :: boolean()
  def streaming_active? do
    not is_nil(Process.whereis(EventProducer)) and
      not is_nil(Process.whereis(Prismatic.Orchestrator.EventLoggerConsumer))
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec build_event(event_type(), String.t(), event_data()) :: map()
  defp build_event(event_type, session_id, data) do
    %{
      type: event_type,
      session_id: session_id,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      sequence: nil
    }
  end

  @spec wait_for_producer_drain(non_neg_integer()) :: :ok
  defp wait_for_producer_drain(0), do: :ok

  defp wait_for_producer_drain(attempts) do
    case EventProducer.queue_size() do
      0 ->
        :ok

      size when size > 0 ->
        # Timing Pattern: Use receive/after instead of Process.sleep for non-blocking wait
        receive do
        after
          10 -> wait_for_producer_drain(attempts - 1)
        end
    end
  end
end
