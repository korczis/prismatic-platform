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

  Returns a map with supervisor status and children information.
  Handles the case where the supervisor is not running gracefully.
  """
  @spec status() :: map()
  def status do
    case Process.whereis(__MODULE__) do
      nil ->
        %{supervisor: :not_running, children: []}

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          try do
            children = Supervisor.which_children(__MODULE__)

            %{
              supervisor: :running,
              children:
                Enum.map(children, fn {id, child_pid, type, _modules} ->
                  %{
                    id: id,
                    pid: child_pid,
                    type: type,
                    status:
                      if(is_pid(child_pid) and Process.alive?(child_pid),
                        do: :running,
                        else: :stopped
                      )
                  }
                end)
            }
          catch
            :exit, _ -> %{supervisor: :not_running, children: []}
          end
        else
          %{supervisor: :not_running, children: []}
        end
    end
  end
end
