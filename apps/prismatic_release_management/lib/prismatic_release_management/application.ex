defmodule PrismaticReleaseManagement.Application do
  @moduledoc """
  OTP Application for release management infrastructure.

  Provides supervision tree for release coordination, version management,
  changelog generation, quality gates, and Git operations.
  """
  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for process tracking
      {Registry, keys: :unique, name: PrismaticReleaseManagement.Registry},

      # Core supervisor
      PrismaticReleaseManagement.Supervisor,

      # Telemetry for metrics
      PrismaticReleaseManagement.Telemetry
    ]

    opts = [strategy: :one_for_one, name: PrismaticReleaseManagement.Application]
    Supervisor.start_link(children, opts)
  end

  @doc """
  Get comprehensive health status of the release management system.

  ## Returns

  * `{:ok, health}` - System health information
  * `{:error, reason}` - Health check failure

  ## Examples

      iex> {:ok, health} = PrismaticReleaseManagement.Application.health_check()
      iex> health.status
      :healthy

  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    try do
      supervisor_status = check_supervisor_status()
      process_info = get_process_info()

      status = determine_overall_status(supervisor_status, process_info)

      health = %{
        status: status,
        timestamp: DateTime.utc_now(),
        supervisor: supervisor_status,
        processes: process_info,
        uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
      }

      {:ok, health}
    rescue
      error ->
        Logger.error("Health check failed: #{inspect(error)}")
        {:error, {:health_check_failed, error}}
    end
  end

  @doc """
  Quick health check for monitoring systems.

  ## Returns

  * `:ok` - System is healthy
  * `:error` - System has issues

  """
  @spec quick_health_check() :: :ok | :error
  def quick_health_check do
    case health_check() do
      {:ok, %{status: :healthy}} -> :ok
      _ -> :error
    end
  end

  # Private helper functions

  @spec check_supervisor_status() :: map()
  defp check_supervisor_status do
    try do
      case Supervisor.which_children(PrismaticReleaseManagement.Supervisor) do
        children when is_list(children) ->
          %{
            status: :healthy,
            children_count: length(children),
            children: Enum.map(children, &format_child_info/1)
          }
        _ ->
          %{status: :unhealthy, reason: :supervisor_not_responding}
      end
    catch
      :exit, reason ->
        %{status: :unhealthy, reason: {:supervisor_exit, reason}}
    end
  end

  @spec format_child_info({term(), pid() | :undefined, atom(), [module()]}) :: map()
  defp format_child_info({id, pid, type, modules}) do
    %{
      id: id,
      pid: pid,
      type: type,
      modules: modules,
      alive: is_pid(pid) and Process.alive?(pid)
    }
  end

  @spec get_process_info() :: map()
  defp get_process_info do
    %{
      total_processes: :erlang.system_info(:process_count),
      memory_usage: :erlang.memory(:total),
      registered_count: length(Process.registered())
    }
  end

  @spec determine_overall_status(map(), map()) :: :healthy | :degraded | :unhealthy
  defp determine_overall_status(supervisor_status, process_info) do
    cond do
      supervisor_status.status == :unhealthy ->
        :unhealthy

      process_info.total_processes > 1_000_000 ->
        :degraded

      supervisor_status.status == :healthy ->
        :healthy

      true ->
        :degraded
    end
  end
end