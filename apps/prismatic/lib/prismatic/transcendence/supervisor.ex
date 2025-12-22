defmodule Prismatic.Transcendence.Supervisor do
  @moduledoc """
  TRANSCENDENCE SUPERVISOR - Orchestrates all transcendence measurement components

  This supervisor manages the transcendence measurement subsystem, ensuring
  fault-tolerant operation of metrics collection and dashboard services.

  ## Supervised Children

  1. **Prismatic.Transcendence.Metrics** - Core metrics collector
  2. **Prismatic.Transcendence.Dashboard** - Real-time dashboard

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child fails, only that child restarts.
  This ensures metrics collection and dashboard operate independently.

  ## Usage

  Started automatically by Prismatic.Application when enabled:

      # In application.ex
      {Prismatic.Transcendence.Supervisor, []}

  Manual start:

      {:ok, pid} = Prismatic.Transcendence.Supervisor.start_link([])

  """

  use Supervisor
  require Logger

  @doc """
  Start the Transcendence Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    Logger.info("[Transcendence.Supervisor] Initializing transcendence measurement system")

    children = [
      # Core metrics collector
      {Prismatic.Transcendence.Metrics, Keyword.get(opts, :metrics_opts, [])},

      # Real-time dashboard
      {Prismatic.Transcendence.Dashboard, Keyword.get(opts, :dashboard_opts, [])}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Get status of all supervised children.
  """
  @spec status() :: list()
  def status do
    Supervisor.which_children(__MODULE__)
    |> Enum.map(fn {id, pid, type, _modules} ->
      %{
        id: id,
        pid: pid,
        type: type,
        status: if(is_pid(pid), do: :running, else: :stopped)
      }
    end)
  end

  @doc """
  Check if transcendence system is healthy.
  """
  @spec healthy?() :: boolean()
  def healthy? do
    status()
    |> Enum.all?(fn child -> child.status == :running end)
  end
end
