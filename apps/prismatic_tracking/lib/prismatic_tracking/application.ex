defmodule PrismaticTracking.Application do
  @moduledoc """
  Main application supervisor for the Passive Tracking Detection System.

  Manages the supervision tree for all tracking detection components
  including the detection engine, fingerprint collectors, privacy analyzers,
  and OSINT risk calculators.
  """

  use Application

  alias PrismaticTracking.DetectionEngine
  alias PrismaticTracking.Telemetry

  @impl true
  def start(_type, _args) do
    children = [
      # Telemetry supervision
      Telemetry,

      # Core detection engine
      {DetectionEngine, []},

      # Session management
      {Registry, keys: :unique, name: PrismaticTracking.SessionRegistry},
      {DynamicSupervisor, name: PrismaticTracking.SessionSupervisor, strategy: :one_for_one},

      # Analytics and storage
      PrismaticTracking.Analytics.Engine,
      PrismaticTracking.Storage.Manager
    ]

    opts = [strategy: :one_for_one, name: PrismaticTracking.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def prep_stop(_state) do
    # Cleanup any active sessions
    PrismaticTracking.DetectionEngine.cleanup_all_sessions()
    :ok
  end
end
