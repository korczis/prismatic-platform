defmodule Prismatic.OSINT.Analytics.TelemetryCollector do
  @moduledoc """
  Telemetry collector for OSINT investigation systems.

  Collects and aggregates telemetry from production OSINT systems:
  - OSINT.Core (investigation orchestrator)
  - OSINT.SignalProcessor (signal processing pipeline)
  - SessionContext.MycelialCoordinator (signal propagation)

  Provides real-time metrics for dashboard display and system monitoring.

  ## Telemetry Events Monitored

  Investigation events:
  - `[:prismatic, :osint, :core, :investigation, :initialized]`
  - `[:prismatic, :osint, :core, :investigation, :completed]`
  - `[:prismatic, :osint, :core, :investigation, :failed]`
  - `[:prismatic, :osint, :core, :detection, :completed]`
  - `[:prismatic, :osint, :core, :reasoning, :completed]`

  Signal processing events:
  - `[:prismatic, :osint, :signal_processor, :signal_processing, :completed]`
  - `[:prismatic, :osint, :signal_processor, :blackboard_ingestion, :completed]`
  - `[:prismatic, :osint, :signal_processor, :batch_processing, :completed]`

  Mycelial coordination events:
  - `[:prismatic, :session_context, :mycelial_coordinator, :investigation, :started]`
  - `[:prismatic, :session_context, :mycelial_coordinator, :investigation, :progress]`
  - `[:prismatic, :session_context, :mycelial_coordinator, :investigation, :completed]`
  - `[:prismatic, :session_context, :mycelial_coordinator, :signals, :propagated]`

  ## Usage

      # Start collector
      {:ok, _pid} = TelemetryCollector.start_link()

      # Get current stats
      stats = TelemetryCollector.get_investigation_stats()
      # => %{active_count: 3, avg_duration_ms: 4523, success_rate: 0.95, ...}

      # Get recent investigations
      recent = TelemetryCollector.get_recent_investigations(limit: 20)
      # => [%{session_id: "...", type: :email, status: :completed, ...}, ...]
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.Analytics.MetricsStore

  @typedoc "Telemetry collector state"
  @type state :: %{
          attached: boolean(),
          start_time: DateTime.t()
        }

  ## Public API

  @doc """
  Start the telemetry collector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current investigation statistics.

  Returns aggregated metrics about investigation performance:
  - Active investigation count
  - Average duration
  - Success rate
  - Throughput (investigations per hour)
  - Total investigations count
  """
  @spec get_investigation_stats() :: map()
  def get_investigation_stats do
    MetricsStore.query_investigation_stats()
  end

  @doc """
  Get current signal processing statistics.

  Returns metrics about signal processing performance:
  - Signals processed per minute
  - Average processing latency
  - Batch success rate
  - Total signals processed
  - Blackboard ingestion rate
  """
  @spec get_signal_processing_stats() :: map()
  def get_signal_processing_stats do
    MetricsStore.query_signal_processing_stats()
  end

  @doc """
  Get detection engine statistics.

  Returns metrics about detection performance:
  - Detections per hour
  - High confidence detection count
  - Average confidence score
  - Total detections
  - Detection categories breakdown
  """
  @spec get_detection_stats() :: map()
  def get_detection_stats do
    MetricsStore.query_detection_stats()
  end

  @doc """
  Get recent investigations with details.

  Returns list of recent investigations with:
  - Session ID
  - Investigation type
  - Target identifier
  - Status
  - Duration
  - Signal count
  - Timestamp
  """
  @spec get_recent_investigations(keyword()) :: [map()]
  def get_recent_investigations(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    MetricsStore.query_recent_investigations(limit)
  end

  @doc """
  Get mycelial coordination statistics.

  Returns metrics about signal propagation and coordination:
  - Signals propagated count
  - Average propagation latency
  - Blackboard operations per second
  - Active coordination sessions
  """
  @spec get_coordination_stats() :: map()
  def get_coordination_stats do
    MetricsStore.query_coordination_stats()
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Initialize metrics store
    MetricsStore.init()

    # Attach telemetry handlers
    attach_handlers()

    Logger.info("[OSINT.Analytics.TelemetryCollector] Started and attached to telemetry events")

    {:ok,
     %{
       attached: true,
       start_time: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
     }}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    # Process telemetry event
    handle_telemetry_event(event_name, measurements, metadata)
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Detach telemetry handlers
    if state.attached do
      detach_handlers()
    end

    :ok
  end

  ## Private Functions - Telemetry Handlers

  defp attach_handlers do
    # Investigation lifecycle events
    :telemetry.attach_many(
      "osint-analytics-investigation",
      [
        [:prismatic, :osint, :core, :investigation, :initialized],
        [:prismatic, :osint, :core, :investigation, :completed],
        [:prismatic, :osint, :core, :investigation, :failed],
        [:prismatic, :osint, :core, :detection, :completed],
        [:prismatic, :osint, :core, :reasoning, :completed]
      ],
      &__MODULE__.handle_investigation_event/4,
      %{}
    )

    # Signal processing events
    :telemetry.attach_many(
      "osint-analytics-signal-processing",
      [
        [:prismatic, :osint, :signal_processor, :signal_processing, :completed],
        [:prismatic, :osint, :signal_processor, :blackboard_ingestion, :completed],
        [:prismatic, :osint, :signal_processor, :batch_processing, :completed]
      ],
      &__MODULE__.handle_signal_processing_event/4,
      %{}
    )

    # Mycelial coordination events
    :telemetry.attach_many(
      "osint-analytics-coordination",
      [
        [:prismatic, :session_context, :mycelial_coordinator, :investigation, :started],
        [:prismatic, :session_context, :mycelial_coordinator, :investigation, :progress],
        [:prismatic, :session_context, :mycelial_coordinator, :investigation, :completed],
        [:prismatic, :session_context, :mycelial_coordinator, :signals, :propagated]
      ],
      &__MODULE__.handle_coordination_event/4,
      %{}
    )

    :ok
  end

  defp detach_handlers do
    :telemetry.detach("osint-analytics-investigation")
    :telemetry.detach("osint-analytics-signal-processing")
    :telemetry.detach("osint-analytics-coordination")
    :ok
  end

  ## Event Handlers

  @doc false
  def handle_investigation_event(event_name, measurements, metadata, _config) do
    case event_name do
      [:prismatic, :osint, :core, :investigation, :initialized] ->
        MetricsStore.store_investigation_metric(%{
          event: :initialized,
          session_id: metadata.session_id,
          investigation_type: metadata.investigation_type,
          duration_ms: measurements.duration_ms,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :core, :investigation, :completed] ->
        MetricsStore.store_investigation_metric(%{
          event: :completed,
          session_id: metadata.session_id,
          investigation_type: metadata.investigation_type,
          duration_ms: measurements.duration_ms,
          signal_count: Map.get(measurements, :signal_count, 0),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :core, :investigation, :failed] ->
        MetricsStore.store_investigation_metric(%{
          event: :failed,
          session_id: metadata.session_id,
          investigation_type: metadata.investigation_type,
          duration_ms: measurements.duration_ms,
          error: metadata.error,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :core, :detection, :completed] ->
        MetricsStore.store_detection_metric(%{
          event: :detection_completed,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          signal_count: measurements.signal_count,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :core, :reasoning, :completed] ->
        MetricsStore.store_investigation_metric(%{
          event: :reasoning_completed,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      _ ->
        :ok
    end
  end

  @doc false
  def handle_signal_processing_event(event_name, measurements, metadata, _config) do
    case event_name do
      [:prismatic, :osint, :signal_processor, :signal_processing, :completed] ->
        MetricsStore.store_signal_processing_metric(%{
          event: :signal_processing,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          signal_count: measurements.signal_count,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :signal_processor, :blackboard_ingestion, :completed] ->
        MetricsStore.store_signal_processing_metric(%{
          event: :blackboard_ingestion,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          signal_count: measurements.signal_count,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :osint, :signal_processor, :batch_processing, :completed] ->
        MetricsStore.store_signal_processing_metric(%{
          event: :batch_processing,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          signal_count: measurements.signal_count,
          throughput: measurements.throughput,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      _ ->
        :ok
    end
  end

  @doc false
  def handle_coordination_event(event_name, measurements, metadata, _config) do
    case event_name do
      [:prismatic, :session_context, :mycelial_coordinator, :investigation, :started] ->
        MetricsStore.store_coordination_metric(%{
          event: :investigation_started,
          session_id: metadata.session_id,
          investigation_type: metadata.investigation_type,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :session_context, :mycelial_coordinator, :investigation, :progress] ->
        MetricsStore.store_coordination_metric(%{
          event: :progress_update,
          session_id: metadata.session_id,
          progress_percentage: measurements.progress_percentage,
          phase: metadata.phase,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :session_context, :mycelial_coordinator, :investigation, :completed] ->
        MetricsStore.store_coordination_metric(%{
          event: :investigation_completed,
          session_id: metadata.session_id,
          duration_ms: measurements.duration_ms,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      [:prismatic, :session_context, :mycelial_coordinator, :signals, :propagated] ->
        MetricsStore.store_coordination_metric(%{
          event: :signals_propagated,
          session_id: metadata.session_id,
          signal_count: Map.get(measurements, :count, Map.get(measurements, :signal_count, 1)),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        })

      _ ->
        :ok
    end
  end

  defp handle_telemetry_event(event_name, measurements, metadata) do
    # Fallback handler for events sent via handle_info
    cond do
      match?([:prismatic, :osint, :core | _], event_name) ->
        handle_investigation_event(event_name, measurements, metadata, %{})

      match?([:prismatic, :osint, :signal_processor | _], event_name) ->
        handle_signal_processing_event(event_name, measurements, metadata, %{})

      match?([:prismatic, :session_context, :mycelial_coordinator | _], event_name) ->
        handle_coordination_event(event_name, measurements, metadata, %{})

      true ->
        Logger.debug(
          "[OSINT.Analytics.TelemetryCollector] Unhandled event: #{inspect(event_name)}"
        )
    end
  end
end
