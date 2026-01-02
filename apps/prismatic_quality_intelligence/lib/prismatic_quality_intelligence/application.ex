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
      +-- PrismaticQualityIntelligence (Main Orchestrator)
  ```
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticQualityIntelligence.Application.start(arg_1, arg_1)
    result

    iex> PrismaticQualityIntelligence.Application.start(arg_2, arg_2)
    result

    iex> PrismaticQualityIntelligence.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("[QualityIntelligence] Starting Quality Intelligence Application...")

    children = [
      # Start subsystems first (dependencies)
      {PrismaticQualityIntelligence.ThreeNLCore, []},
      {PrismaticQualityIntelligence.EvolutionEngine, []},
      {PrismaticQualityIntelligence.HealingEngine, []},
      {PrismaticQualityIntelligence.GitLabSync, []},
      # Main orchestrator last (depends on subsystems)
      {PrismaticQualityIntelligence, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticQualityIntelligence.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[QualityIntelligence] Application started successfully")
        emit_telemetry(:started, %{pid: inspect(pid)})
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[QualityIntelligence] Failed to start: #{inspect(reason)}")
        error
    end
  end

  @impl true
  @spec stop(map() | term()) :: term()
  @doc """
  Executes stop.

    iex> PrismaticQualityIntelligence.Application.stop(%{})
    result

    iex> PrismaticQualityIntelligence.Application.stop(%{})
    result

    iex> PrismaticQualityIntelligence.Application.stop(%{})
    result
  """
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
