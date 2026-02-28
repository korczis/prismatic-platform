defmodule Prismatic.Autonomous.Supervisor do
  @moduledoc """
  Supervisor for the Autonomous Development System.

  Manages the lifecycle of all autonomous development components:
  - DevelopmentEngine - Core autonomous code generation
  - CodeGenerator - AST-level code synthesis
  - TestGenerator - Automatic test generation
  - EvolutionCoordinator - MENDEL-based evolution
  - LearningMemoryServer - Pattern learning and memory

  ## Architecture

  ```
  Autonomous.Supervisor (strategy: :one_for_one)
  |
  +-- DevelopmentEngine (main autonomous engine)
  |
  +-- EvolutionCoordinator (MENDEL genetic evolution)
  |
  +-- LearningMemoryServer (persistent pattern memory)
  ```
  """

  use Supervisor
  require Logger

  @doc """
  Starts the Autonomous Development Supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      # Core Development Engine
      {Prismatic.Autonomous.DevelopmentEngine, Keyword.get(opts, :engine_opts, [])},

      # Evolution Coordinator for MENDEL-based improvement
      {Prismatic.Autonomous.EvolutionCoordinator, Keyword.get(opts, :evolution_opts, [])},

      # Learning Memory Server for persistent pattern learning
      {Prismatic.Autonomous.LearningMemoryServer, Keyword.get(opts, :learning_opts, [])}
    ]

    Logger.info("[Autonomous.Supervisor] Starting autonomous development system")

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the status of all autonomous components.
  """
  @spec status() :: {:ok, map()} | {:error, term()}
  def status do
    children = Supervisor.which_children(__MODULE__)

    statuses =
      Enum.map(children, fn {id, pid, _type, _modules} ->
        status =
          if is_pid(pid) and Process.alive?(pid) do
            :running
          else
            :not_running
          end

        {id, %{pid: pid, status: status}}
      end)

    {:ok,
     %{
       supervisor: __MODULE__,
       children: Map.new(statuses),
       uptime: get_uptime()
     }}
  rescue
    e -> {:error, e}
  end

  defp get_uptime do
    case Process.whereis(__MODULE__) do
      nil ->
        0

      pid ->
        case Process.info(pid, :start_time) do
          {:start_time, start_time} ->
            System.monotonic_time(:second) - start_time

          _ ->
            0
        end
    end
  end
end
