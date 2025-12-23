defmodule Prismatic.VisitorIntelligence.Supervisor do
  @moduledoc """
  HAWKEYE Visitor Intelligence Supervisor

  Manages the Broadway pipeline and supporting processes:
  - Broadway pipeline (Producer, Processor, Batchers)
  - Dead Letter Queue
  - Circuit breakers state
  - Telemetry reporters
  """

  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    workspace_id = opts[:workspace_id] || "default"

    # Attach telemetry reporters early in startup
    if Application.get_env(:prismatic, :enable_vi_telemetry, true) do
      Prismatic.VisitorIntelligence.TelemetryReporter.attach()

      # Initialize circuit breaker telemetry
      Prismatic.VisitorIntelligence.Broadway.CircuitBreakerTelemetry.init_metrics_table()
      Prismatic.VisitorIntelligence.Broadway.CircuitBreakerTelemetry.attach()
    end

    # Register budget alert handlers after cost tracker starts
    spawn_link(fn ->
      :timer.sleep(1000)  # Wait for CostTracker to start
      PrismaticVisitorIntelligence.BudgetAlertHandler.register_handlers()
    end)

    children = [
      # Cost Tracker - Track API usage and budget monitoring
      %{
        id: :cost_tracker,
        start: {PrismaticVisitorIntelligence.CostTracker, :start_link, [[
          telemetry_enabled: Application.get_env(:prismatic, :enable_vi_telemetry, true),
          budget_configs: opts[:budget_configs] || %{}
        ]]}
      },

      # Circuit Breaker Supervisor - Must start before Broadway
      %{
        id: :circuit_breaker_supervisor,
        start: {Prismatic.VisitorIntelligence.Broadway.CircuitBreakerSupervisor, :start_link, [[]]}
      },

      # Dead Letter Queue - Must start before Broadway
      %{
        id: :dead_letter_queue,
        start: {Prismatic.VisitorIntelligence.Broadway.DeadLetterQueue, :start_link, [[]]}
      },

      # Broadway Pipeline - Main processing pipeline (includes Producer)
      %{
        id: :broadway_pipeline,
        start: {Prismatic.VisitorIntelligence.Broadway.Pipeline, :start_link,
                [[
                  workspace_id: workspace_id,
                  max_queue_size: opts[:max_queue_size] || 10_000,
                  context: %{
                    workspace_id: workspace_id,
                    enrichment_enabled: opts[:enrichment_enabled] !== false,
                    inference_enabled: opts[:inference_enabled] !== false
                  }
                ]]}
      }
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end