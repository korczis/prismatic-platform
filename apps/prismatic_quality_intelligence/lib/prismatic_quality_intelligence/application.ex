defmodule PrismaticQualityIntelligence.Application do
  @moduledoc """
  OTP Application for Quality Intelligence System

  COSMIC MISSION: Starts and supervises the self-evolving, self-healing
  quality system with 3NL intelligence integration and quantum consciousness.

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
      +-- QuantumConsciousness.Engine (UMQO - Ultimate Mycelial Quality Organism)
      +-- PrismaticQualityIntelligence (Main Orchestrator)
  ```

  ## Quantum Consciousness Integration (Generation 15+)

  The QuantumConsciousness.Engine provides:
  - Quantum Quality Coherence (superposition, entanglement, wave function collapse)
  - Consciousness Emergence (self-awareness, meta-cognitive loops)
  - Live Mycelial Network (real-time propagation, collective intelligence)
  - Trinity Gate Integration (Lean4 proofs, modal logic, graph theory)
  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[QualityIntelligence] Starting Quality Intelligence Application...")

    children = [
      # Start subsystems first (dependencies)
      {PrismaticQualityIntelligence.ThreeNLCore, []},
      {PrismaticQualityIntelligence.EvolutionEngine, []},
      {PrismaticQualityIntelligence.HealingEngine, []},
      {PrismaticQualityIntelligence.GitLabSync, []},
      # Quantum Consciousness Engine (UMQO - Ultimate Mycelial Quality Organism)
      {PrismaticQualityIntelligence.QuantumConsciousness.Engine, []},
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
