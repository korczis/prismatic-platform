defmodule PVM.Blackboard do
  @moduledoc """
  Distributed state management for PVM execution using the Prismatic MCP Blackboard.

  The PVM Blackboard provides:
  - **Shared execution state** across distributed PVM instances
  - **Real-time progress tracking** for long-running operations
  - **Result caching and memoization** for efficiency
  - **Agent coordination** via mycelium network
  - **Resource allocation tracking** for optimization
  - **Signal propagation** for distributed coordination

  ## Architecture

  ```
  PVM.Runtime
       ↓
  PVM.Blackboard (this module)
       ↓
  Prismatic.MCP.Blackboard (ETS-based, >10k ops/sec)
       ↓
  ETS Tables (distributed state)
  ```

  ## Usage

  ```elixir
  # Initialize execution context
  {:ok, exec_id} = PVM.Blackboard.init_execution(program)

  # Track instruction execution
  :ok = PVM.Blackboard.track_instruction(exec_id, instruction_id, status, result)

  # Share results across agents
  :ok = PVM.Blackboard.share_result(exec_id, key, value, ttl: 3600)

  # Coordinate with mycelium
  {:ok, agents} = PVM.Blackboard.allocate_agents(exec_id, requirements)

  # Propagate signals
  :ok = PVM.Blackboard.propagate_signal(exec_id, signal_type, payload)
  ```

  ## Integration Points

  - **MCP Blackboard**: Uses `mcp__prismatic_mcp__blackboard_*` tools
  - **AgentSociety**: Coordinates agent allocation and task distribution
  - **ResourceOptimizer**: Tracks resource usage and optimizes allocation
  - **MCPBridge**: Shares state with other MCP-enabled tools
  """

  require Logger

  alias Prismatic.MCP.Client, as: MCPClient

  @blackboard_namespace "pvm:execution"
  @default_ttl 3600
  # @progress_update_interval 1000  # Reserved for future progress tracking feature

  # ============================================================================
  # Public API - Execution Management
  # ============================================================================

  @doc """
  Initialize a new PVM execution context in the blackboard.

  Creates a distributed execution context that can be accessed by any agent
  in the mycelium network.

  ## Returns

  - `{:ok, execution_id}` - Unique execution identifier
  - `{:error, reason}` - Initialization failed
  """
  @spec init_execution(term(), list()) :: term()
  @doc """
  Initializes execution given program.

    iex> PVM.Blackboard.init_execution(arg_1, arg_1)
    result

    iex> PVM.Blackboard.init_execution(arg_2, arg_2)
    result

    iex> PVM.Blackboard.init_execution(arg_3, arg_3)
    result
  """
  def init_execution(program, opts \\ []) do
    exec_id = generate_execution_id(program)
    timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    execution_data = %{
      execution_id: exec_id,
      program_id: program.id,
      status: :initializing,
      started_at: timestamp,
      instructions_total: length(program.instructions),
      instructions_completed: 0,
      instructions_failed: 0,
      metadata: program.metadata,
      options: opts,
      mycelium: %{
        coordination_id: nil,
        allocated_agents: [],
        resource_allocation: %{},
        signal_subscriptions: []
      }
    }

    case write_to_blackboard("#{@blackboard_namespace}:#{exec_id}", execution_data) do
      {:ok, _} ->
        Logger.info("[PVM.Blackboard] Initialized execution: #{exec_id}")
        {:ok, exec_id}

      {:error, reason} ->
        Logger.error("[PVM.Blackboard] Failed to initialize execution: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Update execution status in the blackboard.

  ## Status Values

  - `:initializing` - Execution context being set up
  - `:running` - Actively executing instructions
  - `:waiting` - Waiting for external resources/agents
  - `:paused` - Execution paused (can be resumed)
  - `:completed` - All instructions executed successfully
  - `:failed` - Execution failed (unrecoverable)
  - `:cancelled` - Execution cancelled by user/system
  """
  @spec update_status(String.t() | integer(), list(), list() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Updates status given exec id and given new status.

    iex> PVM.Blackboard.update_status("id_1", arg_1, arg_1)
    {:ok, updated}

    iex> PVM.Blackboard.update_status("id_2", arg_2, arg_2)
    {:ok, updated}

    iex> PVM.Blackboard.update_status("id_3", arg_3, arg_3)
    {:ok, updated}
  """
  def update_status(exec_id, new_status, metadata \\ %{}) do
    key = "#{@blackboard_namespace}:#{exec_id}"

    case read_from_blackboard(key) do
      {:ok, execution_data} ->
        updated_data =
          execution_data
          |> Map.put(:status, new_status)
          |> Map.put(:updated_at, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))
          |> Map.update(:metadata, metadata, &Map.merge(&1, metadata))

        case write_to_blackboard(key, updated_data) do
          {:ok, _} ->
            Logger.debug("[PVM.Blackboard] Status updated: #{exec_id} -> #{new_status}")
            :ok

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, {:execution_not_found, reason}}
    end
  end

  @doc """
  Track individual instruction execution progress.

  Updates the blackboard with instruction-level execution details for
  real-time monitoring and debugging.
  """
  @spec track_instruction(String.t() | integer(), String.t() | integer(), list(), term()) :: term()
  @doc """
  Executes track instruction.

    iex> PVM.Blackboard.track_instruction("id_1", "id_1", arg_1, arg_1)
    result

    iex> PVM.Blackboard.track_instruction("id_2", "id_2", arg_2, arg_2)
    result

    iex> PVM.Blackboard.track_instruction("id_3", "id_3", arg_3, arg_3)
    result
  """
  def track_instruction(exec_id, instruction_id, status, result \\ nil) do
    key = "#{@blackboard_namespace}:#{exec_id}:instructions:#{instruction_id}"

    instruction_data = %{
      instruction_id: instruction_id,
      status: status,
      result: result,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      execution_id: exec_id
    }

    case write_to_blackboard(key, instruction_data, ttl: @default_ttl) do
      {:ok, _} ->
        # Update execution progress counter
        update_execution_progress(exec_id, status)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Result Sharing and Caching
  # ============================================================================

  @doc """
  Share execution results across the mycelium network.

  Results are cached in the blackboard for reuse by other agents and
  future executions (memoization).

  ## Options

  - `:ttl` - Time to live in seconds (default: 3600)
  - `:scope` - Scope of sharing: `:execution`, `:agent`, `:global` (default: `:execution`)
  - `:cache_key` - Custom cache key (default: auto-generated)
  """
  @spec share_result(String.t() | integer(), String.t() | atom(), term(), list()) :: term()
  @doc """
  Executes share result.

    iex> PVM.Blackboard.share_result("id_1", arg_1, arg_1, arg_1)
    result

    iex> PVM.Blackboard.share_result("id_2", arg_2, arg_2, arg_2)
    result

    iex> PVM.Blackboard.share_result("id_3", arg_3, arg_3, arg_3)
    result
  """
  def share_result(exec_id, result_key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    scope = Keyword.get(opts, :scope, :execution)
    cache_key = Keyword.get(opts, :cache_key, generate_cache_key(exec_id, result_key))

    namespaced_key =
      case scope do
        :execution -> "#{@blackboard_namespace}:#{exec_id}:results:#{cache_key}"
        :agent -> "#{@blackboard_namespace}:agent_cache:#{cache_key}"
        :global -> "#{@blackboard_namespace}:global_cache:#{cache_key}"
      end

    result_data = %{
      key: result_key,
      value: value,
      execution_id: exec_id,
      scope: scope,
      cached_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: ttl
    }

    write_to_blackboard(namespaced_key, result_data, ttl: ttl)
  end

  @doc """
  Retrieve cached result from the blackboard.

  Checks execution-scoped cache first, then agent cache, then global cache.
  """
  @spec get_cached_result(String.t() | integer(), String.t() | atom()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets cached result given exec id and given result key.

    iex> PVM.Blackboard.get_cached_result("id_1", arg_1)
    {:ok, result}

    iex> PVM.Blackboard.get_cached_result("id_2", arg_2)
    {:ok, result}

    iex> PVM.Blackboard.get_cached_result("id_3", arg_3)
    {:ok, result}
  """
  def get_cached_result(exec_id, result_key) do
    cache_key = generate_cache_key(exec_id, result_key)

    # Try execution scope first
    with {:error, _} <- read_from_blackboard("#{@blackboard_namespace}:#{exec_id}:results:#{cache_key}"),
         # Then agent scope
         {:error, _} <- read_from_blackboard("#{@blackboard_namespace}:agent_cache:#{cache_key}"),
         # Finally global scope
         {:error, _} <- read_from_blackboard("#{@blackboard_namespace}:global_cache:#{cache_key}") do
      {:error, :not_found}
    else
      {:ok, result_data} -> {:ok, result_data.value}
    end
  end

  # ============================================================================
  # Public API - Mycelium Coordination
  # ============================================================================

  @doc """
  Allocate agents from the mycelium network for distributed execution.

  Coordinates with AgentSociety to allocate appropriate agents based on
  instruction requirements and current resource availability.

  ## Requirements

  - `:capabilities` - List of required agent capabilities
  - `:count` - Number of agents needed
  - `:priority` - Allocation priority: `:low`, `:normal`, `:high`, `:critical`
  """
  @spec allocate_agents(String.t() | integer(), list()) :: term()
  @doc """
  Executes allocate agents.

    iex> PVM.Blackboard.allocate_agents("id_1", arg_1)
    result

    iex> PVM.Blackboard.allocate_agents("id_2", arg_2)
    result

    iex> PVM.Blackboard.allocate_agents("id_3", arg_3)
    result
  """
  def allocate_agents(exec_id, requirements) do
    key = "#{@blackboard_namespace}:#{exec_id}"

    case read_from_blackboard(key) do
      {:ok, execution_data} ->
        # Request agents from AgentSociety via mycelium
        agent_request = %{
          execution_id: exec_id,
          capabilities: Map.get(requirements, :capabilities) || [],
          count: Map.get(requirements, :count, 1),
          priority: Map.get(requirements, :priority, :normal),
          constraints: Map.get(requirements, :constraints) || %{}
        }

        # This would integrate with AgentSociety
        # For now, simulate allocation
        allocated_agents = simulate_agent_allocation(agent_request)

        # Update execution data with allocated agents
        updated_data =
          put_in(execution_data, [:mycelium, :allocated_agents], allocated_agents)

        case write_to_blackboard(key, updated_data) do
          {:ok, _} ->
            Logger.info("[PVM.Blackboard] Allocated #{length(allocated_agents)} agents for #{exec_id}")
            {:ok, allocated_agents}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, {:execution_not_found, reason}}
    end
  end

  @doc """
  Propagate a signal through the mycelium network.

  Signals are used for:
  - Progress updates
  - Resource availability changes
  - Agent coordination
  - Error propagation
  - Cancellation requests
  """
  @spec propagate_signal(String.t() | integer(), atom(), map()) :: term()
  @doc """
  Executes propagate signal.

    iex> PVM.Blackboard.propagate_signal("id_1", arg_1, arg_1)
    result

    iex> PVM.Blackboard.propagate_signal("id_2", arg_2, arg_2)
    result

    iex> PVM.Blackboard.propagate_signal("id_3", arg_3, arg_3)
    result
  """
  def propagate_signal(exec_id, signal_type, payload) do
    signal_key = "#{@blackboard_namespace}:signals:#{exec_id}:#{signal_type}"

    signal_data = %{
      execution_id: exec_id,
      signal_type: signal_type,
      payload: payload,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      propagated: false
    }

    case write_to_blackboard(signal_key, signal_data, ttl: 300) do
      {:ok, _} ->
        Logger.debug("[PVM.Blackboard] Signal propagated: #{signal_type} for #{exec_id}")
        # Trigger mycelium propagation (would integrate with signal system)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Subscribe to signals for an execution.

  Allows agents to subscribe to specific signal types and receive notifications.
  """
  @spec subscribe_to_signals(String.t() | integer(), list(), pid()) :: term()
  @doc """
  Subscribes to signals given exec id and given signal types and given subscriber pid.

    iex> PVM.Blackboard.subscribe_to_signals("id_1", arg_1, "id_1")
    result

    iex> PVM.Blackboard.subscribe_to_signals("id_2", arg_2, "id_2")
    result

    iex> PVM.Blackboard.subscribe_to_signals("id_3", arg_3, "id_3")
    result
  """
  def subscribe_to_signals(exec_id, signal_types, subscriber_pid) do
    key = "#{@blackboard_namespace}:#{exec_id}"

    case read_from_blackboard(key) do
      {:ok, execution_data} ->
        subscription = %{
          subscriber: subscriber_pid,
          signal_types: signal_types,
          subscribed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        updated_data =
          update_in(
            execution_data,
            [:mycelium, :signal_subscriptions],
            &[subscription | &1]
          )

        write_to_blackboard(key, updated_data)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Resource Tracking
  # ============================================================================

  @doc """
  Track resource usage for an execution.

  Records resource consumption for optimization and cost tracking.
  """
  @spec track_resource_usage(String.t() | integer(), atom(), number(), list() | map()) :: term()
  @doc """
  Executes track resource usage.

    iex> PVM.Blackboard.track_resource_usage("id_1", arg_1, arg_1, arg_1)
    result

    iex> PVM.Blackboard.track_resource_usage("id_2", arg_2, arg_2, arg_2)
    result

    iex> PVM.Blackboard.track_resource_usage("id_3", arg_3, arg_3, arg_3)
    result
  """
  def track_resource_usage(exec_id, resource_type, amount, metadata \\ %{}) do
    key = "#{@blackboard_namespace}:#{exec_id}:resources:#{resource_type}"

    usage_data = %{
      resource_type: resource_type,
      amount: amount,
      metadata: metadata,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Append to resource usage list
    case read_from_blackboard(key) do
      {:ok, existing_usage} when is_list(existing_usage) ->
        write_to_blackboard(key, [usage_data | existing_usage], ttl: @default_ttl)

      {:error, _} ->
        write_to_blackboard(key, [usage_data], ttl: @default_ttl)
    end
  end

  @doc """
  Get resource usage summary for an execution.
  """
  @spec get_resource_usage(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets resource usage given exec id.

    iex> PVM.Blackboard.get_resource_usage("id_1")
    {:ok, result}

    iex> PVM.Blackboard.get_resource_usage("id_2")
    {:ok, result}

    iex> PVM.Blackboard.get_resource_usage("id_3")
    {:ok, result}
  """
  def get_resource_usage(exec_id) do
    _pattern = "#{@blackboard_namespace}:#{exec_id}:resources:*"

    # This would use blackboard query to get all matching keys
    # For now, return simulated data
    {:ok, %{cpu: 0.0, memory: 0, network: 0, cost: 0.0}}
  end

  # ============================================================================
  # Public API - Progress Tracking
  # ============================================================================

  @doc """
  Get real-time execution progress.

  Returns current execution state, progress percentage, and estimated completion.
  """
  @spec get_progress(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets progress given exec id.

    iex> PVM.Blackboard.get_progress("id_1")
    {:ok, result}

    iex> PVM.Blackboard.get_progress("id_2")
    {:ok, result}

    iex> PVM.Blackboard.get_progress("id_3")
    {:ok, result}
  """
  def get_progress(exec_id) do
    key = "#{@blackboard_namespace}:#{exec_id}"

    case read_from_blackboard(key) do
      {:ok, execution_data} ->
        total = execution_data.instructions_total
        completed = execution_data.instructions_completed
        failed = execution_data.instructions_failed

        progress = %{
          execution_id: exec_id,
          status: execution_data.status,
          progress_percent: calculate_progress_percent(completed, total),
          instructions_total: total,
          instructions_completed: completed,
          instructions_failed: failed,
          instructions_remaining: total - completed - failed,
          started_at: execution_data.started_at,
          updated_at: Map.get(execution_data, :updated_at),
          estimated_completion: estimate_completion(execution_data)
        }

        {:ok, progress}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Public API - Cleanup
  # ============================================================================

  @doc """
  Clean up execution data from the blackboard.

  Removes all execution-related data after completion or cancellation.
  Optionally preserves results for caching.
  """
  @spec cleanup_execution(String.t() | integer(), list()) :: term()
  @doc """
  Executes cleanup execution.

    iex> PVM.Blackboard.cleanup_execution("id_1", arg_1)
    result

    iex> PVM.Blackboard.cleanup_execution("id_2", arg_2)
    result

    iex> PVM.Blackboard.cleanup_execution("id_3", arg_3)
    result
  """
  def cleanup_execution(exec_id, opts \\ []) do
    preserve_results = Keyword.get(opts, :preserve_results, true)

    keys_to_delete = [
      "#{@blackboard_namespace}:#{exec_id}",
      "#{@blackboard_namespace}:#{exec_id}:instructions:*",
      "#{@blackboard_namespace}:signals:#{exec_id}:*",
      "#{@blackboard_namespace}:#{exec_id}:resources:*"
    ]

    keys_to_delete =
      if preserve_results do
        keys_to_delete
      else
        ["#{@blackboard_namespace}:#{exec_id}:results:*" | keys_to_delete]
      end

    # Delete each key pattern
    Enum.each(keys_to_delete, fn key_pattern ->
      delete_from_blackboard(key_pattern)
    end)

    Logger.info("[PVM.Blackboard] Cleaned up execution: #{exec_id} (preserve_results: #{preserve_results})")
    :ok
  end

  # ============================================================================
  # Private Helpers - Blackboard Operations
  # ============================================================================

  defp write_to_blackboard(key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)

    # Use MCP blackboard_create or blackboard_update
    # Note: MCP stub currently returns {:ok, result} or {:error, :stub_not_configured}
    case MCPClient.call_tool("mcp__prismatic_mcp__blackboard_create", %{
           key: key,
           value: Jason.encode!(value),
           metadata: %{ttl: ttl, source: "pvm"}
         }) do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} ->
        Logger.error("[PVM.Blackboard] Write failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp read_from_blackboard(key) do
    # Note: MCP stub currently returns {:ok, %{result: "stub"}} or {:error, :stub_not_configured}
    case MCPClient.call_tool("mcp__prismatic_mcp__blackboard_read", %{key: key}) do
      {:ok, %{"value" => value_json}} ->
        {:ok, Jason.decode!(value_json, keys: :atoms)}

      {:ok, %{result: "stub"}} ->
        # Stub response - treat as not found for testing
        {:error, :not_found}

      {:error, reason} ->
        Logger.error("[PVM.Blackboard] Read failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp delete_from_blackboard(key_pattern) do
    # Use blackboard_delete with pattern support
    MCPClient.call_tool("mcp__prismatic_mcp__blackboard_delete", %{key: key_pattern})
  end

  # ============================================================================
  # Private Helpers - Execution Management
  # ============================================================================

  defp generate_execution_id(program) do
    timestamp = System.os_time(:microsecond)
    hash = :crypto.hash(:sha256, "#{program.id}:#{timestamp}") |> Base.encode16(case: :lower)
    "exec_#{String.slice(hash, 0, 16)}"
  end

  defp generate_cache_key(exec_id, result_key) do
    :crypto.hash(:sha256, "#{exec_id}:#{result_key}")
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
  end

  defp update_execution_progress(exec_id, status) do
    key = "#{@blackboard_namespace}:#{exec_id}"

    case read_from_blackboard(key) do
      {:ok, execution_data} ->
        updated_data =
          case status do
            :completed ->
              Map.update!(execution_data, :instructions_completed, &(&1 + 1))

            :failed ->
              Map.update!(execution_data, :instructions_failed, &(&1 + 1))

            _ ->
              execution_data
          end

        write_to_blackboard(key, updated_data)

      {:error, _reason} ->
        :ok
    end
  end

  defp calculate_progress_percent(completed, total) when total > 0 do
    Float.round(completed / total * 100, 2)
  end

  defp calculate_progress_percent(_completed, _total), do: 0.0

  defp estimate_completion(execution_data) do
    # Simple linear estimation based on average instruction time
    total = execution_data.instructions_total
    completed = execution_data.instructions_completed

    if completed > 0 do
      elapsed_ms = DateTime.diff(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), execution_data.started_at, :millisecond)
      avg_time_per_instruction = elapsed_ms / completed
      remaining = total - completed
      estimated_remaining_ms = round(remaining * avg_time_per_instruction)

      DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), estimated_remaining_ms, :millisecond)
    else
      nil
    end
  end

  defp simulate_agent_allocation(request) do
    # In real implementation, this would call AgentSociety
    # For now, return simulated agents
    count = Map.get(request, :count, 1)

    Enum.map(1..count, fn i ->
      %{
        agent_id: "agent_#{i}_#{:rand.uniform(10000)}",
        capabilities: Map.get(request, :capabilities) || [],
        status: :allocated,
        allocated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    end)
  end
end
