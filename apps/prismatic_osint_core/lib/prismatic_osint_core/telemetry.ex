# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintCore.Telemetry do
  @moduledoc """
  OSINT Telemetry Infrastructure for comprehensive metrics collection.

  Provides standardized telemetry events for OSINT operations including:
  - Source request/response metrics
  - Circuit breaker state transitions
  - Rate limiting events
  - Investigation orchestration progress
  - Error tracking and alerting

  ## Event Naming Convention

  All events follow the pattern:
  `[:prismatic, :osint, <subsystem>, <event>]`

  Subsystems:
  - `:source` - Individual OSINT source operations
  - `:orchestrator` - Investigation orchestration
  - `:circuit_breaker` - Fault tolerance
  - `:rate_limiter` - Rate limiting

  ## Usage

      # Attach handlers at application start
      PrismaticOsintCore.Telemetry.attach_handlers()

      # Emit custom events
      PrismaticOsintCore.Telemetry.emit_source_request(:eu_sanctions, 150)

  Status: WAVE 2 COMPLETION - ARCHER SUPREME
  """

  require Logger

  # ============================================================================
  # EVENT DEFINITIONS
  # ============================================================================

  @doc """
  List of all telemetry events emitted by the OSINT subsystem.
  """
  def events do
    [
      # Source events
      [:prismatic, :osint, :source, :request, :start],
      [:prismatic, :osint, :source, :request, :stop],
      [:prismatic, :osint, :source, :request, :exception],

      # Orchestrator events
      [:prismatic, :osint, :orchestrator, :run, :start],
      [:prismatic, :osint, :orchestrator, :run, :stop],
      [:prismatic, :osint, :orchestrator, :phase, :transition],
      [:prismatic, :osint, :orchestrator, :agent, :execution],

      # Circuit breaker events
      [:prismatic, :osint, :circuit_breaker, :state_change],
      [:prismatic, :osint, :circuit_breaker, :request_rejected],

      # Rate limiter events
      [:prismatic, :osint, :rate_limiter, :request_allowed],
      [:prismatic, :osint, :rate_limiter, :request_throttled],
      [:prismatic, :osint, :rate_limiter, :window_reset]
    ]
  end

  # ============================================================================
  # HANDLER ATTACHMENT
  # ============================================================================

  @doc """
  Attach all OSINT telemetry handlers.

  Call this in your application startup:

      def start(_type, _args) do
        PrismaticOsintCore.Telemetry.attach_handlers()
        # ...
      end
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    # Detach first to make attach_handlers idempotent.
    # Prevents :already_exists errors on repeated calls or GenServer restarts.
    detach_handlers()

    attach_source_handlers()
    attach_orchestrator_handlers()
    attach_circuit_breaker_handlers()
    attach_rate_limiter_handlers()

    Logger.debug("OSINT telemetry handlers attached")
    :ok
  end

  @doc """
  Detach all OSINT telemetry handlers.

  Safe to call even if handlers are not attached.
  """
  @spec detach_handlers() :: :ok
  def detach_handlers do
    for handler_id <- [
          "prismatic-osint-source",
          "prismatic-osint-orchestrator",
          "prismatic-osint-circuit-breaker",
          "prismatic-osint-rate-limiter"
        ] do
      :telemetry.detach(handler_id)
    end

    :ok
  end

  defp attach_source_handlers do
    :telemetry.attach_many(
      "prismatic-osint-source",
      [
        [:prismatic, :osint, :source, :request, :start],
        [:prismatic, :osint, :source, :request, :stop],
        [:prismatic, :osint, :source, :request, :exception]
      ],
      &__MODULE__.handle_source_event/4,
      nil
    )
  end

  defp attach_orchestrator_handlers do
    :telemetry.attach_many(
      "prismatic-osint-orchestrator",
      [
        [:prismatic, :osint, :orchestrator, :run, :start],
        [:prismatic, :osint, :orchestrator, :run, :stop],
        [:prismatic, :osint, :orchestrator, :phase, :transition],
        [:prismatic, :osint, :orchestrator, :agent, :execution]
      ],
      &__MODULE__.handle_orchestrator_event/4,
      nil
    )
  end

  defp attach_circuit_breaker_handlers do
    :telemetry.attach_many(
      "prismatic-osint-circuit-breaker",
      [
        [:prismatic, :osint, :circuit_breaker, :state_change],
        [:prismatic, :osint, :circuit_breaker, :request_rejected]
      ],
      &__MODULE__.handle_circuit_breaker_event/4,
      nil
    )
  end

  defp attach_rate_limiter_handlers do
    :telemetry.attach_many(
      "prismatic-osint-rate-limiter",
      [
        [:prismatic, :osint, :rate_limiter, :request_allowed],
        [:prismatic, :osint, :rate_limiter, :request_throttled],
        [:prismatic, :osint, :rate_limiter, :window_reset]
      ],
      &__MODULE__.handle_rate_limiter_event/4,
      nil
    )
  end

  # ============================================================================
  # EVENT HANDLERS
  # ============================================================================

  @doc false
  def handle_source_event(
        [:prismatic, :osint, :source, :request, :start],
        measurements,
        metadata,
        _config
      ) do
    Logger.debug("OSINT source request started",
      source: Map.get(metadata, :source_id),
      system_time: Map.get(measurements, :system_time)
    )
  end

  @doc false
  def handle_source_event(
        [:prismatic, :osint, :source, :request, :stop],
        measurements,
        metadata,
        _config
      ) do
    duration_ms =
      System.convert_time_unit(Map.get(measurements, :duration), :native, :millisecond)

    Logger.debug("OSINT source request completed",
      source: Map.get(metadata, :source_id),
      duration_ms: duration_ms,
      result: Map.get(metadata, :result)
    )

    # Track metrics for dashboards
    track_source_metric(Map.get(metadata, :source_id), :request_duration, duration_ms)
    track_source_metric(Map.get(metadata, :source_id), :request_count, 1)

    if Map.get(metadata, :result) == :success do
      track_source_metric(Map.get(metadata, :source_id), :success_count, 1)
    else
      track_source_metric(Map.get(metadata, :source_id), :failure_count, 1)
    end
  end

  @doc false
  def handle_source_event(
        [:prismatic, :osint, :source, :request, :exception],
        measurements,
        metadata,
        _config
      ) do
    duration_ms =
      System.convert_time_unit(Map.get(measurements, :duration), :native, :millisecond)

    Logger.error("OSINT source request failed",
      source: Map.get(metadata, :source_id),
      duration_ms: duration_ms,
      kind: Map.get(metadata, :kind),
      reason: Map.get(metadata, :reason)
    )

    track_source_metric(Map.get(metadata, :source_id), :exception_count, 1)
  end

  @doc false
  def handle_orchestrator_event(
        [:prismatic, :osint, :orchestrator, :run, :start],
        _measurements,
        metadata,
        _config
      ) do
    Logger.info("OSINT investigation run started",
      run_id: Map.get(metadata, :run_id),
      case_id: Map.get(metadata, :case_id),
      identifier: Map.get(metadata, :identifier)
    )
  end

  @doc false
  def handle_orchestrator_event(
        [:prismatic, :osint, :orchestrator, :run, :stop],
        measurements,
        metadata,
        _config
      ) do
    duration_ms =
      System.convert_time_unit(Map.get(measurements, :duration), :native, :millisecond)

    Logger.info("OSINT investigation run completed",
      run_id: Map.get(metadata, :run_id),
      duration_ms: duration_ms,
      status: Map.get(metadata, :status),
      artifacts_count: Map.get(metadata, :artifacts_count)
    )
  end

  @doc false
  def handle_orchestrator_event(
        [:prismatic, :osint, :orchestrator, :phase, :transition],
        _measurements,
        metadata,
        _config
      ) do
    Logger.debug("OSINT orchestrator phase transition",
      run_id: Map.get(metadata, :run_id),
      from_phase: Map.get(metadata, :from_phase),
      to_phase: Map.get(metadata, :to_phase),
      progress: Map.get(metadata, :progress)
    )
  end

  @doc false
  def handle_orchestrator_event(
        [:prismatic, :osint, :orchestrator, :agent, :execution],
        measurements,
        metadata,
        _config
      ) do
    duration_ms =
      System.convert_time_unit(Map.get(measurements, :duration), :native, :millisecond)

    Logger.debug("OSINT agent execution completed",
      run_id: Map.get(metadata, :run_id),
      agent_id: Map.get(metadata, :agent_id),
      duration_ms: duration_ms,
      result_count: Map.get(metadata, :result_count)
    )
  end

  @doc false
  def handle_circuit_breaker_event(
        [:prismatic, :osint, :circuit_breaker, :state_change],
        _measurements,
        metadata,
        _config
      ) do
    Logger.warning("OSINT circuit breaker state change",
      source: Map.get(metadata, :source_id),
      from_state: Map.get(metadata, :from_state),
      to_state: Map.get(metadata, :to_state),
      failure_count: Map.get(metadata, :failure_count)
    )
  end

  @doc false
  def handle_circuit_breaker_event(
        [:prismatic, :osint, :circuit_breaker, :request_rejected],
        _measurements,
        metadata,
        _config
      ) do
    Logger.warning("OSINT request rejected by circuit breaker",
      source: Map.get(metadata, :source_id),
      circuit_state: Map.get(metadata, :circuit_state)
    )
  end

  @doc false
  def handle_rate_limiter_event(
        [:prismatic, :osint, :rate_limiter, :request_allowed],
        _measurements,
        metadata,
        _config
      ) do
    Logger.debug("OSINT rate limiter: request allowed",
      source: Map.get(metadata, :source_id),
      current_count: Map.get(metadata, :current_count),
      limit: Map.get(metadata, :limit)
    )
  end

  @doc false
  def handle_rate_limiter_event(
        [:prismatic, :osint, :rate_limiter, :request_throttled],
        _measurements,
        metadata,
        _config
      ) do
    Logger.warning("OSINT rate limiter: request throttled",
      source: Map.get(metadata, :source_id),
      current_count: Map.get(metadata, :current_count),
      limit: Map.get(metadata, :limit)
    )
  end

  @doc false
  def handle_rate_limiter_event(
        [:prismatic, :osint, :rate_limiter, :window_reset],
        _measurements,
        metadata,
        _config
      ) do
    Logger.debug("OSINT rate limiter: window reset",
      source: Map.get(metadata, :source_id),
      previous_count: Map.get(metadata, :previous_count)
    )
  end

  # ============================================================================
  # EMISSION HELPERS
  # ============================================================================

  @doc """
  Emit a source request start event.

  ## Parameters

  - `source_id` - The OSINT source identifier
  - `metadata` - Additional metadata to include

  ## Examples

      PrismaticOsintCore.Telemetry.emit_source_request_start("eu_sanctions", %{query: "..."})
  """
  @spec emit_source_request_start(String.t(), map()) :: :ok
  def emit_source_request_start(source_id, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :source, :request, :start],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{source_id: source_id})
    )
  end

  @doc """
  Emit a source request stop event.

  ## Parameters

  - `source_id` - The OSINT source identifier
  - `duration_ns` - Duration in native time units
  - `result` - :success or :failure
  - `metadata` - Additional metadata to include
  """
  @spec emit_source_request_stop(String.t(), integer(), atom(), map()) :: :ok
  def emit_source_request_stop(source_id, duration_ns, result, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :source, :request, :stop],
      %{duration: duration_ns},
      Map.merge(metadata, %{source_id: source_id, result: result})
    )
  end

  @doc """
  Emit a source request exception event.
  """
  @spec emit_source_request_exception(String.t(), integer(), atom(), term(), map()) :: :ok
  def emit_source_request_exception(source_id, duration_ns, kind, reason, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :source, :request, :exception],
      %{duration: duration_ns},
      Map.merge(metadata, %{source_id: source_id, kind: kind, reason: reason})
    )
  end

  @doc """
  Emit an orchestrator run start event.
  """
  @spec emit_run_start(String.t(), String.t(), String.t(), map()) :: :ok
  def emit_run_start(run_id, case_id, identifier, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :orchestrator, :run, :start],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{run_id: run_id, case_id: case_id, identifier: identifier})
    )
  end

  @doc """
  Emit an orchestrator run stop event.
  """
  @spec emit_run_stop(String.t(), integer(), atom(), integer(), map()) :: :ok
  def emit_run_stop(run_id, duration_ns, status, artifacts_count, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :orchestrator, :run, :stop],
      %{duration: duration_ns},
      Map.merge(metadata, %{run_id: run_id, status: status, artifacts_count: artifacts_count})
    )
  end

  @doc """
  Emit a phase transition event.
  """
  @spec emit_phase_transition(String.t(), atom(), atom(), float(), map()) :: :ok
  def emit_phase_transition(run_id, from_phase, to_phase, progress, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :orchestrator, :phase, :transition],
      %{},
      Map.merge(metadata, %{
        run_id: run_id,
        from_phase: from_phase,
        to_phase: to_phase,
        progress: progress
      })
    )
  end

  @doc """
  Emit a circuit breaker state change event.
  """
  @spec emit_circuit_breaker_state_change(String.t(), atom(), atom(), integer(), map()) :: :ok
  def emit_circuit_breaker_state_change(
        source_id,
        from_state,
        to_state,
        failure_count,
        metadata \\ %{}
      ) do
    :telemetry.execute(
      [:prismatic, :osint, :circuit_breaker, :state_change],
      %{},
      Map.merge(metadata, %{
        source_id: source_id,
        from_state: from_state,
        to_state: to_state,
        failure_count: failure_count
      })
    )
  end

  @doc """
  Emit a rate limiter throttle event.
  """
  @spec emit_rate_limit_throttled(String.t(), integer(), integer(), map()) :: :ok
  def emit_rate_limit_throttled(source_id, current_count, limit, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :rate_limiter, :request_throttled],
      %{},
      Map.merge(metadata, %{source_id: source_id, current_count: current_count, limit: limit})
    )
  end

  # ============================================================================
  # METRICS TRACKING (for dashboards)
  # ============================================================================

  # ETS table for tracking metrics
  @metrics_table :osint_telemetry_metrics

  @doc """
  Initialize the metrics tracking table.
  """
  @spec init_metrics() :: :ok
  def init_metrics do
    case :ets.whereis(@metrics_table) do
      :undefined ->
        try do
          :ets.new(@metrics_table, [:named_table, :public, :set, write_concurrency: true])
        rescue
          # Handle TOCTOU race: another process created the table between
          # whereis and new. This is safe -- the table exists.
          ArgumentError -> :ok
        end

      _ref ->
        :ok
    end

    :ok
  end

  @doc """
  Get current metrics for a source.
  """
  @spec get_source_metrics(String.t()) :: map()
  def get_source_metrics(source_id) do
    case :ets.lookup(@metrics_table, {:source, source_id}) do
      [{_, metrics}] ->
        metrics

      [] ->
        %{
          request_count: 0,
          success_count: 0,
          failure_count: 0,
          exception_count: 0,
          total_duration_ms: 0
        }
    end
  rescue
    ArgumentError ->
      %{
        request_count: 0,
        success_count: 0,
        failure_count: 0,
        exception_count: 0,
        total_duration_ms: 0
      }
  end

  @doc """
  Get metrics for all sources.
  """
  @spec get_all_source_metrics() :: map()
  def get_all_source_metrics do
    @metrics_table
    |> :ets.tab2list()
    |> Enum.filter(fn {{type, _}, _} -> type == :source end)
    |> Enum.map(fn {{:source, source_id}, metrics} -> {source_id, metrics} end)
    |> Map.new()
  rescue
    ArgumentError -> %{}
  end

  defp track_source_metric(source_id, metric, value) do
    key = {:source, source_id}

    try do
      current = get_source_metrics(source_id)
      updated = Map.update(current, metric, value, &(&1 + value))
      :ets.insert(@metrics_table, {key, updated})
    rescue
      _ in [ArgumentError, ErlangError] -> :ok
    end
  end
end
