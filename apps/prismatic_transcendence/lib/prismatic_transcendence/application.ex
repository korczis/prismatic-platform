defmodule PrismaticTranscendence.Application do
  @moduledoc """
  OTP Application for L4 Transcendence Engine.

  Provides autonomous quality paradigm evolution, temporal coherence analysis,
  and semantic entropy calculation for ARCHER SUPREME operations.

  ## Supervision Tree

      PrismaticTranscendence.Application
      └── PrismaticTranscendence.QualityParadigmEvolver (GenServer)

  ## Usage

  The application starts automatically as part of the umbrella.
  You can interact with it via:

      # Get transcendence status
      PrismaticTranscendence.QualityParadigmEvolver.get_transcendence_status()

      # Discover new quality dimensions
      PrismaticTranscendence.QualityParadigmEvolver.discover_dimensions()

  Classification: L4 TRANSCENDENCE - ARCHER SUPREME Authority
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("🚀 L4 TRANSCENDENCE ENGINE: Starting...")

    children = [
      # Quality Paradigm Evolver - core transcendence engine
      PrismaticTranscendence.QualityParadigmEvolver
    ]

    opts = [strategy: :one_for_one, name: PrismaticTranscendence.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("✅ L4 TRANSCENDENCE ENGINE: Started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("❌ L4 TRANSCENDENCE ENGINE: Failed to start - #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("🛑 L4 TRANSCENDENCE ENGINE: Shutting down...")
    :ok
  end
end
