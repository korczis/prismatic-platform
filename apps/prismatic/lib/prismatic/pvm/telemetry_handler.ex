defmodule Prismatic.PVM.TelemetryHandler do
  @moduledoc """
  Telemetry event handler for PVM execution pipeline.

  This module attaches to all PVM telemetry events and provides:

  - **Logging**: Structured logging of all pipeline events
  - **Metrics Aggregation**: Real-time metrics collection and aggregation
  - **Performance Monitoring**: Threshold-based alerting for performance degradation
  - **Event Correlation**: Cross-phase event correlation for debugging

  ## Telemetry Events Handled

  ### IR Events
  - `[:prismatic, :ir, :normalize, :start]`
  - `[:prismatic, :ir, :normalize, :stop]`
  - `[:prismatic, :ir, :validate, :start]`
  - `[:prismatic, :ir, :validate, :stop]`

  ### Compiler Events
  - `[:prismatic, :pvm, :compile, :start]`
  - `[:prismatic, :pvm, :compile, :stop]`
  - `[:prismatic, :pvm, :compile, :exception]`

  ### Engine Events
  - `[:prismatic, :pvm, :step, :start]`
  - `[:prismatic, :pvm, :step, :stop]`
  - `[:prismatic, :pvm, :error]`
  - `[:prismatic, :pvm, :halt]`
  - `[:prismatic, :pvm, :resume]`
  - `[:prismatic, :pvm, :complete]`

  ### Advanced Telemetry Events
  - `[:prismatic, :pvm, :telemetry, :trace_start]`
  - `[:prismatic, :pvm, :telemetry, :trace_stop]`
  - `[:prismatic, :pvm, :telemetry, :memory_snapshot]`
  - `[:prismatic, :pvm, :telemetry, :register_access]`
  - `[:prismatic, :pvm, :telemetry, :pipeline_start]`
  - `[:prismatic, :pvm, :telemetry, :pipeline_complete]`

  ## Usage

      # Attach handlers on application startup
      Prismatic.PVM.TelemetryHandler.attach()

      # Check if handlers are attached
      Prismatic.PVM.TelemetryHandler.attached?()

      # Detach handlers (for testing)
      Prismatic.PVM.TelemetryHandler.detach()

  ## Performance Thresholds

  | Metric | Warning | Critical |
  |--------|---------|----------|
  | `normalize_duration_ms` | >100ms | >500ms |
  | `validate_duration_ms` | >50ms | >200ms |
  | `compile_duration_ms` | >100ms | >500ms |
  | `step_duration_ms` | >1000ms | >5000ms |
  | `memory_bytes` | >100MB | >500MB |

  """

  require Logger

  # Performance thresholds
  @normalize_warning_ms 100
  @normalize_critical_ms 500
  @validate_warning_ms 50
  @validate_critical_ms 200
  @compile_warning_ms 100
  @compile_critical_ms 500
  @step_warning_ms 1000
  @step_critical_ms 5000
  @memory_warning_bytes 100 * 1024 * 1024
  @memory_critical_bytes 500 * 1024 * 1024

  # Handler ID prefix
  @handler_prefix "prismatic-pvm-telemetry"

  @doc """
  Attach all telemetry handlers.

  Must be called during application startup to enable telemetry handling.

  ## Examples

      :ok = Prismatic.PVM.TelemetryHandler.attach()

  """
  @spec attach() :: :ok
  def attach do
    handlers = [
      # IR Handlers
      {[:prismatic, :ir, :normalize, :start], &handle_ir_normalize_start/4},
      {[:prismatic, :ir, :normalize, :stop], &handle_ir_normalize_stop/4},
      {[:prismatic, :ir, :validate, :start], &handle_ir_validate_start/4},
      {[:prismatic, :ir, :validate, :stop], &handle_ir_validate_stop/4},
      # Compiler Handlers
      {[:prismatic, :pvm, :compile, :start], &handle_compile_start/4},
      {[:prismatic, :pvm, :compile, :stop], &handle_compile_stop/4},
      {[:prismatic, :pvm, :compile, :exception], &handle_compile_exception/4},
      # Engine Handlers
      {[:prismatic, :pvm, :step, :start], &handle_step_start/4},
      {[:prismatic, :pvm, :step, :stop], &handle_step_stop/4},
      {[:prismatic, :pvm, :error], &handle_error/4},
      {[:prismatic, :pvm, :halt], &handle_halt/4},
      {[:prismatic, :pvm, :resume], &handle_resume/4},
      {[:prismatic, :pvm, :complete], &handle_complete/4},
      # Advanced Telemetry Handlers
      {[:prismatic, :pvm, :telemetry, :trace_start], &handle_trace_start/4},
      {[:prismatic, :pvm, :telemetry, :trace_stop], &handle_trace_stop/4},
      {[:prismatic, :pvm, :telemetry, :memory_snapshot], &handle_memory_snapshot/4},
      {[:prismatic, :pvm, :telemetry, :register_access], &handle_register_access/4},
      {[:prismatic, :pvm, :telemetry, :pipeline_start], &handle_pipeline_start/4},
      {[:prismatic, :pvm, :telemetry, :pipeline_complete], &handle_pipeline_complete/4}
    ]

    Enum.each(handlers, fn {event, handler} ->
      handler_id = handler_id(event)

      # Detach existing handler if present
      :telemetry.detach(handler_id)

      # Attach new handler
      :telemetry.attach(handler_id, event, handler, %{})
    end)

    Logger.info("PVM telemetry handlers attached")
    :ok
  end

  @doc """
  Detach all telemetry handlers.

  ## Examples

      :ok = Prismatic.PVM.TelemetryHandler.detach()

  """
  @spec detach() :: :ok
  def detach do
    events = [
      [:prismatic, :ir, :normalize, :start],
      [:prismatic, :ir, :normalize, :stop],
      [:prismatic, :ir, :validate, :start],
      [:prismatic, :ir, :validate, :stop],
      [:prismatic, :pvm, :compile, :start],
      [:prismatic, :pvm, :compile, :stop],
      [:prismatic, :pvm, :compile, :exception],
      [:prismatic, :pvm, :step, :start],
      [:prismatic, :pvm, :step, :stop],
      [:prismatic, :pvm, :error],
      [:prismatic, :pvm, :halt],
      [:prismatic, :pvm, :resume],
      [:prismatic, :pvm, :complete],
      [:prismatic, :pvm, :telemetry, :trace_start],
      [:prismatic, :pvm, :telemetry, :trace_stop],
      [:prismatic, :pvm, :telemetry, :memory_snapshot],
      [:prismatic, :pvm, :telemetry, :register_access],
      [:prismatic, :pvm, :telemetry, :pipeline_start],
      [:prismatic, :pvm, :telemetry, :pipeline_complete]
    ]

    Enum.each(events, fn event ->
      :telemetry.detach(handler_id(event))
    end)

    Logger.info("PVM telemetry handlers detached")
    :ok
  end

  @doc """
  Check if handlers are attached.

  ## Examples

      true = Prismatic.PVM.TelemetryHandler.attached?()

  """
  @spec attached?() :: boolean()
  def attached? do
    handlers = :telemetry.list_handlers([:prismatic, :pvm])

    Enum.any?(handlers, fn %{id: id} ->
      String.starts_with?(to_string(id), @handler_prefix)
    end)
  end

  # IR Handlers

  @doc false
  def handle_ir_normalize_start(_event, _measurements, metadata, _config) do
    Logger.debug("IR normalize started", ir_type: Map.get(metadata, :ir_type))
  end

  @doc false
  def handle_ir_normalize_stop(_event, measurements, metadata, _config) do
    duration = Map.get(measurements, :duration, 0)

    level =
      cond do
        duration > @normalize_critical_ms -> :warning
        duration > @normalize_warning_ms -> :info
        true -> :debug
      end

    Logger.log(level, "IR normalize completed",
      duration_ms: duration,
      ir_type: Map.get(metadata, :ir_type),
      status: Map.get(metadata, :status)
    )

    if duration > @normalize_critical_ms do
      Logger.warning("IR normalize exceeded critical threshold",
        duration_ms: duration,
        threshold_ms: @normalize_critical_ms
      )
    end
  end

  @doc false
  def handle_ir_validate_start(_event, _measurements, _metadata, _config) do
    Logger.debug("IR validate started")
  end

  @doc false
  def handle_ir_validate_stop(_event, measurements, metadata, _config) do
    duration = Map.get(measurements, :duration, 0)

    level =
      cond do
        duration > @validate_critical_ms -> :warning
        duration > @validate_warning_ms -> :info
        true -> :debug
      end

    Logger.log(level, "IR validate completed",
      duration_ms: duration,
      status: Map.get(metadata, :status),
      error_count: Map.get(metadata, :error_count)
    )
  end

  # Compiler Handlers

  @doc false
  def handle_compile_start(_event, _measurements, metadata, _config) do
    Logger.debug("PVM compile started",
      case_id: Map.get(metadata, :case_id),
      session_id: Map.get(metadata, :session_id),
      task_count: Map.get(metadata, :task_count)
    )
  end

  @doc false
  def handle_compile_stop(_event, measurements, metadata, _config) do
    duration = convert_duration(Map.get(measurements, :duration))

    level =
      cond do
        duration > @compile_critical_ms -> :warning
        duration > @compile_warning_ms -> :info
        true -> :debug
      end

    Logger.log(level, "PVM compile completed",
      duration_ms: duration,
      case_id: Map.get(metadata, :case_id),
      session_id: Map.get(metadata, :session_id),
      success: Map.get(metadata, :success)
    )

    if duration > @compile_critical_ms do
      Logger.warning("PVM compile exceeded critical threshold",
        duration_ms: duration,
        threshold_ms: @compile_critical_ms
      )
    end
  end

  @doc false
  def handle_compile_exception(_event, measurements, metadata, _config) do
    duration = convert_duration(Map.get(measurements, :duration))

    Logger.error("PVM compile exception",
      duration_ms: duration,
      error: Map.get(metadata, :error),
      case_id: Map.get(metadata, :case_id)
    )
  end

  # Engine Handlers

  @doc false
  def handle_step_start(_event, _measurements, metadata, _config) do
    Logger.debug("PVM step started",
      step: Map.get(metadata, :step),
      instruction: Map.get(metadata, :instruction),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_step_stop(_event, measurements, metadata, _config) do
    duration = Map.get(measurements, :duration_ms, 0)

    level =
      cond do
        duration > @step_critical_ms -> :warning
        duration > @step_warning_ms -> :info
        true -> :debug
      end

    Logger.log(level, "PVM step completed",
      step: Map.get(measurements, :step),
      duration_ms: duration,
      instruction: Map.get(metadata, :instruction),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_error(_event, measurements, metadata, _config) do
    Logger.error("PVM execution error",
      step: Map.get(measurements, :step),
      duration_ms: Map.get(measurements, :duration_ms),
      reason: Map.get(metadata, :reason),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_halt(_event, measurements, metadata, _config) do
    Logger.info("PVM execution halted",
      step: Map.get(measurements, :step),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_resume(_event, measurements, metadata, _config) do
    Logger.info("PVM execution resumed",
      step: Map.get(measurements, :step),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_complete(_event, measurements, metadata, _config) do
    Logger.info("PVM execution completed",
      total_steps: Map.get(measurements, :total_steps),
      duration_ms: Map.get(measurements, :duration_ms),
      session_id: Map.get(metadata, :session_id)
    )
  end

  # Advanced Telemetry Handlers

  @doc false
  def handle_trace_start(_event, _measurements, metadata, _config) do
    Logger.debug("Execution trace started",
      trace_id: Map.get(metadata, :trace_id),
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_trace_stop(_event, measurements, metadata, _config) do
    Logger.info("Execution trace completed",
      trace_id: Map.get(metadata, :trace_id),
      session_id: Map.get(metadata, :session_id),
      duration_ms: Map.get(measurements, :duration_ms)
    )
  end

  @doc false
  def handle_memory_snapshot(_event, measurements, metadata, _config) do
    total_memory = Map.get(measurements, :total_memory, 0)

    level =
      cond do
        total_memory > @memory_critical_bytes -> :warning
        total_memory > @memory_warning_bytes -> :info
        true -> :debug
      end

    Logger.log(level, "Memory snapshot recorded",
      session_id: Map.get(metadata, :session_id),
      step: Map.get(metadata, :step),
      heap_size: Map.get(measurements, :heap_size),
      total_memory: Map.get(measurements, :total_memory),
      reductions: Map.get(measurements, :reductions)
    )

    if total_memory > @memory_critical_bytes do
      Logger.warning("Memory usage exceeded critical threshold",
        total_memory_bytes: total_memory,
        threshold_bytes: @memory_critical_bytes,
        session_id: Map.get(metadata, :session_id)
      )
    end
  end

  @doc false
  def handle_register_access(_event, measurements, metadata, _config) do
    Logger.debug("Register access",
      session_id: Map.get(metadata, :session_id),
      step: Map.get(metadata, :step),
      register: Map.get(metadata, :register),
      operation: Map.get(metadata, :operation),
      value_size: Map.get(measurements, :value_size)
    )
  end

  @doc false
  def handle_pipeline_start(_event, _measurements, metadata, _config) do
    Logger.info("PVM pipeline started",
      session_id: Map.get(metadata, :session_id)
    )
  end

  @doc false
  def handle_pipeline_complete(_event, measurements, metadata, _config) do
    Logger.info("PVM pipeline completed",
      session_id: Map.get(metadata, :session_id),
      total_duration_ms: Map.get(measurements, :total_duration_ms),
      step_count: Map.get(measurements, :step_count),
      status: Map.get(metadata, :status)
    )
  end

  # Helpers

  @spec handler_id(list(atom())) :: String.t()
  defp handler_id(event) do
    event_name = Enum.join(event, "-")
    "#{@handler_prefix}-#{event_name}"
  end

  @spec convert_duration(non_neg_integer()) :: non_neg_integer()
  defp convert_duration(duration) when is_integer(duration) do
    # Convert from native time units to milliseconds
    System.convert_time_unit(duration, :native, :millisecond)
  end

  defp convert_duration(_), do: 0
end
