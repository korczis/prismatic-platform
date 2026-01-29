defmodule PrismaticEvil.Application do
  @moduledoc """
  OTP Application for Prismatic Evil - Dark Epistemic Research Framework.

  Manages supervised processes for:
  - Pattern detection engines
  - Research simulation coordinators
  - Countermeasure systems
  - Audit and monitoring
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    # Start with minimal children - only modules that exist
    # TODO: Implement missing modules (Research.Coordinator, PatternCache, Audit, BlackboardBridge)
    children = [
      # Pattern Detection Registry
      {Registry, keys: :unique, name: PrismaticEvil.PatternRegistry},

      # Pattern Analysis Pool
      {Task.Supervisor, name: PrismaticEvil.AnalysisSupervisor}
    ]

    Logger.warning("[PrismaticEvil] Starting with minimal supervision tree - some modules not yet implemented")

    opts = [strategy: :one_for_one, name: PrismaticEvil.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
