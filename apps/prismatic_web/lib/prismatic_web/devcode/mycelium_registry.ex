defmodule PrismaticWeb.Devcode.MyceliumRegistry do
  @moduledoc """
  MyceliumRegistry - DevCode worker discovery via Mycelium network.

  This module wraps `PrismaticAgents.Mycelium` for DevCode-specific worker discovery
  and coordination, providing a clean interface for LiveView components.

  ## Features

  - Worker discovery via Mycelium `find_agents/1`
  - Worker status tracking with real-time updates
  - Signal emission for task coordination
  - Graceful fallback when Mycelium unavailable

  ## Usage

      # Discover all DevCode workers
      {:ok, workers} = MyceliumRegistry.discover_workers()

      # Get specific worker status
      {:ok, status} = MyceliumRegistry.get_worker_status("worker_1")

      # Emit task signal
      :ok = MyceliumRegistry.emit_task_signal(:task_started, %{task_id: "task_1"})

  ## Integration

  This registry integrates with:
  - `PrismaticAgents.Mycelium` for agent discovery
  - `Prismatic.Mycelium.Signals` for coordination signals
  - `Phoenix.PubSub` for fallback communication
  """

  require Logger

  alias Phoenix.PubSub

  # DevCode worker capabilities for Mycelium discovery
  @worker_capabilities [:code_execution, :devcode, :llm_worker]
  @mycelium_topic "mycelium:devcode"

  @type worker_id :: String.t()
  @type worker_info :: %{
          id: worker_id(),
          status: :idle | :busy | :error,
          node: node(),
          started_at: DateTime.t(),
          current_task: String.t() | nil,
          capabilities: [atom()]
        }
  @type workers_map :: %{worker_id() => worker_info()}

  @doc """
  Discover all DevCode workers via Mycelium network.

  Returns a map of worker_id => worker_info for all discovered workers
  with DevCode capabilities.

  ## Examples

      {:ok, workers} = MyceliumRegistry.discover_workers()
      # => {:ok, %{"worker_1" => %{status: :idle, ...}, ...}}

      # When no workers found
      {:ok, %{}} = MyceliumRegistry.discover_workers()

  """
  @spec discover_workers() :: {:ok, workers_map()} | {:error, term()}
  def discover_workers do
    if mycelium_available?() do
      case PrismaticAgents.Mycelium.find_agents(@worker_capabilities) do
        {:ok, agent_ids} when is_list(agent_ids) ->
          workers = build_workers_map(agent_ids)
          {:ok, workers}

        {:ok, []} ->
          {:ok, %{}}

        {:error, reason} ->
          Logger.warning("MyceliumRegistry: Discovery failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.debug("MyceliumRegistry: Mycelium not available, returning empty workers")
      {:ok, %{}}
    end
  end

  @doc """
  Discover workers with specific capabilities.

  ## Examples

      {:ok, workers} = MyceliumRegistry.discover_workers_with_capabilities([:code_execution])

  """
  @spec discover_workers_with_capabilities([atom()]) :: {:ok, workers_map()} | {:error, term()}
  def discover_workers_with_capabilities(capabilities) when is_list(capabilities) do
    if mycelium_available?() do
      case PrismaticAgents.Mycelium.find_agents(capabilities) do
        {:ok, agent_ids} ->
          workers = build_workers_map(agent_ids)
          {:ok, workers}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, %{}}
    end
  end

  @doc """
  Get status of a specific worker.

  ## Examples

      {:ok, status} = MyceliumRegistry.get_worker_status("worker_1")
      # => {:ok, %{status: :idle, node: :node@host, ...}}

  """
  @spec get_worker_status(worker_id()) :: {:ok, worker_info()} | {:error, :not_found}
  def get_worker_status(worker_id) do
    case discover_workers() do
      {:ok, workers} ->
        case Map.get(workers, worker_id) do
          nil -> {:error, :not_found}
          info -> {:ok, info}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Emit a task-related signal via Mycelium network.

  ## Signal Types

  - `:task_started` - When a DevCode task begins execution
  - `:task_completed` - When a task completes successfully
  - `:task_failed` - When a task fails
  - `:worker_busy` - When a worker becomes busy
  - `:worker_idle` - When a worker becomes idle

  ## Examples

      :ok = MyceliumRegistry.emit_task_signal(:task_started, %{
        task_id: "task_123",
        worker_id: "worker_1",
        priority: :high
      })

  """
  @spec emit_task_signal(atom(), map()) :: :ok | {:error, term()}
  def emit_task_signal(signal_type, metadata) when is_atom(signal_type) and is_map(metadata) do
    enriched_metadata =
      metadata
      |> Map.put(:source, :devcode)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    if mycelium_signals_available?() do
      mycelium_signal = signal_type_to_mycelium(signal_type)
      strength = signal_strength(signal_type)

      Prismatic.Mycelium.Signals.emit(mycelium_signal, strength, enriched_metadata)
    else
      # Fallback to PubSub
      PubSub.broadcast(Prismatic.PubSub, @mycelium_topic, {:task_signal, signal_type, enriched_metadata})
    end
  end

  @doc """
  Emit a workspace-related signal via Mycelium network.

  ## Signal Types

  - `:workspace_online` - When DevCode workspace becomes active
  - `:workspace_offline` - When DevCode workspace disconnects

  ## Examples

      :ok = MyceliumRegistry.emit_workspace_signal(:workspace_online, %{
        session_id: "session_123",
        node: node()
      })

  """
  @spec emit_workspace_signal(atom(), map()) :: :ok | {:error, term()}
  def emit_workspace_signal(signal_type, metadata) when is_atom(signal_type) and is_map(metadata) do
    enriched_metadata =
      metadata
      |> Map.put(:source, :devcode_workspace)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    if mycelium_signals_available?() do
      mycelium_signal = workspace_signal_to_mycelium(signal_type)
      Prismatic.Mycelium.Signals.emit(mycelium_signal, :moderate, enriched_metadata)
    else
      PubSub.broadcast(Prismatic.PubSub, @mycelium_topic, {:workspace_signal, signal_type, enriched_metadata})
    end
  end

  @doc """
  Get network statistics from Mycelium.

  ## Examples

      {:ok, stats} = MyceliumRegistry.network_stats()

  """
  @spec network_stats() :: {:ok, map()} | {:error, term()}
  def network_stats do
    if mycelium_available?() do
      PrismaticAgents.Mycelium.network_stats()
    else
      {:ok, %{total_agents: 0, active_connections: 0, message_count: 0}}
    end
  end

  @doc """
  Check if Mycelium network is available.
  """
  @spec mycelium_available?() :: boolean()
  def mycelium_available? do
    Code.ensure_loaded?(PrismaticAgents.Mycelium) and
      function_exported?(PrismaticAgents.Mycelium, :find_agents, 1)
  end

  @doc """
  Check if Mycelium Signals module is available.
  """
  @spec mycelium_signals_available?() :: boolean()
  def mycelium_signals_available? do
    Code.ensure_loaded?(Prismatic.Mycelium.Signals) and
      function_exported?(Prismatic.Mycelium.Signals, :emit, 3)
  end

  # Private Functions

  defp build_workers_map(agent_ids) do
    agent_ids
    |> Enum.reduce(%{}, fn agent_id, acc ->
      worker_info = %{
        id: agent_id,
        status: :idle,
        node: node(),
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        current_task: nil,
        capabilities: @worker_capabilities
      }

      Map.put(acc, agent_id, worker_info)
    end)
  end

  # Map DevCode task signals to Mycelium signal types
  defp signal_type_to_mycelium(:task_started), do: :assembly_call
  defp signal_type_to_mycelium(:task_completed), do: :nutrient_flow
  defp signal_type_to_mycelium(:task_failed), do: :pathway_blocked
  defp signal_type_to_mycelium(:worker_busy), do: :nutrient_scarce
  defp signal_type_to_mycelium(:worker_idle), do: :nutrient_abundant
  defp signal_type_to_mycelium(_), do: :nutrient_flow

  # Map workspace signals to Mycelium signal types
  defp workspace_signal_to_mycelium(:workspace_online), do: :growth_opportunity
  defp workspace_signal_to_mycelium(:workspace_offline), do: :dispersal_signal
  defp workspace_signal_to_mycelium(_), do: :nutrient_flow

  # Determine signal strength based on type
  defp signal_strength(:task_started), do: :strong
  defp signal_strength(:task_completed), do: :moderate
  defp signal_strength(:task_failed), do: :critical
  defp signal_strength(:worker_busy), do: :moderate
  defp signal_strength(:worker_idle), do: :subtle
  defp signal_strength(_), do: :moderate
end
