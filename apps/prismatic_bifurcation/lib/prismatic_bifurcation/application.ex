defmodule PrismaticBifurcation.Application do
  @moduledoc """
  OTP Application for Prismatic Bifurcation Engine.

  Provides supervision tree and application lifecycle management
  for the bifurcation detection system.
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticBifurcation.Application.start(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Application.start(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Registry for detector processes
      {Registry, keys: :unique, name: PrismaticBifurcation.DetectorRegistry},

      # Dynamic supervisor for monitor processes
      {DynamicSupervisor,
       name: PrismaticBifurcation.MonitorSupervisor,
       strategy: :one_for_one,
       max_children: 1000},

      # Engine supervisor for detector pools
      PrismaticBifurcation.Engine.Supervisor,

      # Optional: Telemetry supervisor if telemetry is configured
      {Task.Supervisor, name: PrismaticBifurcation.TaskSupervisor}
    ]

    # Add blackboard adapter if available
    children = if blackboard_available?() do
      children ++ [PrismaticBifurcation.BlackboardAdapter]
    else
      children
    end

    opts = [strategy: :one_for_one, name: PrismaticBifurcation.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  @spec stop(map() | term()) :: term()
  @doc """
  Executes stop.

iex> PrismaticBifurcation.Application.stop(%{})
    result

iex> PrismaticBifurcation.Application.stop(%{})
    result

iex> PrismaticBifurcation.Application.stop(%{})
    result
  """
  def stop(_state) do
    # Cleanup any persistent state
    cleanup_persistent_state()
    :ok
  end

  # Private helper functions

  defp blackboard_available? do
    Code.ensure_loaded?(PrismaticBlackboard)
  end

  defp cleanup_persistent_state do
    # Cleanup ETS tables, close files, etc.
    :ok
  end
end