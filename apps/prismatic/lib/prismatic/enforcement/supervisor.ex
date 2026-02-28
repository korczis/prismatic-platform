defmodule Prismatic.Enforcement.Supervisor do
  @moduledoc """
  Enforcement System Supervisor

  "TOHLE SE JIZ NESMI NIKDY STAT" - ABSOLUTE ENFORCEMENT System Supervisor

  Supervises all enforcement components with restart strategies that ensure
  the platform is always protected.

  ## Supervised Children

  1. **AbsoluteEnforcement** - Main coordination and health monitoring
  2. **MigrationGuard** - Migration protection (never block startup)
  3. **MCPProtector** - MCP circuit breakers and fallbacks
  4. **TelemetryGuardian** - Telemetry handler enforcement
  5. **HotReloadCoordinator** - Zero-downtime fix deployment

  ## Supervision Strategy

  - **:rest_for_one** - If a critical component fails, restart it and
    all components started after it to ensure proper initialization order
  - All children are **:permanent** - always restart on failure
  - Max restarts: 10 in 60 seconds (allows for transient failures)

  ## Usage

      # Start supervisor (typically in Application.start)
      Prismatic.Enforcement.Supervisor.start_link([])

      # Check overall health
      Prismatic.Enforcement.AbsoluteEnforcement.health_check()
  """

  use Supervisor
  require Logger

  @doc """
  Starts the Enforcement System Supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    Logger.info("[Enforcement.Supervisor] Starting ABSOLUTE ENFORCEMENT system")
    Logger.info("[Enforcement.Supervisor] 'TOHLE SE JIZ NESMI NIKDY STAT' - ENFORCED")

    children = [
      # Start in dependency order
      {Prismatic.Enforcement.MigrationGuard, []},
      {Prismatic.Enforcement.MCPProtector, []},
      {Prismatic.Enforcement.TelemetryGuardian, []},
      {Prismatic.Enforcement.HotReloadCoordinator, []},
      # AbsoluteEnforcement last - depends on all others
      {Prismatic.Enforcement.AbsoluteEnforcement, []}
    ]

    # rest_for_one: if a child fails, restart it and all children started after it
    opts = [
      strategy: :rest_for_one,
      max_restarts: 10,
      max_seconds: 60
    ]

    Supervisor.init(children, opts)
  end

  @doc """
  Get the status of all enforcement children.
  """
  @spec children_status() :: list()
  def children_status do
    Supervisor.which_children(__MODULE__)
    |> Enum.map(fn {id, pid, type, modules} ->
      %{
        id: id,
        pid: pid,
        type: type,
        modules: modules,
        status: if(is_pid(pid), do: :running, else: :not_running)
      }
    end)
  end

  @doc """
  Restart a specific enforcement child.
  """
  @spec restart_child(atom()) :: {:ok, pid()} | {:error, term()}
  def restart_child(child_id) do
    case Supervisor.terminate_child(__MODULE__, child_id) do
      :ok ->
        Supervisor.restart_child(__MODULE__, child_id)

      {:error, reason} ->
        {:error, reason}
    end
  end
end
