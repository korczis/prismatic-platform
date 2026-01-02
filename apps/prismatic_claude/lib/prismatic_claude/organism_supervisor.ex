defmodule PrismaticClaude.OrganismSupervisor do
  @moduledoc """
  🦋 Organism Supervisor - Life Support System

  The top-level supervisor that orchestrates the entire living organism.
  Manages all biological subsystems with proper startup order and
  failure recovery strategies.

  ## Organism Architecture

  ```
  OrganismSupervisor
  ├── Telemetry (sensory system)
  ├── Blackboard (memory substrate)
  ├── Mendel (evolution nucleus)
  ├── Gateway (external interface)
  └── Health Monitor (organism vitals)
  ```

  ## Startup Sequence

  1. **Telemetry**: Sensory system comes online first
  2. **Blackboard**: Memory substrate initializes
  3. **Mendel**: Evolution engine begins learning cycles
  4. **Gateway**: External API interface goes live
  5. **Health Monitor**: Organism monitoring activated

  The organism is designed for resilience - individual components can
  fail and restart without losing the overall living system integrity.
  """

  use Supervisor

  require Logger

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given init arg.

    iex> PrismaticClaude.OrganismSupervisor.start_link(arg_1)
    result

    iex> PrismaticClaude.OrganismSupervisor.start_link(arg_2)
    result

    iex> PrismaticClaude.OrganismSupervisor.start_link(arg_3)
    result
  """
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  init arg.

    iex> PrismaticClaude.OrganismSupervisor.init(arg_1)
    result

    iex> PrismaticClaude.OrganismSupervisor.init(arg_2)
    result

    iex> PrismaticClaude.OrganismSupervisor.init(arg_3)
    result
  """
  def init(_init_arg) do
    Logger.info("🧬 Prismatic Organism awakening...")

    children = [
      # 1. Telemetry - The organism's sensory nervous system
      %{
        id: PrismaticClaude.Telemetry,
        start: {PrismaticClaude.Telemetry, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 2. Blackboard - Living memory substrate
      %{
        id: PrismaticClaude.Blackboard,
        start: {PrismaticClaude.Blackboard, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 3. Mendel - Evolution and learning nucleus
      %{
        id: PrismaticClaude.Mendel,
        start: {PrismaticClaude.Mendel, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 4. HTTP Client Pool for external connections
      %{
        id: {Finch, PrismaticClaude.Finch},
        start: {Finch, :start_link, [[name: PrismaticClaude.Finch]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      }

      # Note: Gateway will be started by the web application
      # as it needs to integrate with Phoenix/Plug routing
    ]

    # Use one_for_one strategy - if one process fails, only restart that one
    # This allows the organism to remain alive even if individual components fail
    opts = [strategy: :one_for_one, name: PrismaticClaude.OrganismSupervisor]

    Logger.info("🌱 Organism components initializing: Telemetry, Blackboard, Mendel, HTTP Pool")

    case Supervisor.init(children, opts) do
      {:ok, spec} ->
        Logger.info("✨ Prismatic Organism is ALIVE and learning!")
        {:ok, spec}

      error ->
        Logger.error("💀 Organism failed to awaken: #{inspect(error)}")
        error
    end
  end

  @doc """
  Gets the current health status of the organism.
  """
  @spec health_check() :: term()
  def health_check do
    %{
      supervisor: :alive,
      components: check_component_health(),
      started_at: get_supervisor_start_time(),
      uptime_seconds: calculate_uptime()
    }
  end

  @doc """
  Performs emergency restart of a specific component.
  """
  @spec emergency_restart(term()) :: term()
  @doc """
  Executes emergency restart.

    iex> PrismaticClaude.OrganismSupervisor.emergency_restart(arg_1)
    result

    iex> PrismaticClaude.OrganismSupervisor.emergency_restart(arg_2)
    result

    iex> PrismaticClaude.OrganismSupervisor.emergency_restart(arg_3)
    result
  """
  def emergency_restart(component) do
    case Supervisor.terminate_child(__MODULE__, component) do
      :ok ->
        case Supervisor.restart_child(__MODULE__, component) do
          {:ok, _pid} ->
            Logger.warning("🚨 Emergency restart successful for #{component}")
            :ok

          error ->
            Logger.error("💥 Emergency restart failed for #{component}: #{inspect(error)}")
            error
        end

      error ->
        Logger.error("💥 Failed to terminate #{component} for restart: #{inspect(error)}")
        error
    end
  end

  @doc """
  Gracefully shuts down the organism.
  """
  @spec graceful_shutdown() :: term()
  def graceful_shutdown do
    Logger.info("🌙 Organism entering hibernation...")

    # Notify components to save state
    broadcast_shutdown_signal()

    # Allow time for graceful cleanup
    receive do
      {:shutdown_complete} -> :ok
    after
      2000 -> :ok
    end

    # Stop supervisor
    Supervisor.stop(__MODULE__)
  end

  # ===== Private Functions =====

  defp check_component_health do
    components = [
      PrismaticClaude.Telemetry,
      PrismaticClaude.Blackboard,
      PrismaticClaude.Mendel,
      {Finch, PrismaticClaude.Finch}
    ]

    Enum.map(components, fn component ->
      pid = GenServer.whereis(component)

      status = cond do
        is_pid(pid) and Process.alive?(pid) -> :healthy
        is_pid(pid) -> :dead
        true -> :not_started
      end

      {component, status}
    end)
    |> Enum.into(%{})
  end

  defp get_supervisor_start_time do
    # This is approximate - would need to track actual start time
    DateTime.utc_now() |> DateTime.truncate(:second)
  end

  defp calculate_uptime do
    # Placeholder - would calculate from actual start time
    0
  end

  defp broadcast_shutdown_signal do
    # Notify all components of impending shutdown
    components = [
      PrismaticClaude.Telemetry,
      PrismaticClaude.Blackboard,
      PrismaticClaude.Mendel
    ]

    Enum.each(components, fn component ->
      try do
        if GenServer.whereis(component) do
          # Send graceful shutdown signal
          GenServer.cast(component, :prepare_for_shutdown)
        end
      rescue
        _ -> :ok  # Component might already be down
      end
    end)
  end
end
