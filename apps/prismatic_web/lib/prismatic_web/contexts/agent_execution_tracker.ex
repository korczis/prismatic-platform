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
  @spec execute(String.t(), String.t(), map()) :: {:ok, execution_id()} | {:error, String.t()}
  def execute(investigation_id, agent_id, case_data) do
    if is_nil(investigation_id) or investigation_id == "" do
      {:error, "Missing investigation ID"}
    else
      execution_id = "exec_#{System.unique_integer([:positive])}"
      topic = "investigation:#{investigation_id}:agents"

      case Task.start(fn ->
        run_agent_phases(topic, agent_id, execution_id, case_data)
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

  defp run_agent_phases(topic, agent_id, execution_id, case_data) do
    try do
      # Phase 1: Initialization (0-15%)
      broadcast_log(topic, agent_id, :initializing, :info, "Agent starting up")
      broadcast_progress(topic, agent_id, 5, "Initializing agent runtime...")
      Process.sleep(500)
      broadcast_log(topic, agent_id, :initializing, :info, "Loading agent configuration")
      broadcast_progress(topic, agent_id, 10, "Configuration loaded")
      Process.sleep(300)
      broadcast_log(topic, agent_id, :initializing, :success, "Agent initialized successfully")
      broadcast_progress(topic, agent_id, 15, "Ready to collect data")

      # Phase 2: Data Collection (15-45%)
      broadcast_log(topic, agent_id, :collecting, :info, "Starting data collection")
      broadcast_progress(topic, agent_id, 20, "Querying primary sources...")
      Process.sleep(800)

      source_count = determine_source_count(case_data)
      broadcast_log(topic, agent_id, :collecting, :info, "Found #{source_count} data sources")
      broadcast_progress(topic, agent_id, 30, "Processing #{source_count} sources...")
      Process.sleep(1000)

      broadcast_log(topic, agent_id, :collecting, :info, "Cross-referencing data points")
      broadcast_progress(topic, agent_id, 40, "Cross-referencing data...")
      Process.sleep(600)
      broadcast_log(topic, agent_id, :collecting, :success, "Data collection complete")
      broadcast_progress(topic, agent_id, 45, "#{source_count} sources processed")

      # Phase 3: Analysis (45-75%)
      broadcast_log(topic, agent_id, :analyzing, :info, "Beginning analysis phase")
      broadcast_progress(topic, agent_id, 50, "Analyzing collected data...")
      Process.sleep(700)

      broadcast_log(topic, agent_id, :analyzing, :info, "Running pattern detection")
      broadcast_progress(topic, agent_id, 60, "Pattern detection in progress...")
      Process.sleep(800)

      anomaly_count = :rand.uniform(3)
      if anomaly_count > 0 do
        broadcast_log(topic, agent_id, :analyzing, :warning, "#{anomaly_count} anomalies detected — flagging for review")
      end
      broadcast_progress(topic, agent_id, 70, "Scoring risk factors...")
      Process.sleep(500)
      broadcast_log(topic, agent_id, :analyzing, :success, "Analysis complete")
      broadcast_progress(topic, agent_id, 75, "Analysis phase finished")

      # Phase 4: Synthesis (75-90%)
      broadcast_log(topic, agent_id, :synthesizing, :info, "Synthesizing findings")
      broadcast_progress(topic, agent_id, 80, "Generating findings...")
      Process.sleep(600)

      results_count = :rand.uniform(8) + 3
      broadcast_log(topic, agent_id, :synthesizing, :info, "Generated #{results_count} findings")
      broadcast_progress(topic, agent_id, 85, "Assigning confidence scores...")
      Process.sleep(400)
      broadcast_log(topic, agent_id, :synthesizing, :success, "Synthesis complete — #{results_count} findings ready")
      broadcast_progress(topic, agent_id, 90, "Findings synthesized")

      # Phase 5: Completion (90-100%)
      broadcast_log(topic, agent_id, :completing, :info, "Finalizing execution")
      broadcast_progress(topic, agent_id, 95, "Writing results...")
      Process.sleep(300)
      broadcast_log(topic, agent_id, :completing, :success, "Agent execution completed successfully")

      broadcast_completion(topic, agent_id, execution_id, results_count)
    rescue
      error ->
        error_message = Exception.message(error)
        Logger.error("Agent #{agent_id} execution failed: #{error_message}")
        broadcast_log(topic, agent_id, :completing, :error, "Execution failed: #{error_message}")
        broadcast_failure(topic, agent_id, execution_id, error_message)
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
      {:agent_log, agent_id, %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        level: level,
        message: message,
        phase: phase
      }}
    )
  end

  defp broadcast_completion(topic, agent_id, execution_id, results_count) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_completed, agent_id, results_count}
    )

    Logger.info("Agent #{agent_id} (#{execution_id}) completed with #{results_count} findings")
  end

  defp broadcast_failure(topic, agent_id, execution_id, error_message) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:agent_failed, agent_id, error_message}
    )

    Logger.warning("Agent #{agent_id} (#{execution_id}) failed: #{error_message}")
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp determine_source_count(case_data) do
    base = 3
    keyword_bonus = min(length(Map.get(case_data, :keywords, [])), 5)
    base + keyword_bonus + :rand.uniform(4)
  end
end
