defmodule PrismaticCore.Application do
  @moduledoc """
  The PrismaticCore Application.

  This application provides core functionality shared across all Prismatic Platform applications.
  It sets up essential services and supervision trees for shared components.
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticCore Application")

    # Initialize JWT blacklist table
    PrismaticCore.Auth.JWT.init_blacklist_table()

    children = [
      # Core registry for shared processes
      {Registry, keys: :unique, name: PrismaticCore.Registry},

      # Feature flags system (must start before MCP services)
      PrismaticCore.FeatureFlags

      # Note: Telemetry and Config modules will be added when implemented
      # PrismaticCore.Telemetry.Supervisor,
      # PrismaticCore.Config.Manager,
      # {ETS, name: PrismaticCore.Cache, read_concurrency: true, write_concurrency: true}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCore.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticCore Application")
    :ok
  end

  @doc """
  Returns the process registry for PrismaticCore.
  """
  @spec registry() :: Registry.registry()
  def registry, do: PrismaticCore.Registry

  @doc """
  Returns the shared cache name.
  """
  @spec cache() :: atom()
  def cache, do: PrismaticCore.Cache

  @doc """
  Returns the supervisor for PrismaticCore.
  """
  @spec supervisor() :: Supervisor.supervisor()
  def supervisor, do: PrismaticCore.Supervisor
end