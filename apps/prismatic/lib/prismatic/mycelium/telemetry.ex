defmodule Prismatic.Mycelium.Telemetry do
  @moduledoc """
  Telemetry Integration for Mycelial Network Operations.

  Provides comprehensive observability for all mycelial operations including:
  - Pattern propagation events
  - Emergence detection events
  - Cross-editor synchronization events
  - Health check events
  - Network coordination metrics

  ## Telemetry Events

  ### Propagation Events
  - `[:prismatic, :mycelium, :propagation, :start]` - Propagation initiated
  - `[:prismatic, :mycelium, :propagation, :stop]` - Propagation completed
  - `[:prismatic, :mycelium, :propagation, :exception]` - Propagation failed

  ### Emergence Events
  - `[:prismatic, :mycelium, :emergence, :detected]` - New emergent pattern detected
  - `[:prismatic, :mycelium, :emergence, :confirmed]` - Pattern confirmed stable
  - `[:prismatic, :mycelium, :emergence, :dissolved]` - Pattern dissolved

  ### Sync Events
  - `[:prismatic, :mycelium, :sync, :start]` - Sync operation started
  - `[:prismatic, :mycelium, :sync, :stop]` - Sync operation completed
  - `[:prismatic, :mycelium, :sync, :conflict]` - Conflict detected
  - `[:prismatic, :mycelium, :sync, :resolved]` - Conflict resolved

  ### Health Events
  - `[:prismatic, :mycelium, :health, :check]` - Health check performed
  - `[:prismatic, :mycelium, :health, :degraded]` - Health degradation detected
  - `[:prismatic, :mycelium, :health, :recovered]` - Health recovered

  ### Editor Events
  - `[:prismatic, :mycelium, :editor, :connected]` - Editor connected
  - `[:prismatic, :mycelium, :editor, :disconnected]` - Editor disconnected

  ## Usage

      # Attach handlers
      Prismatic.Mycelium.Telemetry.attach_handlers()

      # Emit events
      Prismatic.Mycelium.Telemetry.emit_propagation_start(pattern_type, target_editors)

  ## Metrics

  All events include standard measurements:
  - `duration` - Operation duration in native time units
  - `count` - Number of items processed
  - `latency_ms` - Latency in milliseconds

  And metadata:
  - `pattern_type` - Type of pattern involved
  - `editor` - Target editor (when applicable)
  - `bridge_id` - Mycelial bridge identifier
  - `timestamp` - Event timestamp
  """

  require Logger

  @prefix [:prismatic, :mycelium]

  # Event definitions (documented for reference, not used directly as variables)
  # @propagation_events [:start, :stop, :exception]
  # @emergence_events [:detected, :confirmed, :dissolved]
  # @sync_events [:start, :stop, :conflict, :resolved]
  # @health_events [:check, :degraded, :recovered]
  # @editor_events [:connected, :disconnected]

  ## Public API

  @doc """
  Attach default telemetry handlers for mycelial events.
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    handlers = [
      # Propagation handlers
      {
        "mycelium-propagation-handler",
        @prefix ++ [:propagation, :stop],
        &__MODULE__.handle_propagation_stop/4,
        nil
      },
      {
        "mycelium-propagation-exception-handler",
        @prefix ++ [:propagation, :exception],
        &__MODULE__.handle_propagation_exception/4,
        nil
      },
      # Emergence handlers
      {
        "mycelium-emergence-handler",
        @prefix ++ [:emergence, :detected],
        &__MODULE__.handle_emergence_detected/4,
        nil
      },
      # Sync handlers
      {
        "mycelium-sync-handler",
        @prefix ++ [:sync, :stop],
        &__MODULE__.handle_sync_stop/4,
        nil
      },
      {
        "mycelium-sync-conflict-handler",
        @prefix ++ [:sync, :conflict],
        &__MODULE__.handle_sync_conflict/4,
        nil
      },
      # Health handlers
      {
        "mycelium-health-handler",
        @prefix ++ [:health, :check],
        &__MODULE__.handle_health_check/4,
        nil
      },
      {
        "mycelium-health-degraded-handler",
        @prefix ++ [:health, :degraded],
        &__MODULE__.handle_health_degraded/4,
        nil
      },
      # Editor handlers
      {
        "mycelium-editor-connected-handler",
        @prefix ++ [:editor, :connected],
        &__MODULE__.handle_editor_connected/4,
        nil
      },
      {
        "mycelium-editor-disconnected-handler",
        @prefix ++ [:editor, :disconnected],
        &__MODULE__.handle_editor_disconnected/4,
        nil
      }
    ]

    Enum.each(handlers, fn {id, event, handler, config} ->
      :telemetry.attach(id, event, handler, config)
    end)

    :ok
  end

  @doc """
  Detach all mycelial telemetry handlers.
  """
  @spec detach_handlers() :: :ok
  def detach_handlers do
    handler_ids = [
      "mycelium-propagation-handler",
      "mycelium-propagation-exception-handler",
      "mycelium-emergence-handler",
      "mycelium-sync-handler",
      "mycelium-sync-conflict-handler",
      "mycelium-health-handler",
      "mycelium-health-degraded-handler",
      "mycelium-editor-connected-handler",
      "mycelium-editor-disconnected-handler"
    ]

    Enum.each(handler_ids, &:telemetry.detach/1)
    :ok
  end

  ## Propagation Events

  @doc """
  Emit propagation start event.
  """
  @spec emit_propagation_start(atom(), [atom()], map()) :: :ok
  def emit_propagation_start(pattern_type, target_editors, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:propagation, :start],
      %{system_time: System.system_time(), count: length(target_editors)},
      Map.merge(metadata, %{
        pattern_type: pattern_type,
        target_editors: target_editors,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit propagation stop event with duration.
  """
  @spec emit_propagation_stop(atom(), integer(), integer(), integer(), map()) :: :ok
  def emit_propagation_stop(pattern_type, duration_native, successful, failed, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:propagation, :stop],
      %{
        duration: duration_native,
        latency_ms: System.convert_time_unit(duration_native, :native, :millisecond),
        successful: successful,
        failed: failed,
        total: successful + failed
      },
      Map.merge(metadata, %{
        pattern_type: pattern_type,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit propagation exception event.
  """
  @spec emit_propagation_exception(atom(), Exception.t() | term(), map()) :: :ok
  def emit_propagation_exception(pattern_type, exception, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:propagation, :exception],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        pattern_type: pattern_type,
        exception: exception,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  ## Emergence Events

  @doc """
  Emit emergence detected event.
  """
  @spec emit_emergence_detected(map()) :: :ok
  def emit_emergence_detected(pattern) do
    :telemetry.execute(
      @prefix ++ [:emergence, :detected],
      %{confidence: Map.get(pattern, :confidence, 0.0), system_time: System.system_time()},
      %{
        pattern_type: Map.get(pattern, :type),
        pattern: pattern,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit emergence confirmed event.
  """
  @spec emit_emergence_confirmed(map()) :: :ok
  def emit_emergence_confirmed(pattern) do
    :telemetry.execute(
      @prefix ++ [:emergence, :confirmed],
      %{
        confidence: Map.get(pattern, :confidence, 0.0),
        stability: Map.get(pattern, :stability, 0.0)
      },
      %{
        pattern_type: Map.get(pattern, :type),
        pattern: pattern,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  @doc """
  Emit emergence dissolved event.
  """
  @spec emit_emergence_dissolved(map(), term()) :: :ok
  def emit_emergence_dissolved(pattern, reason) do
    :telemetry.execute(
      @prefix ++ [:emergence, :dissolved],
      %{system_time: System.system_time()},
      %{
        pattern_type: Map.get(pattern, :type),
        pattern: pattern,
        reason: reason,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  ## Sync Events

  @doc """
  Emit sync start event.
  """
  @spec emit_sync_start(atom(), [atom()], map()) :: :ok
  def emit_sync_start(sync_type, editors, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:sync, :start],
      %{system_time: System.system_time(), editor_count: length(editors)},
      Map.merge(metadata, %{
        sync_type: sync_type,
        editors: editors,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit sync stop event.
  """
  @spec emit_sync_stop(atom(), integer(), map(), map()) :: :ok
  def emit_sync_stop(sync_type, duration_native, results, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:sync, :stop],
      %{
        duration: duration_native,
        latency_ms: System.convert_time_unit(duration_native, :native, :millisecond)
      },
      Map.merge(metadata, %{
        sync_type: sync_type,
        results: results,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit sync conflict event.
  """
  @spec emit_sync_conflict(atom(), atom(), map(), map()) :: :ok
  def emit_sync_conflict(pattern_type, editor, conflict_details, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:sync, :conflict],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        pattern_type: pattern_type,
        editor: editor,
        conflict: conflict_details,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit sync resolved event.
  """
  @spec emit_sync_resolved(atom(), atom(), atom(), map()) :: :ok
  def emit_sync_resolved(pattern_type, editor, resolution_strategy, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:sync, :resolved],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        pattern_type: pattern_type,
        editor: editor,
        strategy: resolution_strategy,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  ## Health Events

  @doc """
  Emit health check event.
  """
  @spec emit_health_check(atom(), map(), map()) :: :ok
  def emit_health_check(overall_health, component_health, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:health, :check],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        overall: overall_health,
        components: component_health,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit health degraded event.
  """
  @spec emit_health_degraded(atom(), term(), map()) :: :ok
  def emit_health_degraded(component, reason, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:health, :degraded],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        component: component,
        reason: reason,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit health recovered event.
  """
  @spec emit_health_recovered(atom(), map()) :: :ok
  def emit_health_recovered(component, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:health, :recovered],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        component: component,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  ## Editor Events

  @doc """
  Emit editor connected event.
  """
  @spec emit_editor_connected(atom(), map()) :: :ok
  def emit_editor_connected(editor, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:editor, :connected],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        editor: editor,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  @doc """
  Emit editor disconnected event.
  """
  @spec emit_editor_disconnected(atom(), term(), map()) :: :ok
  def emit_editor_disconnected(editor, reason, metadata \\ %{}) do
    :telemetry.execute(
      @prefix ++ [:editor, :disconnected],
      %{system_time: System.system_time()},
      Map.merge(metadata, %{
        editor: editor,
        reason: reason,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    )
  end

  ## Handler Implementations

  @doc false
  def handle_propagation_stop(_event, measurements, metadata, _config) do
    latency = Map.get(measurements, :latency_ms, 0)
    successful = Map.get(measurements, :successful, 0)
    failed = Map.get(measurements, :failed, 0)

    Logger.info(
      "[Mycelium.Telemetry] Propagation completed: pattern=#{Map.get(metadata, :pattern_type)}, " <>
        "successful=#{successful}, failed=#{failed}, latency=#{latency}ms"
    )
  end

  @doc false
  def handle_propagation_exception(_event, _measurements, metadata, _config) do
    Logger.error(
      "[Mycelium.Telemetry] Propagation exception: pattern=#{Map.get(metadata, :pattern_type)}, " <>
        "error=#{inspect(Map.get(metadata, :exception))}"
    )
  end

  @doc false
  def handle_emergence_detected(_event, measurements, metadata, _config) do
    confidence = Map.get(measurements, :confidence, 0.0)

    Logger.info(
      "[Mycelium.Telemetry] Emergence detected: type=#{Map.get(metadata, :pattern_type)}, " <>
        "confidence=#{Float.round(confidence * 100, 1)}%"
    )
  end

  @doc false
  def handle_sync_stop(_event, measurements, metadata, _config) do
    latency = Map.get(measurements, :latency_ms, 0)

    Logger.info(
      "[Mycelium.Telemetry] Sync completed: type=#{Map.get(metadata, :sync_type)}, " <>
        "latency=#{latency}ms"
    )
  end

  @doc false
  def handle_sync_conflict(_event, _measurements, metadata, _config) do
    Logger.warning(
      "[Mycelium.Telemetry] Sync conflict: pattern=#{Map.get(metadata, :pattern_type)}, " <>
        "editor=#{Map.get(metadata, :editor)}"
    )
  end

  @doc false
  def handle_health_check(_event, _measurements, metadata, _config) do
    Logger.debug("[Mycelium.Telemetry] Health check: overall=#{Map.get(metadata, :overall)}")
  end

  @doc false
  def handle_health_degraded(_event, _measurements, metadata, _config) do
    Logger.warning(
      "[Mycelium.Telemetry] Health degraded: component=#{Map.get(metadata, :component)}, " <>
        "reason=#{inspect(Map.get(metadata, :reason))}"
    )
  end

  @doc false
  def handle_editor_connected(_event, _measurements, metadata, _config) do
    Logger.info("[Mycelium.Telemetry] Editor connected: #{Map.get(metadata, :editor)}")
  end

  @doc false
  def handle_editor_disconnected(_event, _measurements, metadata, _config) do
    Logger.info(
      "[Mycelium.Telemetry] Editor disconnected: #{Map.get(metadata, :editor)}, reason=#{inspect(Map.get(metadata, :reason))}"
    )
  end

  ## Metric Specifications

  @doc """
  Returns telemetry metric specifications for use with TelemetryMetrics.
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    [
      # Propagation metrics
      Telemetry.Metrics.counter("prismatic.mycelium.propagation.stop.total",
        tags: [:pattern_type],
        description: "Total propagations completed"
      ),
      Telemetry.Metrics.distribution("prismatic.mycelium.propagation.stop.latency_ms",
        tags: [:pattern_type],
        unit: {:native, :millisecond},
        description: "Propagation latency distribution"
      ),
      Telemetry.Metrics.sum("prismatic.mycelium.propagation.stop.successful",
        tags: [:pattern_type],
        description: "Successful propagations"
      ),
      Telemetry.Metrics.sum("prismatic.mycelium.propagation.stop.failed",
        tags: [:pattern_type],
        description: "Failed propagations"
      ),

      # Emergence metrics
      Telemetry.Metrics.counter("prismatic.mycelium.emergence.detected.total",
        tags: [:pattern_type],
        description: "Total emergent patterns detected"
      ),

      # Sync metrics
      Telemetry.Metrics.counter("prismatic.mycelium.sync.conflict.total",
        tags: [:editor],
        description: "Total sync conflicts"
      ),

      # Health metrics
      Telemetry.Metrics.last_value("prismatic.mycelium.health.check.overall",
        description: "Current health status"
      ),

      # Editor metrics
      Telemetry.Metrics.counter("prismatic.mycelium.editor.connected.total",
        tags: [:editor],
        description: "Editor connections"
      ),
      Telemetry.Metrics.counter("prismatic.mycelium.editor.disconnected.total",
        tags: [:editor],
        description: "Editor disconnections"
      )
    ]
  end
end
