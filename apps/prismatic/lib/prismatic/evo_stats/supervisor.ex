defmodule Prismatic.EvoStats.Supervisor do
  @moduledoc """
  Supervisor for the EvoStats system - unified Monte Carlo + Genetics coordination.

  Supervises:
  - Coordinator: Main GenServer coordinating MC + Genetics operations
  - FitnessLandscape: ETS-backed fitness cache with spatial indexing
  - TelemetryBridge: Unified telemetry for both systems
  - SimulationSupervisor: DynamicSupervisor for simulation workers
  """

  use Supervisor

  require Logger

  @type start_opt :: {:name, atom()} | {:config, map()}

  @doc """
  Starts the EvoStats supervisor.

  ## Options

    * `:name` - The name to register the supervisor under (default: `__MODULE__`)
    * `:config` - Configuration map for child processes

  ## Examples

      iex> Prismatic.EvoStats.Supervisor.start_link([])
      {:ok, pid}

      iex> Prismatic.EvoStats.Supervisor.start_link(config: %{population_size: 100})
      {:ok, pid}
  """
  @spec start_link([start_opt()]) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    config = Keyword.get(opts, :config, %{})

    children = [
      # Telemetry bridge must start first for event handling
      {Prismatic.EvoStats.TelemetryBridge, config: config},

      # Fitness landscape cache
      {Prismatic.EvoStats.FitnessLandscape, config: config},

      # Main coordinator
      {Prismatic.EvoStats.Coordinator, config: config},

      # Dynamic supervisor for simulation workers
      {DynamicSupervisor,
       strategy: :one_for_one,
       name: Prismatic.EvoStats.SimulationSupervisor,
       max_restarts: 100,
       max_seconds: 60}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end

  @doc """
  Returns the child specification for use in parent supervisors.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 5000
    }
  end

  @doc """
  Performs a health check on all EvoStats subsystems.

  Returns a map with health status for each component.
  """
  @spec health_check() :: %{
          coordinator: :healthy | :unhealthy | :not_running,
          fitness_landscape: :healthy | :unhealthy | :not_running,
          telemetry_bridge: :healthy | :unhealthy | :not_running,
          simulation_supervisor: :healthy | :unhealthy | :not_running
        }
  def health_check do
    %{
      coordinator: check_process(Prismatic.EvoStats.Coordinator),
      fitness_landscape: check_process(Prismatic.EvoStats.FitnessLandscape),
      telemetry_bridge: check_process(Prismatic.EvoStats.TelemetryBridge),
      simulation_supervisor: check_process(Prismatic.EvoStats.SimulationSupervisor)
    }
  end

  @doc """
  Returns true if all EvoStats subsystems are healthy.
  """
  @spec healthy?() :: boolean()
  def healthy? do
    health_check()
    |> Map.values()
    |> Enum.all?(&(&1 == :healthy))
  end

  @doc """
  Returns the count of active simulation workers.
  """
  @spec active_simulations() :: non_neg_integer()
  def active_simulations do
    case Process.whereis(Prismatic.EvoStats.SimulationSupervisor) do
      nil -> 0
      _pid -> DynamicSupervisor.count_children(Prismatic.EvoStats.SimulationSupervisor).active
    end
  end

  # Private helpers

  defp check_process(name) do
    case Process.whereis(name) do
      nil -> :not_running
      pid -> if Process.alive?(pid), do: :healthy, else: :unhealthy
    end
  end
end
