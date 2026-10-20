defmodule PrismaticQualityIntelligence.Application do
  @moduledoc """
  OTP Application for Quality Intelligence System

  COSMIC MISSION: Starts and supervises the self-evolving, self-healing
  quality system with 3NL intelligence integration.

  ## Supervision Tree

  ```
  PrismaticQualityIntelligence.Application
  |
  +-- PrismaticQualityIntelligence.Supervisor (one_for_one)
      |
      +-- ThreeNLCore (3NL Intelligence)
      +-- EvolutionEngine (Genetic Algorithms)
      +-- HealingEngine (Self-Healing)
      +-- GitLabSync (GitLab Integration)
      +-- TaskSupervisor (Task.Supervisor: heal and GitLab-sync gate runs)
      +-- PrismaticQualityIntelligence (Main Orchestrator)
  ```

  `PrismaticQualityIntelligence.TaskSupervisor` starts before the orchestrator, which runs
  every quality-gate run under it with `Task.Supervisor.async_nolink/2` so that a run of up
  to about ten minutes never blocks the orchestrator's mailbox (#2126). On shutdown the
  orchestrator stops first; the task supervisor then terminates any run still in flight.
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    Logger.info("[QualityIntelligence] Starting Quality Intelligence Application...")

    opts = [strategy: :one_for_one, name: PrismaticQualityIntelligence.Supervisor]

    case Supervisor.start_link(children(), opts) do
      {:ok, pid} ->
        Logger.info("[QualityIntelligence] Application started successfully")
        emit_telemetry(:started, %{pid: inspect(pid)})
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[QualityIntelligence] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @doc """
  The child specs started under `PrismaticQualityIntelligence.Supervisor`, in start order.

  `PrismaticQualityIntelligence.TaskSupervisor` comes before the orchestrator, which starts
  every gate run under it and reaps it for orphans when its subsystems initialize.
  """
  @spec children() :: [Supervisor.child_spec() | {module(), term()}]
  def children do
    [
      # Start subsystems first (dependencies)
      {PrismaticQualityIntelligence.ThreeNLCore, []},
      {PrismaticQualityIntelligence.EvolutionEngine, []},
      {PrismaticQualityIntelligence.HealingEngine, []},
      {PrismaticQualityIntelligence.GitLabSync, []},
      # Gate runs (heal, GitLab sync) execute here, off the orchestrator's process.
      {Task.Supervisor, name: PrismaticQualityIntelligence.TaskSupervisor},
      # Main orchestrator last (depends on subsystems)
      {PrismaticQualityIntelligence, []}
    ]
  end

  @impl true
  @spec stop(map() | term()) :: term()
  def stop(_state) do
    Logger.info("[QualityIntelligence] Stopping Quality Intelligence Application...")
    emit_telemetry(:stopped, %{})
    :ok
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_quality_intelligence, :application, event],
      measurements,
      %{module: __MODULE__}
    )
  end
end
