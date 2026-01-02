defmodule Darwinization.Telemetry do
  @moduledoc """
  Telemetry integration for Darwinization system.

  Emits structured events for observability, monitoring, and debugging:
  - Lineage selection decisions and performance
  - Outcome recording and fitness updates
  - Evolution events (derivation, promotion)
  - Safety fallbacks and error conditions

  ## Event Structure

  All events follow the pattern `[:darwinization, :component, :action]`:

  - `[:darwinization, :selection, :start]` - Lineage selection initiated
  - `[:darwinization, :selection, :stop]` - Lineage selection completed
  - `[:darwinization, :selection, :fallback]` - Fallback to default lineage
  - `[:darwinization, :outcome, :recorded]` - Fitness sample recorded
  - `[:darwinization, :fitness, :updated]` - Fitness stats updated
  - `[:darwinization, :evolution, :derived]` - New lineage derived
  - `[:darwinization, :evolution, :promoted]` - Lineage promoted to active

  ## Event Metadata

  Events include contextual metadata:

  ```elixir
  # Selection events
  %{
    task_type: "email_investigation",
    lineage_id: "lin_abc123",
    fitness_score: 0.87,
    selection_duration_ms: 12.5,
    candidate_count: 5,
    fallback_reason: nil | "no_active_lineages" | "engine_failure"
  }

  # Outcome events
  %{
    lineage_id: "lin_abc123",
    task_type: "email_investigation",
    success?: true,
    latency_ms: 1250.0,
    cost_units: 850,
    ir_lint_errors: 0,
    fitness_delta: 0.02  # Change in fitness score
  }

  # Evolution events
  %{
    parent_lineage_id: "lin_abc123",
    child_lineage_id: "lin_def456",
    derivation_reason: "performance_optimization",
    initial_fitness_estimate: 0.75
  }
  ```

  ## Integration

  Attach event handlers in application startup:

  ```elixir
  # In application.ex
  :ok = Darwinization.Telemetry.attach_default_handlers()
  ```

  Or attach custom handlers:

  ```elixir
  :telemetry.attach(
    "my-darwin-selection-handler",
    [:darwinization, :selection, :stop],
    &MyModule.handle_selection_event/4,
    %{}
  )
  ```
  """

  require Logger

  @doc """
  Attaches default telemetry event handlers.

  Default handlers log events at appropriate levels and emit metrics.
  """
  @spec attach_default_handlers() :: :ok
  def attach_default_handlers do
    # Selection events
    :telemetry.attach(
      "darwinization-selection-logger",
      [:darwinization, :selection, :stop],
      &__MODULE__.handle_selection_event/4,
      %{}
    )

    :telemetry.attach(
      "darwinization-selection-fallback-logger",
      [:darwinization, :selection, :fallback],
      &__MODULE__.handle_fallback_event/4,
      %{}
    )

    # Outcome recording events
    :telemetry.attach(
      "darwinization-outcome-logger",
      [:darwinization, :outcome, :recorded],
      &__MODULE__.handle_outcome_event/4,
      %{}
    )

    # Fitness update events
    :telemetry.attach(
      "darwinization-fitness-logger",
      [:darwinization, :fitness, :updated],
      &__MODULE__.handle_fitness_event/4,
      %{}
    )

    # Evolution events
    :telemetry.attach(
      "darwinization-evolution-logger",
      [:darwinization, :evolution, :derived],
      &__MODULE__.handle_evolution_event/4,
      %{}
    )

    :telemetry.attach(
      "darwinization-promotion-logger",
      [:darwinization, :evolution, :promoted],
      &__MODULE__.handle_promotion_event/4,
      %{}
    )

    :ok
  end

  @doc """
  Detaches all default telemetry handlers.
  """
  @spec detach_default_handlers() :: :ok
  def detach_default_handlers do
    handler_ids = [
      "darwinization-selection-logger",
      "darwinization-selection-fallback-logger",
      "darwinization-outcome-logger",
      "darwinization-fitness-logger",
      "darwinization-evolution-logger",
      "darwinization-promotion-logger"
    ]

    Enum.each(handler_ids, &:telemetry.detach/1)
    :ok
  end

  @doc """
  Emits lineage selection start event.
  """
  @spec emit_selection_start(String.t(), map()) :: :ok
  @doc """
  Emits selection start given task type.

    iex> Darwinization.Telemetry.emit_selection_start(arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_selection_start(arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_selection_start(arg_3, arg_3)
    result
  """
  def emit_selection_start(task_type, metadata \\ %{}) do
    :telemetry.execute(
      [:darwinization, :selection, :start],
      %{timestamp: System.monotonic_time()},
      Map.merge(%{task_type: task_type}, metadata)
    )
  end

  @doc """
  Emits lineage selection completion event.
  """
  @spec emit_selection_stop(String.t(), String.t(), float(), map()) :: :ok
  @doc """
  Emits selection stop given task type and given lineage id and given duration ms.

    iex> Darwinization.Telemetry.emit_selection_stop(arg_1, "id_1", arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_selection_stop(arg_2, "id_2", arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_selection_stop(arg_3, "id_3", arg_3, arg_3)
    result
  """
  def emit_selection_stop(task_type, lineage_id, duration_ms, metadata \\ %{}) do
    :telemetry.execute(
      [:darwinization, :selection, :stop],
      %{duration_ms: duration_ms, timestamp: System.monotonic_time()},
      Map.merge(%{
        task_type: task_type,
        lineage_id: lineage_id
      }, metadata)
    )
  end

  @doc """
  Emits lineage selection fallback event.
  """
  @spec emit_selection_fallback(String.t(), atom(), map()) :: :ok
  @doc """
  Emits selection fallback given task type and given reason.

    iex> Darwinization.Telemetry.emit_selection_fallback(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_selection_fallback(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_selection_fallback(arg_3, arg_3, arg_3)
    result
  """
  def emit_selection_fallback(task_type, reason, metadata \\ %{}) do
    :telemetry.execute(
      [:darwinization, :selection, :fallback],
      %{timestamp: System.monotonic_time()},
      Map.merge(%{
        task_type: task_type,
        fallback_reason: reason
      }, metadata)
    )
  end

  @doc """
  Emits outcome recording event.
  """
  @spec emit_outcome_recorded(Darwinization.FitnessSample.t(), float()) :: :ok
  @doc """
  Emits outcome recorded given sample.

    iex> Darwinization.Telemetry.emit_outcome_recorded(arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_outcome_recorded(arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_outcome_recorded(arg_3, arg_3)
    result
  """
  def emit_outcome_recorded(sample, fitness_delta \\ 0.0) do
    :telemetry.execute(
      [:darwinization, :outcome, :recorded],
      %{
        latency_ms: sample.latency_ms || 0.0,
        cost_units: sample.cost_units || 0,
        timestamp: System.monotonic_time()
      },
      %{
        lineage_id: sample.lineage_id,
        task_type: sample.task_type,
        success?: sample.success?,
        ir_lint_errors: sample.ir_lint_errors,
        ir_lint_warnings: sample.ir_lint_warnings,
        fitness_delta: fitness_delta
      }
    )
  end

  @doc """
  Emits fitness stats update event.
  """
  @spec emit_fitness_updated(String.t(), String.t(), float(), float()) :: :ok
  @doc """
  Emits fitness updated given lineage id and given task type and given old score and given new score.

    iex> Darwinization.Telemetry.emit_fitness_updated("id_1", arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_fitness_updated("id_2", arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_fitness_updated("id_3", arg_3, arg_3, arg_3)
    result
  """
  def emit_fitness_updated(lineage_id, task_type, old_score, new_score) do
    :telemetry.execute(
      [:darwinization, :fitness, :updated],
      %{
        fitness_score: new_score,
        fitness_delta: new_score - old_score,
        timestamp: System.monotonic_time()
      },
      %{
        lineage_id: lineage_id,
        task_type: task_type
      }
    )
  end

  @doc """
  Emits lineage derivation event.
  """
  @spec emit_lineage_derived(String.t(), String.t(), String.t(), float()) :: :ok
  @doc """
  Emits lineage derived given parent id and given child id and given reason.

    iex> Darwinization.Telemetry.emit_lineage_derived("id_1", "id_1", arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_lineage_derived("id_2", "id_2", arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_lineage_derived("id_3", "id_3", arg_3, arg_3)
    result
  """
  def emit_lineage_derived(parent_id, child_id, reason, initial_fitness \\ 0.0) do
    :telemetry.execute(
      [:darwinization, :evolution, :derived],
      %{
        initial_fitness_estimate: initial_fitness,
        timestamp: System.monotonic_time()
      },
      %{
        parent_lineage_id: parent_id,
        child_lineage_id: child_id,
        derivation_reason: reason
      }
    )
  end

  @doc """
  Emits lineage promotion event.
  """
  @spec emit_lineage_promoted(String.t(), String.t(), float()) :: :ok
  @doc """
  Emits lineage promoted given lineage id and given task type and given fitness score.

    iex> Darwinization.Telemetry.emit_lineage_promoted("id_1", arg_1, arg_1)
    result

    iex> Darwinization.Telemetry.emit_lineage_promoted("id_2", arg_2, arg_2)
    result

    iex> Darwinization.Telemetry.emit_lineage_promoted("id_3", arg_3, arg_3)
    result
  """
  def emit_lineage_promoted(lineage_id, task_type, fitness_score) do
    :telemetry.execute(
      [:darwinization, :evolution, :promoted],
      %{
        fitness_score: fitness_score,
        timestamp: System.monotonic_time()
      },
      %{
        lineage_id: lineage_id,
        task_type: task_type
      }
    )
  end

  # Default event handlers

  @doc false
  def handle_selection_event(
        [:darwinization, :selection, :stop],
        %{duration_ms: duration_ms},
        metadata,
        _config
      ) do
    Logger.info(
      "Darwin selection completed: #{metadata.task_type} -> #{metadata.lineage_id} " <>
      "(#{Float.round(duration_ms + 0.0, 2)}ms, fitness: #{Map.get(metadata, :fitness_score, "?")})"
    )
  end

  @doc false
  def handle_fallback_event(
        [:darwinization, :selection, :fallback],
        _measurements,
        metadata,
        _config
      ) do
    Logger.warning(
      "Darwin selection fallback: #{metadata.task_type} (reason: #{metadata.fallback_reason})"
    )
  end

  @doc false
  def handle_outcome_event(
        [:darwinization, :outcome, :recorded],
        measurements,
        metadata,
        _config
      ) do
    status = if metadata.success?, do: "success", else: "failure"
    latency = Float.round(measurements.latency_ms, 1)
    cost = measurements.cost_units

    Logger.debug(
      "Darwin outcome recorded: #{metadata.lineage_id} #{status} " <>
      "(#{latency}ms, #{cost} cost units, fitness Δ#{Float.round(metadata.fitness_delta, 3)})"
    )
  end

  @doc false
  def handle_fitness_event(
        [:darwinization, :fitness, :updated],
        measurements,
        metadata,
        _config
      ) do
    Logger.debug(
      "Darwin fitness updated: #{metadata.lineage_id} score #{Float.round(measurements.fitness_score, 3)} " <>
      "(Δ#{Float.round(measurements.fitness_delta, 3)})"
    )
  end

  @doc false
  def handle_evolution_event(
        [:darwinization, :evolution, :derived],
        measurements,
        metadata,
        _config
      ) do
    Logger.info(
      "Darwin lineage derived: #{metadata.parent_lineage_id} -> #{metadata.child_lineage_id} " <>
      "(reason: #{metadata.derivation_reason}, initial fitness: #{Float.round(measurements.initial_fitness_estimate, 3)})"
    )
  end

  @doc false
  def handle_promotion_event(
        [:darwinization, :evolution, :promoted],
        measurements,
        metadata,
        _config
      ) do
    Logger.info(
      "Darwin lineage promoted: #{metadata.lineage_id} (#{metadata.task_type}) " <>
      "to active status (fitness: #{Float.round(measurements.fitness_score, 3)})"
    )
  end
end
