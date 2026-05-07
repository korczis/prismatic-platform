defmodule PrismaticIntelligenceFusion.Telemetry do
  @moduledoc """
  Telemetry configuration and metrics collection for Intelligence Fusion.

  Provides comprehensive observability for the Intelligence Fusion production pipeline,
  tracking session workflows, component performance, and system health across the
  OSINT→DD→Academy→Knowledge Graph integration.

  ## Metrics

  ### Session Metrics
  - `intelligence_fusion.session.started` - New session creation
  - `intelligence_fusion.session.completed` - Successful session completion
  - `intelligence_fusion.session.failed` - Session failure
  - `intelligence_fusion.session.duration` - Total session execution time

  ### Component Metrics
  - `intelligence_fusion.osint.execution_time` - OSINT tool execution duration
  - `intelligence_fusion.dd.integration_time` - DD entity creation duration
  - `intelligence_fusion.academy.generation_time` - Academy case generation duration
  - `intelligence_fusion.trinity.verification_time` - Trinity Gate verification duration
  - `intelligence_fusion.knowledge_graph.update_time` - KuzuDB update duration

  ### Pipeline Metrics
  - `intelligence_fusion.pipeline.throughput` - Sessions per minute
  - `intelligence_fusion.pipeline.success_rate` - Percentage of successful completions
  - `intelligence_fusion.pipeline.error_rate` - Percentage of failed sessions

  ### System Metrics
  - `intelligence_fusion.health.check` - Health check results
  - `intelligence_fusion.alerts.generated` - Alert generation events
  - `intelligence_fusion.performance.metrics` - Performance metrics collection

  ## Usage

      # Start telemetry
      PrismaticIntelligenceFusion.Telemetry.setup()

      # Emit session started event
      :telemetry.execute([:intelligence_fusion, :session, :started], %{count: 1}, %{
        session_id: session_id,
        entity_type: :company
      })

      # Emit performance metric
      :telemetry.execute([:intelligence_fusion, :osint, :execution_time], %{
        duration_ms: execution_time
      }, %{
        tool_slug: "czech-ares",
        session_id: session_id
      })
  """

  import Telemetry.Metrics

  require Logger

  @doc "Setup telemetry supervision and attach handlers"
  def setup do
    attach_handlers()
    :ok
  end

  @doc "Get list of all Intelligence Fusion telemetry metrics"
  def metrics do
    [
      # Session lifecycle metrics
      counter("intelligence_fusion.session.started",
        tags: [:entity_type, :workflow_phase],
        description: "Total number of intelligence sessions started"
      ),

      counter("intelligence_fusion.session.completed",
        tags: [:entity_type, :success],
        description: "Total number of intelligence sessions completed"
      ),

      counter("intelligence_fusion.session.failed",
        tags: [:entity_type, :error_type, :workflow_phase],
        description: "Total number of intelligence sessions that failed"
      ),

      distribution("intelligence_fusion.session.duration",
        unit: {:native, :millisecond},
        tags: [:entity_type, :session_status],
        description: "Distribution of intelligence session execution times"
      ),

      # OSINT component metrics
      distribution("intelligence_fusion.osint.execution_time",
        unit: {:native, :millisecond},
        tags: [:tool_slug, :entity_type, :success],
        description: "Distribution of OSINT tool execution times"
      ),

      counter("intelligence_fusion.osint.tools_executed",
        tags: [:tool_slug, :entity_type, :success],
        description: "Total number of OSINT tools executed"
      ),

      # DD integration metrics
      distribution("intelligence_fusion.dd.integration_time",
        unit: {:native, :millisecond},
        tags: [:entity_type, :operation_type],
        description: "Distribution of DD entity integration times"
      ),

      counter("intelligence_fusion.dd.entities_created",
        tags: [:entity_type, :source_system],
        description: "Total number of DD entities created"
      ),

      # Academy component metrics
      distribution("intelligence_fusion.academy.generation_time",
        unit: {:native, :millisecond},
        tags: [:topic_slug, :entity_type],
        description: "Distribution of Academy case generation times"
      ),

      counter("intelligence_fusion.academy.cases_generated",
        tags: [:topic_slug, :entity_type, :case_type],
        description: "Total number of Academy learning cases generated"
      ),

      # Trinity Gate verification metrics
      distribution("intelligence_fusion.trinity.verification_time",
        unit: {:native, :millisecond},
        tags: [:verification_level, :entity_type],
        description: "Distribution of Trinity Gate verification times"
      ),

      counter("intelligence_fusion.trinity.verifications_completed",
        tags: [:verification_level, :status, :confidence_level],
        description: "Total number of Trinity Gate verifications completed"
      ),

      # Knowledge Graph update metrics
      distribution("intelligence_fusion.knowledge_graph.update_time",
        unit: {:native, :millisecond},
        tags: [:update_type, :entity_count],
        description: "Distribution of Knowledge Graph update times"
      ),

      counter("intelligence_fusion.knowledge_graph.entities_updated",
        tags: [:entity_type, :operation_type],
        description: "Total number of Knowledge Graph entities updated"
      ),

      # Pipeline performance metrics
      last_value("intelligence_fusion.pipeline.throughput",
        unit: :count,
        tags: [:time_window],
        description: "Current pipeline throughput (sessions per minute)"
      ),

      last_value("intelligence_fusion.pipeline.success_rate",
        unit: :percent,
        tags: [:time_window],
        description: "Current pipeline success rate percentage"
      ),

      last_value("intelligence_fusion.pipeline.error_rate",
        unit: :percent,
        tags: [:time_window, :error_category],
        description: "Current pipeline error rate percentage"
      ),

      # System health metrics
      last_value("intelligence_fusion.health.overall_status",
        tags: [:status],
        description: "Overall health status of Intelligence Fusion system"
      ),

      counter("intelligence_fusion.health.checks_performed",
        tags: [:component, :status],
        description: "Total number of health checks performed"
      ),

      # Alert metrics
      counter("intelligence_fusion.alerts.generated",
        tags: [:alert_type, :severity],
        description: "Total number of alerts generated"
      ),

      last_value("intelligence_fusion.alerts.active_count",
        tags: [:severity],
        description: "Current number of active alerts"
      ),

      # Resource utilization metrics
      last_value("intelligence_fusion.system.memory_usage",
        unit: :megabyte,
        description: "Current system memory usage"
      ),

      last_value("intelligence_fusion.system.active_sessions",
        unit: :count,
        description: "Current number of active intelligence sessions"
      ),

      last_value("intelligence_fusion.system.ets_table_size",
        unit: :count,
        tags: [:table_name],
        description: "Current size of ETS tables"
      ),

      # Cross-system integration metrics
      distribution("intelligence_fusion.integration.cross_system_call_time",
        unit: {:native, :millisecond},
        tags: [:target_system, :operation],
        description: "Distribution of cross-system integration call times"
      ),

      counter("intelligence_fusion.integration.cross_system_calls",
        tags: [:target_system, :operation, :success],
        description: "Total number of cross-system integration calls"
      )
    ]
  end

  @doc "Attach telemetry handlers for Intelligence Fusion events"
  def attach_handlers do
    handlers = [
      # Session lifecycle handlers
      {
        [:intelligence_fusion, :session, :started],
        &__MODULE__.handle_session_started/4
      },
      {
        [:intelligence_fusion, :session, :completed],
        &__MODULE__.handle_session_completed/4
      },
      {
        [:intelligence_fusion, :session, :failed],
        &__MODULE__.handle_session_failed/4
      },

      # Component performance handlers
      {
        [:intelligence_fusion, :osint, :execution_time],
        &__MODULE__.handle_osint_execution/4
      },
      {
        [:intelligence_fusion, :dd, :integration_time],
        &__MODULE__.handle_dd_integration/4
      },
      {
        [:intelligence_fusion, :academy, :generation_time],
        &__MODULE__.handle_academy_generation/4
      },

      # Health and monitoring handlers
      {
        [:intelligence_fusion, :health, :check],
        &__MODULE__.handle_health_check/4
      },
      {
        [:intelligence_fusion, :alerts, :generated],
        &__MODULE__.handle_alerts_generated/4
      }
    ]

    for {event, handler} <- handlers do
      :telemetry.attach(
        {__MODULE__, event},
        event,
        handler,
        nil
      )
    end
  end

  @doc "Detach all telemetry handlers"
  def detach_handlers do
    events = [
      [:intelligence_fusion, :session, :started],
      [:intelligence_fusion, :session, :completed],
      [:intelligence_fusion, :session, :failed],
      [:intelligence_fusion, :osint, :execution_time],
      [:intelligence_fusion, :dd, :integration_time],
      [:intelligence_fusion, :academy, :generation_time],
      [:intelligence_fusion, :health, :check],
      [:intelligence_fusion, :alerts, :generated]
    ]

    for event <- events do
      :telemetry.detach({__MODULE__, event})
    end
  end

  ## Event Handlers

  def handle_session_started(_event, _measurements, metadata, _config) do
    Logger.info("Intelligence Fusion session started",
      session_id: metadata.session_id,
      entity_type: metadata.entity_type
    )
  end

  def handle_session_completed(_event, measurements, metadata, _config) do
    Logger.info("Intelligence Fusion session completed",
      session_id: metadata.session_id,
      duration_ms: measurements.duration_ms,
      entity_type: metadata.entity_type,
      success: metadata.success
    )
  end

  def handle_session_failed(_event, _measurements, metadata, _config) do
    Logger.error("Intelligence Fusion session failed",
      session_id: metadata.session_id,
      entity_type: metadata.entity_type,
      error: metadata.error,
      workflow_phase: metadata.workflow_phase
    )
  end

  def handle_osint_execution(_event, measurements, metadata, _config) do
    if measurements.duration_ms > 30_000 do
      Logger.warning("Slow OSINT execution detected",
        tool_slug: metadata.tool_slug,
        duration_ms: measurements.duration_ms,
        session_id: metadata.session_id
      )
    end
  end

  def handle_dd_integration(_event, measurements, metadata, _config) do
    if measurements.duration_ms > 10_000 do
      Logger.warning("Slow DD integration detected",
        duration_ms: measurements.duration_ms,
        entity_type: metadata.entity_type,
        session_id: metadata.session_id
      )
    end
  end

  def handle_academy_generation(_event, measurements, metadata, _config) do
    if measurements.duration_ms > 15_000 do
      Logger.warning("Slow Academy generation detected",
        duration_ms: measurements.duration_ms,
        topic_slug: metadata.topic_slug,
        session_id: metadata.session_id
      )
    end
  end

  def handle_health_check(_event, _measurements, metadata, _config) do
    case metadata.overall_status do
      :healthy ->
        Logger.debug("Intelligence Fusion health check passed")

      :degraded ->
        Logger.warning("Intelligence Fusion system degraded",
          unhealthy_components: metadata.unhealthy_components
        )

      :unhealthy ->
        Logger.error("Intelligence Fusion system unhealthy",
          unhealthy_components: metadata.unhealthy_components
        )
    end
  end

  def handle_alerts_generated(_event, measurements, metadata, _config) do
    if measurements.count > 0 do
      Logger.warning("Intelligence Fusion alerts generated",
        count: measurements.count,
        alerts: metadata.alerts
      )
    end
  end

  ## Utility Functions

  @doc "Emit session started telemetry event"
  def emit_session_started(session_id, entity_type) do
    :telemetry.execute(
      [:intelligence_fusion, :session, :started],
      %{count: 1},
      %{session_id: session_id, entity_type: entity_type}
    )
  end

  @doc "Emit session completed telemetry event"
  def emit_session_completed(session_id, entity_type, duration_ms, success \\ true) do
    :telemetry.execute(
      [:intelligence_fusion, :session, :completed],
      %{duration_ms: duration_ms},
      %{session_id: session_id, entity_type: entity_type, success: success}
    )
  end

  @doc "Emit session failed telemetry event"
  def emit_session_failed(session_id, entity_type, error, workflow_phase) do
    :telemetry.execute(
      [:intelligence_fusion, :session, :failed],
      %{count: 1},
      %{
        session_id: session_id,
        entity_type: entity_type,
        error: error,
        workflow_phase: workflow_phase
      }
    )
  end

  @doc "Emit OSINT execution telemetry event"
  def emit_osint_execution(tool_slug, entity_type, duration_ms, success \\ true, session_id \\ nil) do
    :telemetry.execute(
      [:intelligence_fusion, :osint, :execution_time],
      %{duration_ms: duration_ms},
      %{
        tool_slug: tool_slug,
        entity_type: entity_type,
        success: success,
        session_id: session_id
      }
    )
  end

  @doc "Emit DD integration telemetry event"
  def emit_dd_integration(entity_type, duration_ms, operation_type \\ :create, session_id \\ nil) do
    :telemetry.execute(
      [:intelligence_fusion, :dd, :integration_time],
      %{duration_ms: duration_ms},
      %{
        entity_type: entity_type,
        operation_type: operation_type,
        session_id: session_id
      }
    )
  end

  @doc "Emit Academy generation telemetry event"
  def emit_academy_generation(topic_slug, entity_type, duration_ms, session_id \\ nil) do
    :telemetry.execute(
      [:intelligence_fusion, :academy, :generation_time],
      %{duration_ms: duration_ms},
      %{
        topic_slug: topic_slug,
        entity_type: entity_type,
        session_id: session_id
      }
    )
  end

  @doc "Emit Trinity verification telemetry event"
  def emit_trinity_verification(verification_level, duration_ms, status, confidence_level, session_id \\ nil) do
    :telemetry.execute(
      [:intelligence_fusion, :trinity, :verification_time],
      %{duration_ms: duration_ms},
      %{
        verification_level: verification_level,
        status: status,
        confidence_level: confidence_level,
        session_id: session_id
      }
    )
  end

  @doc "Emit Knowledge Graph update telemetry event"
  def emit_knowledge_graph_update(update_type, entity_count, duration_ms, session_id \\ nil) do
    :telemetry.execute(
      [:intelligence_fusion, :knowledge_graph, :update_time],
      %{duration_ms: duration_ms},
      %{
        update_type: update_type,
        entity_count: entity_count,
        session_id: session_id
      }
    )
  end
end
