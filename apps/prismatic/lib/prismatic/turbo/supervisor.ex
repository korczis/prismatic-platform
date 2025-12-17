defmodule Prismatic.Turbo.Supervisor do
  @moduledoc """
  Supervisor for Turbo Intelligence Engine subsystem.
  """

  use Supervisor
  require Logger

  @doc """
  Starts the Turbo Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("[Turbo.Supervisor] Starting Turbo Intelligence subsystem")

    children = [
      {Prismatic.Turbo.Engine, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the status of all Turbo children.
  """
  @spec status() :: map()
  def status do
    children = Supervisor.which_children(__MODULE__)

    %{
      supervisor: :running,
      children:
        Enum.map(children, fn {id, pid, type, _modules} ->
          %{
            id: id,
            pid: pid,
            type: type,
            status: if(is_pid(pid) and Process.alive?(pid), do: :running, else: :stopped)
          }
        end)
    }
  rescue
    _ -> %{supervisor: :not_running, children: []}
  end
end
