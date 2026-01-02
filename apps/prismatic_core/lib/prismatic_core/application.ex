defmodule PrismaticCore.Application do
  @moduledoc """
  The PrismaticCore Application.

  This application provides core functionality shared across all Prismatic Platform applications.
  It sets up essential services and supervision trees for shared components.

  ## Supervised Components

  - **Registry**: Core process registry for shared processes
  - **FeatureFlags**: Hierarchical feature flag system with hot-swap support
  - **RBAC**: Role-based access control with permission inheritance
  - **RateLimiter**: Sliding window rate limiting with multi-strategy support

  ## Startup Order

  Components are started in dependency order:
  1. Registry (foundation for other components)
  2. FeatureFlags (required by RBAC and RateLimiter)
  3. RBAC (authorization system)
  4. RateLimiter (rate limiting system)
  """

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  @doc """
  Executes start.

    iex> PrismaticCore.Application.start(arg_1, arg_1)
    result

    iex> PrismaticCore.Application.start(arg_2, arg_2)
    result

    iex> PrismaticCore.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("Starting PrismaticCore Application")

    # Initialize JWT blacklist table
    PrismaticCore.Auth.JWT.init_blacklist_table()

    # Initialize RBAC tables
    PrismaticCore.Auth.RBAC.init_rbac_tables()

    children = [
      # Core registry for shared processes
      {Registry, keys: :unique, name: PrismaticCore.Registry},

      # Feature flags system (must start before MCP services)
      PrismaticCore.FeatureFlags,

      # RBAC authorization system (depends on feature flags)
      PrismaticCore.Auth.RBAC,

      # Rate limiting system (depends on feature flags)
      PrismaticCore.Auth.RateLimiter

      # Note: Telemetry and Config modules will be added when implemented
      # PrismaticCore.Telemetry.Supervisor,
      # PrismaticCore.Config.Manager,
      # {ETS, name: PrismaticCore.Cache, read_concurrency: true, write_concurrency: true}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCore.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  @spec stop(term()) :: term()
  @doc """
  Executes stop.

    iex> PrismaticCore.Application.stop(%{})
    result

    iex> PrismaticCore.Application.stop(%{})
    result

    iex> PrismaticCore.Application.stop(%{})
    result
  """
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
