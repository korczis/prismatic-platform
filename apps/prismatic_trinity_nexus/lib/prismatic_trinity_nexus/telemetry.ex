defmodule PrismaticTrinityNexus.Telemetry do
  @moduledoc """
  Telemetry supervision tree for PrismaticTrinityNexus.

  Attaches handlers for all Trinity Nexus subsystems:
  - OSINT Engine query metrics (latency, success/failure, source throughput)
  - AI Pipeline analysis metrics (model usage, token costs, latency)
  - Agent Orchestrator coordination metrics (deployment, task distribution)
  - Investigation lifecycle metrics (creation, completion, duration)
  - Rate limiter utilization metrics

  Emits structured telemetry events following the `:telemetry` convention
  and exposes metric definitions for dashboard consumption.
  """

  use Supervisor
  require Logger

  @telemetry_prefix [:prismatic_trinity_nexus]

  # --- Public API ---

  @doc """
  Returns all metric definitions for this application.

  Used by telemetry reporters and dashboard systems to discover
  available metrics.
  """
  @spec metrics() :: [map()]
  def metrics do
    [
      # OSINT Engine metrics
      %{
        name: @telemetry_prefix ++ [:osint, :query, :duration],
        type: :distribution,
        unit: :millisecond,
        description: "OSINT source query duration",
        tags: [:source, :investigation_id, :status]
      },
      %{
        name: @telemetry_prefix ++ [:osint, :query, :count],
        type: :counter,
        description: "Total OSINT queries executed",
        tags: [:source, :status]
      },
      %{
        name: @telemetry_prefix ++ [:osint, :sources, :active],
        type: :last_value,
        description: "Currently active OSINT source workers",
        tags: [:investigation_id]
      },

      # AI Pipeline metrics
      %{
        name: @telemetry_prefix ++ [:ai, :analysis, :duration],
        type: :distribution,
        unit: :millisecond,
        description: "AI analysis processing duration",
        tags: [:model, :analysis_type, :investigation_id]
      },
      %{
        name: @telemetry_prefix ++ [:ai, :tokens, :used],
        type: :sum,
        description: "Total AI tokens consumed",
        tags: [:model]
      },
      %{
        name: @telemetry_prefix ++ [:ai, :cost, :usd],
        type: :sum,
        description: "Accumulated AI API cost in USD",
        tags: [:model]
      },
      %{
        name: @telemetry_prefix ++ [:ai, :queue, :depth],
        type: :last_value,
        description: "Current AI analysis queue depth",
        tags: []
      },

      # Agent Orchestrator metrics
      %{
        name: @telemetry_prefix ++ [:agents, :deployed],
        type: :last_value,
        description: "Currently deployed agents",
        tags: [:domain]
      },
      %{
        name: @telemetry_prefix ++ [:agents, :task, :duration],
        type: :distribution,
        unit: :millisecond,
        description: "Agent task execution duration",
        tags: [:domain, :task_type]
      },
      %{
        name: @telemetry_prefix ++ [:agents, :health, :score],
        type: :last_value,
        description: "Agent health score (0.0-1.0)",
        tags: [:agent_id]
      },

      # Investigation metrics
      %{
        name: @telemetry_prefix ++ [:investigation, :created],
        type: :counter,
        description: "Investigations created",
        tags: [:type, :priority]
      },
      %{
        name: @telemetry_prefix ++ [:investigation, :duration],
        type: :distribution,
        unit: :second,
        description: "Total investigation duration",
        tags: [:type, :status]
      },

      # Rate limiter metrics
      %{
        name: @telemetry_prefix ++ [:rate_limiter, :check],
        type: :counter,
        description: "Rate limit checks performed",
        tags: [:bucket, :result]
      }
    ]
  end

  @doc """
  Emits a telemetry event with the Trinity Nexus prefix.

  ## Parameters

  - `event_suffix` - list of atoms appended to the base prefix
  - `measurements` - map of numeric measurements
  - `metadata` - map of event metadata/tags
  """
  @spec emit(list(atom()), map(), map()) :: :ok
  def emit(event_suffix, measurements, metadata \\ %{}) do
    event_name = @telemetry_prefix ++ event_suffix

    :telemetry.execute(
      event_name,
      Map.put(measurements, :system_time, System.system_time(:nanosecond)),
      Map.put(metadata, :node, node())
    )
  end

  # --- Supervisor ---

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Task, fn -> attach_handlers() end}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  # --- Handler attachment ---

  defp attach_handlers do
    handlers = [
      {
        "trinity-nexus-osint-handler",
        @telemetry_prefix ++ [:osint, :query, :duration],
        &__MODULE__.handle_osint_event/4
      },
      {
        "trinity-nexus-ai-handler",
        @telemetry_prefix ++ [:ai, :analysis, :duration],
        &__MODULE__.handle_ai_event/4
      },
      {
        "trinity-nexus-agent-handler",
        @telemetry_prefix ++ [:agents, :task, :duration],
        &__MODULE__.handle_agent_event/4
      },
      {
        "trinity-nexus-investigation-handler",
        @telemetry_prefix ++ [:investigation, :created],
        &__MODULE__.handle_investigation_event/4
      },
      {
        "trinity-nexus-rate-limiter-handler",
        @telemetry_prefix ++ [:rate_limiter, :check],
        &__MODULE__.handle_rate_limiter_event/4
      }
    ]

    Enum.each(handlers, fn {id, event, handler_fn} ->
      :telemetry.attach(id, event, handler_fn, %{})
    end)

    Logger.info("Telemetry handlers attached for #{length(handlers)} event types")
  end

  # --- Event handlers ---

  @doc false
  def handle_osint_event(_event, measurements, metadata, _config) do
    source = Map.get(metadata, :source, "unknown")
    duration = Map.get(measurements, :duration, 0)
    status = Map.get(metadata, :status, :unknown)

    Logger.debug(
      "OSINT query: source=#{source} duration=#{duration}ms status=#{status}"
    )
  end

  @doc false
  def handle_ai_event(_event, measurements, metadata, _config) do
    model = Map.get(metadata, :model, "unknown")
    duration = Map.get(measurements, :duration, 0)
    tokens = Map.get(measurements, :tokens_used, 0)

    Logger.debug(
      "AI analysis: model=#{model} duration=#{duration}ms tokens=#{tokens}"
    )
  end

  @doc false
  def handle_agent_event(_event, measurements, metadata, _config) do
    domain = Map.get(metadata, :domain, :unknown)
    duration = Map.get(measurements, :duration, 0)
    task_type = Map.get(metadata, :task_type, :unknown)

    Logger.debug(
      "Agent task: domain=#{domain} type=#{task_type} duration=#{duration}ms"
    )
  end

  @doc false
  def handle_investigation_event(_event, measurements, metadata, _config) do
    type = Map.get(metadata, :type, :unknown)
    priority = Map.get(metadata, :priority, :normal)
    count = Map.get(measurements, :count, 1)

    Logger.debug(
      "Investigation created: type=#{type} priority=#{priority} count=#{count}"
    )
  end

  @doc false
  def handle_rate_limiter_event(_event, measurements, metadata, _config) do
    bucket = Map.get(metadata, :bucket, "unknown")
    result = Map.get(metadata, :result, :unknown)
    remaining = Map.get(measurements, :remaining, 0)

    if result == :rate_limited do
      Logger.warning(
        "Rate limited: bucket=#{bucket} remaining=#{remaining}"
      )
    end
  end
end
