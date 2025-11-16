defmodule Prismatic.Mendel.Supervisor do
  @moduledoc """
  🧬 Mendel Supervisor - Orchestrates the Mendel Engine Ecosystem

  Supervises all Mendel subsystems with fault tolerance and automatic recovery.
  Implements the "let it crash" philosophy while maintaining system coherence.

  ## Supervised Processes

  1. **Mendel Engine** - Main coordination GenServer
  2. **MCP Registry** - Tool discovery and capability mapping
  3. **MCP Dispatcher** - Tool execution with retry logic
  4. **Health Monitor** - Circuit breakers and system health
  5. **Telemetry Reporter** - Metrics collection and reporting

  ## Supervision Strategy

  - **Strategy**: `:one_for_one` - Independent failure isolation
  - **Restart**: `:permanent` - Always restart crashed processes
  - **Shutdown**: `:infinity` - Allow graceful shutdown
  - **Max Restarts**: 5 in 60 seconds - Circuit breaker on repeated failures

  ## Integration Points

  - **Blackboard**: Living memory substrate
  - **LLM Gateway**: Unified adapter interface
  - **PubSub**: Real-time coordination events
  - **Telemetry**: System observability
  """

  use Supervisor

  require Logger

  @doc """
  Start the Mendel supervision tree.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    Logger.info("🧬 Mendel Supervisor: Starting unified engine ecosystem")

    # Store supervisor start time for uptime calculation
    :persistent_term.put({__MODULE__, :start_time}, System.monotonic_time(:second))

    children = [
      # Core Mendel Engine
      {Prismatic.Mendel, opts},

      # MCP Integration Layer
      {Prismatic.Mendel.MCP.Registry, []},
      {Prismatic.Mendel.MCP.Dispatcher, []},

      # Health & Monitoring
      {Prismatic.Mendel.Health, []},
      {Prismatic.Mendel.Telemetry, []}
    ]

    # Supervision strategy: Independent failure isolation
    opts = [
      strategy: :one_for_one,
      max_restarts: 5,
      max_seconds: 60
    ]

    Supervisor.init(children, opts)
  end

  @doc """
  Get health status of all supervised processes.
  """
  @spec health_status() :: term()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    Enum.map(children, fn {id, pid, type, modules} ->
      status =
        if Process.alive?(pid) do
          try do
            case GenServer.call(pid, :health, 1000) do
              health when is_map(health) -> health.status
              _ -> :unknown
            end
          rescue
            _ -> :unknown
          end
        else
          :dead
        end

      %{
        id: id,
        pid: pid,
        type: type,
        modules: modules,
        status: status
      }
    end)
  end

  @doc """
  Restart a specific child process.
  """
  @spec restart_child(term()) :: term()
  def restart_child(child_id) do
    case Supervisor.terminate_child(__MODULE__, child_id) do
      :ok ->
        Supervisor.restart_child(__MODULE__, child_id)

      {:error, :not_found} ->
        {:error, :child_not_found}

      error ->
        error
    end
  end

  @doc """
  Get current supervision statistics.
  """
  @spec stats() :: term()
  def stats do
    children = Supervisor.which_children(__MODULE__)
    count_summary = Supervisor.count_children(__MODULE__)

    %{
      children: length(children),
      active: count_summary.active,
      supervisors: count_summary.supervisors,
      workers: count_summary.workers,
      specs: count_summary.specs,
      uptime_seconds: get_uptime_seconds(),
      restart_intensity: %{
        max_restarts: 5,
        max_seconds: 60
      }
    }
  end

  defp get_uptime_seconds do
    # Calculate supervisor uptime from stored start time
    case :persistent_term.get({__MODULE__, :start_time}, nil) do
      nil ->
        # Supervisor not yet initialized or start time not stored
        0

      start_time ->
        System.monotonic_time(:second) - start_time
    end
  end
end
