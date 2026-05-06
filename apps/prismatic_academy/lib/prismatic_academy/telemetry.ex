defmodule PrismaticAcademy.Telemetry do
  @moduledoc """
  Academy telemetry and metrics collection.

  Handles telemetry events for Academy operations, integrates with
  platform telemetry infrastructure, and provides metrics for monitoring.
  """

  use GenServer

  @name __MODULE__

  # Client API

  @doc false
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: @name)
  end

  # Server Callbacks

  @doc false
  @spec init(term()) :: {:ok, %{metrics: map()}}
  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    events = [
      [:prismatic_academy, :session, :created],
      [:prismatic_academy, :session, :completed],
      [:prismatic_academy, :progress, :updated],
      [:prismatic_academy, :evidence, :recorded],
      [:prismatic_academy, :case, :started],
      [:prismatic_academy, :case, :completed]
    ]

    :telemetry.attach_many(
      "academy-telemetry-handler",
      events,
      &__MODULE__.handle_event/4,
      %{}
    )

    {:ok, %{metrics: %{}}}
  end

  # Telemetry event handler

  @doc false
  @spec handle_event([atom()], map(), map(), term()) :: :ok | term()
  def handle_event([:prismatic_academy, :session, :created], _measurements, metadata, _config) do
    # Record session creation metrics
    increment_counter([:academy, :sessions, :created])
    record_gauge([:academy, :sessions, :active], get_active_session_count())

    # Log important events
    case_slug = Map.get(metadata, :case_slug, "unknown")
    :logger.info("Academy session created for case: #{case_slug}")
  end

  def handle_event([:prismatic_academy, :session, :completed], measurements, metadata, _config) do
    # Record session completion metrics
    increment_counter([:academy, :sessions, :completed])

    session_duration = Map.get(measurements, :duration, 0)
    record_histogram([:academy, :session, :duration], session_duration)

    completion_score = Map.get(metadata, :completion_score, 0)
    record_gauge([:academy, :completion, :average_score], completion_score)
  end

  def handle_event([:prismatic_academy, :progress, :updated], _measurements, metadata, _config) do
    # Record progress tracking metrics
    increment_counter([:academy, :progress, :updates])

    case_slug = Map.get(metadata, :case_slug, "unknown")
    increment_counter([:academy, :cases, :activity], %{case: case_slug})
  end

  def handle_event([:prismatic_academy, :evidence, :recorded], _measurements, metadata, _config) do
    # Record evidence collection metrics
    increment_counter([:academy, :evidence, :recorded])

    evidence_type = Map.get(metadata, :evidence_type, "unknown")
    increment_counter([:academy, :evidence, :by_type], %{type: evidence_type})

    confidence = Map.get(metadata, :confidence, 0.5)
    record_histogram([:academy, :evidence, :confidence], confidence)
  end

  def handle_event([:prismatic_academy, :case, :started], _measurements, metadata, _config) do
    # Record case start metrics
    case_slug = Map.get(metadata, :case_slug, "unknown")
    increment_counter([:academy, :cases, :started], %{case: case_slug})
  end

  def handle_event([:prismatic_academy, :case, :completed], measurements, metadata, _config) do
    # Record case completion metrics
    case_slug = Map.get(metadata, :case_slug, "unknown")
    increment_counter([:academy, :cases, :completed], %{case: case_slug})

    completion_time = Map.get(measurements, :completion_time, 0)
    record_histogram([:academy, :case, :completion_time], completion_time, %{case: case_slug})
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    # Ignore unknown events
    :ok
  end

  # Private functions

  defp increment_counter(metric_name, tags \\ %{}) do
    # Would integrate with platform telemetry system
    :telemetry.execute(metric_name, %{count: 1}, tags)
  end

  defp record_gauge(metric_name, value, tags \\ %{}) do
    # Would integrate with platform telemetry system
    :telemetry.execute(metric_name, %{value: value}, tags)
  end

  defp record_histogram(metric_name, value, tags \\ %{}) do
    # Would integrate with platform telemetry system
    :telemetry.execute(metric_name, %{value: value}, tags)
  end

  defp get_active_session_count do
    # Mock implementation - would query SessionManager
    23
  end
end
