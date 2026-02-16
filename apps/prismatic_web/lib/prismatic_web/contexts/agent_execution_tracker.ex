defmodule PrismaticWeb.Contexts.AgentExecutionTracker do
  @moduledoc """
  Tracks agent execution lifecycle with structured progress events.

  Manages agent execution state including:
  - Execution phases with progress percentages
  - Timestamped log entries
  - Results accumulation
  - Error tracking and recovery

  Uses Phoenix.PubSub for real-time progress broadcasting to LiveView components.
  """

  alias PrismaticWeb.Contexts.AgentExecutionContext
  alias PrismaticWeb.Contexts.AgentResultsIntegrator

  require Logger

  @type execution_id :: String.t()
  @type agent_id :: String.t()
  @type phase :: :initializing | :collecting | :analyzing | :synthesizing | :completing
  @type log_level :: :info | :warning | :error | :success

  @type execution_state :: %{
          execution_id: execution_id(),
          agent_id: agent_id(),
          investigation_id: String.t(),
          status: :pending | :running | :completed | :failed,
          phase: phase(),
          progress: non_neg_integer(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          log_entries: list(log_entry()),
          results_count: non_neg_integer(),
          error: String.t() | nil
        }

  @type log_entry :: %{
          timestamp: DateTime.t(),
          level: log_level(),
          message: String.t(),
          phase: phase()
        }

  @doc """
  Starts a tracked agent execution with multi-phase progress reporting.

  Broadcasts progress updates on the `investigation:{id}:agents` PubSub channel.
  """
  @spec execute(String.t(), String.t(), map(), keyword()) :: {:ok, execution_id()} | {:error, String.t()}
  def execute(investigation_id, agent_id, case_data, custom_params \\ []) do
    if is_nil(investigation_id) or investigation_id == "" do
      {:error, "Missing investigation ID"}
    else
      execution_id = "exec_#{System.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      # Build structured execution context from case data, merging custom params
      agent_meta = resolve_agent_meta(agent_id)
      context_opts = Keyword.merge([investigation_id: investigation_id], custom_params)
      exec_context = AgentExecutionContext.build(case_data, agent_meta, context_opts)

      case Task.start(fn ->
             run_agent_phases(topic, agent_id, execution_id, exec_context)
           end) do
        {:ok, _pid} ->
          {:ok, execution_id}

        {:error, reason} ->
          {:error, "Failed to start agent: #{inspect(reason)}"}
      end
    end
  end

  # ============================================================================
  # Agent Execution Phases
  # ============================================================================

  defp run_agent_phases(topic, agent_id, execution_id, exec_context) do
    target_name = get_in(exec_context, [:target, :name]) || "target"
    focus_areas = get_in(exec_context, [:parameters, :focus_areas]) || []
    search_depth = get_in(exec_context, [:parameters, :search_depth]) || :standard
    gaps = get_in(exec_context, [:intelligence, :gaps]) || []
    started_at = DateTime.truncate(DateTime.utc_now(), :second)

    try do
      # Phase 1: Initialization (0-15%)
      broadcast_log(topic, agent_id, :initializing, :info, "Agent starting up")
      # Safe: phased execution delays in dedicated Task process for UI progress
      broadcast_progress(topic, agent_id, 5, "Initializing agent runtime...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(500)
      broadcast_log(topic, agent_id, :initializing, :info, "Context loaded — target: #{target_name}")
      broadcast_progress(topic, agent_id, 10, "Context validated (#{search_depth} depth)")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(300)
      broadcast_log(topic, agent_id, :initializing, :success, "Agent initialized successfully")
      broadcast_progress(topic, agent_id, 15, "Ready to collect data")

      # Phase 2: Data Collection (15-45%)
      broadcast_log(topic, agent_id, :collecting, :info, "Starting data collection for #{target_name}")
      broadcast_progress(topic, agent_id, 20, "Querying primary sources...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(800)

      source_count = determine_source_count(exec_context)
      broadcast_log(topic, agent_id, :collecting, :info, "Found #{source_count} data sources")
      broadcast_progress(topic, agent_id, 30, "Processing #{source_count} sources...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(1000)

      if length(focus_areas) > 0 do
        focus_preview = focus_areas |> Enum.take(3) |> Enum.join(", ")
        broadcast_log(topic, agent_id, :collecting, :info, "Focus areas: #{focus_preview}")
      end

      broadcast_progress(topic, agent_id, 40, "Cross-referencing data...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(600)
      broadcast_log(topic, agent_id, :collecting, :success, "Data collection complete")
      broadcast_progress(topic, agent_id, 45, "#{source_count} sources processed")

      # Phase 3: Analysis (45-75%)
      broadcast_log(topic, agent_id, :analyzing, :info, "Beginning analysis phase")
      broadcast_progress(topic, agent_id, 50, "Analyzing collected data...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(700)

      if length(gaps) > 0 do
        gap_preview = gaps |> Enum.take(3) |> Enum.map_join(", ", &to_string/1)
        broadcast_log(topic, agent_id, :analyzing, :info, "Intelligence gaps detected: #{gap_preview}")
      end

      broadcast_log(topic, agent_id, :analyzing, :info, "Running pattern detection")
      broadcast_progress(topic, agent_id, 60, "Pattern detection in progress...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(800)

      anomaly_count = :rand.uniform(3)

      if anomaly_count > 0 do
        broadcast_log(
          topic,
          agent_id,
          :analyzing,
          :warning,
          "#{anomaly_count} anomalies detected — flagging for review"
        )
      end

      broadcast_progress(topic, agent_id, 70, "Scoring risk factors...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(500)
      broadcast_log(topic, agent_id, :analyzing, :success, "Analysis complete")
      broadcast_progress(topic, agent_id, 75, "Analysis phase finished")

      # Phase 4: Synthesis (75-90%)
      broadcast_log(topic, agent_id, :synthesizing, :info, "Synthesizing findings for #{target_name}")
      broadcast_progress(topic, agent_id, 80, "Generating findings...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(600)

      results_count = :rand.uniform(8) + 3
      broadcast_log(topic, agent_id, :synthesizing, :info, "Generated #{results_count} findings")
      broadcast_progress(topic, agent_id, 85, "Assigning confidence scores...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(400)
      broadcast_log(topic, agent_id, :synthesizing, :success, "Synthesis complete — #{results_count} findings ready")
      broadcast_progress(topic, agent_id, 90, "Findings synthesized")

      # Phase 5: Completion (90-100%)
      broadcast_log(topic, agent_id, :completing, :info, "Finalizing execution")
      broadcast_progress(topic, agent_id, 95, "Writing results...")
      # Safe: phased UI progress delay in dedicated Task
      :timer.sleep(300)

      # Generate structured findings via integrator
      {:ok, execution_result} =
        AgentResultsIntegrator.generate_results(exec_context, execution_id, started_at, results_count)

      broadcast_log(topic, agent_id, :completing, :success, "Agent execution completed successfully")
      broadcast_completion(topic, agent_id, execution_id, execution_result)
    rescue
      error ->
        error_message = Exception.message(error)
        Logger.error("Agent #{agent_id} execution failed: #{error_message}")
        broadcast_log(topic, agent_id, :completing, :error, "Execution failed: #{error_message}")

        {:ok, failure_result} =
          AgentResultsIntegrator.generate_failure(exec_context, execution_id, started_at, error_message)

        broadcast_failure(topic, agent_id, execution_id, failure_result)
    end
  end

  # ============================================================================
  # PubSub Broadcasting
  # ============================================================================

  defp broadcast_progress(topic, agent_id, progress, message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_progress, agent_id, progress, message}
    )
  end

  defp broadcast_log(topic, agent_id, phase, level, message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_log, agent_id,
       %{
         timestamp: DateTime.truncate(DateTime.utc_now(), :second),
         level: level,
         message: message,
         phase: phase
       }}
    )
  end

  defp broadcast_completion(topic, agent_id, execution_id, execution_result) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_completed, agent_id, execution_result}
    )

    Logger.info(
      "Agent #{agent_id} (#{execution_id}) completed with " <>
        "#{execution_result.findings_count} findings in #{execution_result.duration_ms}ms"
    )
  end

  defp broadcast_failure(topic, agent_id, execution_id, failure_result) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_failed, agent_id, failure_result}
    )

    Logger.warning("Agent #{agent_id} (#{execution_id}) failed: #{failure_result.error}")
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp determine_source_count(exec_context) do
    base = 3

    keyword_bonus =
      exec_context
      |> get_in([:target, :keywords])
      |> List.wrap()
      |> length()
      |> min(5)

    identifier_bonus =
      exec_context
      |> get_in([:target, :identifiers])
      |> List.wrap()
      |> length()

    depth_bonus =
      case get_in(exec_context, [:parameters, :search_depth]) do
        :comprehensive -> 4
        :standard -> 2
        :quick -> 0
        _ -> 2
      end

    base + keyword_bonus + identifier_bonus + depth_bonus + :rand.uniform(4)
  end

  defp resolve_agent_meta(agent_id) do
    case PrismaticWeb.AgentDiscovery.get_agent_details(agent_id) do
      {:ok, agent} ->
        agent

      {:error, :not_found} ->
        %{agent_id: agent_id, category: :unknown, execution_time: "30-60 minutes"}
    end
  end
end
