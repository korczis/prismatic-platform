defmodule PrismaticMetaRegistry.Application do
  @moduledoc """
  OTP Application for PrismaticMetaRegistry.

  Supervision tree (one_for_one):
  - MetaRegistry (GenServer) — creates ETS tables, discovers all entities at boot,
    refreshes every 5 minutes. Must start AFTER child registries are running.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticMetaRegistry] Starting unified meta-registry...")

    children = [
      PrismaticMetaRegistry.MetaRegistry
    ]

    opts = [strategy: :one_for_one, name: PrismaticMetaRegistry.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
