defmodule PrismaticSupervisor.Application do
  @moduledoc """
  OTP Application for PrismaticSupervisor.

  Starts the compositional supervision tree with:
  1. AppRegistry - ETS-backed application registry
  2. DomainSupervisor - Domain group management
  3. HealthMonitor - Periodic health monitoring

  The supervision tree uses `:rest_for_one` strategy so that
  if the registry crashes, domain supervisor and health monitor
  are also restarted (they depend on the registry).
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    Logger.info("[PrismaticSupervisor] Starting compositional supervision system...")

    children = [
      {PrismaticSupervisor.AppRegistry, []},
      {PrismaticSupervisor.DomainSupervisor, []},
      {PrismaticSupervisor.HealthMonitor, health_monitor_opts()},
      {PrismaticSupervisor.PlatformCoordinator, []}
    ]

    opts = [strategy: :rest_for_one, name: PrismaticSupervisor.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticSupervisor] Supervision system started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error(
          "[PrismaticSupervisor] Failed to start supervision system: #{inspect(reason)}"
        )

        error
    end
  end

  @impl true
  @spec stop(term()) :: :ok
  def stop(_state) do
    Logger.info("[PrismaticSupervisor] Stopping compositional supervision system...")
    :ok
  end

  @spec health_monitor_opts() :: keyword()
  defp health_monitor_opts do
    interval =
      Application.get_env(:prismatic_supervisor, :health_check_interval, 30_000)

    enabled =
      Application.get_env(:prismatic_supervisor, :health_monitor_enabled, true)

    [interval: interval, enabled: enabled]
  end
end
