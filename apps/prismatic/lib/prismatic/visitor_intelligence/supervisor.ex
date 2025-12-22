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

    children = [
      # Dead Letter Queue - Must start before Broadway
      {Prismatic.VisitorIntelligence.Broadway.DeadLetterQueue, []},

      # Broadway Producer - In-memory queue
      {Prismatic.VisitorIntelligence.Broadway.Producer,
       [max_queue_size: opts[:max_queue_size] || 10_000]},

      # Broadway Pipeline - Main processing pipeline
      {Prismatic.VisitorIntelligence.Broadway.Pipeline,
       [
         workspace_id: workspace_id,
         context: %{
           workspace_id: workspace_id,
           enrichment_enabled: opts[:enrichment_enabled] !== false,
           inference_enabled: opts[:inference_enabled] !== false
         }
       ]},

      # Telemetry Reporter (optional)
      if opts[:telemetry_reporter] do
        {Prismatic.VisitorIntelligence.TelemetryReporter, []}
      end
    ]
    |> Enum.filter(& &1)  # Remove nil entries

    Supervisor.init(children, strategy: :one_for_one)
  end
end