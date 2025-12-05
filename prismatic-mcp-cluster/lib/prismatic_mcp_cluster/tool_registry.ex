defmodule PrismaticMcpCluster.ToolRegistry do
  @moduledoc """
  Distributed tool registry for MCP cluster.

  Manages tools across the cluster, providing:
  - Tool discovery and registration
  - Load-balanced tool execution
  - Tool capability matching
  - Result caching and aggregation
  """

  use GenServer
  require Logger

  alias PrismaticMcpCluster.{Cluster, LoadBalancer}

  @type tool_definition :: %{
          name: String.t(),
          description: String.t(),
          input_schema: map(),
          capabilities: [atom()],
          node: node() | nil,
          execution_timeout: pos_integer()
        }

  @type tool_execution_result :: %{
          success: boolean(),
          result: term(),
          execution_time_ms: non_neg_integer(),
          node: node(),
          cached: boolean()
        }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a tool in the distributed registry.
  """
  @spec register_tool(tool_definition()) :: :ok | {:error, term()}
  def register_tool(tool_def) do
    GenServer.call(__MODULE__, {:register_tool, tool_def})
  end

  @doc """
  Unregister a tool from the distributed registry.
  """
  @spec unregister_tool(String.t()) :: :ok | {:error, :not_found}
  def unregister_tool(tool_name) do
    GenServer.call(__MODULE__, {:unregister_tool, tool_name})
  end

  @doc """
  List all available tools in the cluster.
  """
  @spec list_tools() :: [tool_definition()]
  def list_tools do
    GenServer.call(__MODULE__, :list_tools)
  end

  @doc """
  Get tool definition by name.
  """
  @spec get_tool(String.t()) :: {:ok, tool_definition()} | {:error, :not_found}
  def get_tool(tool_name) do
    GenServer.call(__MODULE__, {:get_tool, tool_name})
  end

  @doc """
  Execute a tool with given arguments.
  """
  @spec execute_tool(String.t(), map(), String.t()) :: {:ok, tool_execution_result()} | {:error, term()}
  def execute_tool(tool_name, arguments, session_id) do
    GenServer.call(__MODULE__, {:execute_tool, tool_name, arguments, session_id}, 60_000)
  end

  @doc """
  Find tools with specific capability.
  """
  @spec find_tools_with_capability(atom()) :: [tool_definition()]
  def find_tools_with_capability(capability) do
    GenServer.call(__MODULE__, {:find_tools_with_capability, capability})
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Join cluster coordination
    Cluster.join_group(:tool_registries)

    # Register in distributed registry
    {:ok, _} = Cluster.register({__MODULE__, Node.self()}, self(), %{
      role: :tool_registry,
      started_at: DateTime.utc_now()
    })

    # Subscribe to cluster events
    Phoenix.PubSub.subscribe(PrismaticMcpCluster.PubSub, "cluster:tools")

    state = %{
      tools: %{},
      node_tools: %{},
      execution_cache: %{},
      cache_ttl: 300_000  # 5 minutes
    }

    # Register default tools
    register_default_tools(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:register_tool, tool_def}, _from, state) do
    tool_name = tool_def.name
    enhanced_tool = Map.put(tool_def, :node, Node.self())

    # Update state
    new_state = state
                |> put_in([:tools, tool_name], enhanced_tool)
                |> update_in([:node_tools, Node.self()], fn tools ->
                  MapSet.put(tools || MapSet.new(), tool_name)
                end)

    Logger.info("Registered tool #{tool_name} on node #{Node.self()}")

    # Broadcast to cluster
    Phoenix.PubSub.broadcast(
      PrismaticMcpCluster.PubSub,
      "cluster:tools",
      {:tool_registered, enhanced_tool}
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_mcp_cluster, :tool_registry, :tool_registered],
      %{tool_count: map_size(new_state.tools)},
      %{tool_name: tool_name, node: Node.self()}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:unregister_tool, tool_name}, _from, state) do
    case Map.get(state.tools, tool_name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      tool_def ->
        # Remove from state
        new_state = state
                    |> update_in([:tools], &Map.delete(&1, tool_name))
                    |> update_in([:node_tools, tool_def.node], fn tools ->
                      case tools do
                        nil -> nil
                        tools ->
                          new_set = MapSet.delete(tools, tool_name)
                          if MapSet.size(new_set) == 0, do: nil, else: new_set
                      end
                    end)

        # Clean cache
        new_state = clean_tool_cache(new_state, tool_name)

        Logger.info("Unregistered tool #{tool_name} from node #{tool_def.node}")

        # Broadcast to cluster
        Phoenix.PubSub.broadcast(
          PrismaticMcpCluster.PubSub,
          "cluster:tools",
          {:tool_unregistered, tool_name, tool_def.node}
        )

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:list_tools, _from, state) do
    tools = Map.values(state.tools)
    {:reply, tools, state}
  end

  @impl true
  def handle_call({:get_tool, tool_name}, _from, state) do
    case Map.get(state.tools, tool_name) do
      nil -> {:reply, {:error, :not_found}, state}
      tool -> {:reply, {:ok, tool}, state}
    end
  end

  @impl true
  def handle_call({:execute_tool, tool_name, arguments, session_id}, from, state) do
    case Map.get(state.tools, tool_name) do
      nil ->
        {:reply, {:error, :tool_not_found}, state}

      tool_def ->
        # Check cache first
        cache_key = {tool_name, :crypto.hash(:md5, Jason.encode!(arguments))}

        case get_cached_result(state.execution_cache, cache_key) do
          {:ok, cached_result} ->
            Logger.debug("Returning cached result for tool #{tool_name}")
            {:reply, {:ok, Map.put(cached_result, :cached, true)}, state}

          :miss ->
            # Execute tool asynchronously
            execute_tool_async(tool_def, arguments, session_id, cache_key, from)
            {:noreply, state}
        end
    end
  end

  @impl true
  def handle_call({:find_tools_with_capability, capability}, _from, state) do
    tools = state.tools
            |> Map.values()
            |> Enum.filter(fn tool ->
              capability in (tool.capabilities || [])
            end)

    {:reply, tools, state}
  end

  @impl true
  def handle_info({:tool_execution_complete, cache_key, result, from}, state) do
    # Cache the result
    new_cache = put_in(state.execution_cache[cache_key], {result, DateTime.utc_now()})
    new_state = %{state | execution_cache: new_cache}

    # Reply to the waiting client
    GenServer.reply(from, {:ok, Map.put(result, :cached, false)})

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:tool_execution_failed, error, from}, state) do
    GenServer.reply(from, {:error, error})
    {:noreply, state}
  end

  @impl true
  def handle_info({:tool_registered, tool_def}, state) do
    # Received tool registration from another node
    tool_name = tool_def.name

    new_state = state
                |> put_in([:tools, tool_name], tool_def)
                |> update_in([:node_tools, tool_def.node], fn tools ->
                  MapSet.put(tools || MapSet.new(), tool_name)
                end)

    Logger.debug("Received tool registration for #{tool_name} from node #{tool_def.node}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:tool_unregistered, tool_name, node}, state) do
    # Remove tool from state
    new_state = state
                |> update_in([:tools], &Map.delete(&1, tool_name))
                |> update_in([:node_tools, node], fn tools ->
                  case tools do
                    nil -> nil
                    tools ->
                      new_set = MapSet.delete(tools, tool_name)
                      if MapSet.size(new_set) == 0, do: nil, else: new_set
                  end
                end)

    Logger.debug("Received tool unregistration for #{tool_name} from node #{node}")
    {:noreply, new_state}
  end

  ## Private Functions

  defp register_default_tools(state) do
    # Register default cluster tools
    default_tools = [
      %{
        name: "cluster_status",
        description: "Get cluster status and health information",
        input_schema: %{
          type: "object",
          properties: %{
            detailed: %{
              type: "boolean",
              description: "Include detailed metrics"
            }
          }
        },
        capabilities: [:monitoring, :cluster_info],
        execution_timeout: 5_000
      },
      %{
        name: "list_nodes",
        description: "List all nodes in the cluster with their status",
        input_schema: %{
          type: "object",
          properties: %{
            filter: %{
              type: "string",
              enum: ["all", "healthy", "unhealthy"],
              description: "Filter nodes by health status"
            }
          }
        },
        capabilities: [:monitoring, :cluster_info],
        execution_timeout: 3_000
      },
      %{
        name: "execute_on_node",
        description: "Execute a command on a specific cluster node",
        input_schema: %{
          type: "object",
          properties: %{
            node: %{type: "string", description: "Target node name"},
            command: %{type: "string", description: "Command to execute"},
            timeout: %{type: "number", description: "Execution timeout in ms"}
          },
          required: ["node", "command"]
        },
        capabilities: [:cluster_admin, :remote_execution],
        execution_timeout: 30_000
      }
    ]

    Enum.each(default_tools, &GenServer.call(self(), {:register_tool, &1}))
  end

  defp execute_tool_async(tool_def, arguments, session_id, cache_key, from) do
    target_node = tool_def.node || select_execution_node(tool_def)

    Task.start(fn ->
      start_time = :erlang.monotonic_time()

      try
        result = case target_node do
          node when node == Node.self() ->
            # Execute locally
            execute_tool_locally(tool_def, arguments, session_id)

          remote_node ->
            # Execute on remote node
            execute_tool_remotely(remote_node, tool_def, arguments, session_id)
        end

        duration = :erlang.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        execution_result = %{
          success: true,
          result: result,
          execution_time_ms: duration_ms,
          node: target_node
        }

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp_cluster, :tool_registry, :tool_executed],
          %{duration_ms: duration_ms},
          %{tool_name: tool_def.name, node: target_node, session_id: session_id}
        )

        send(__MODULE__, {:tool_execution_complete, cache_key, execution_result, from})

      rescue
        error ->
          Logger.error("Tool execution failed for #{tool_def.name}: #{inspect(error)}")

          # Emit telemetry
          :telemetry.execute(
            [:prismatic_mcp_cluster, :tool_registry, :tool_execution_failed],
            %{},
            %{tool_name: tool_def.name, node: target_node, error: inspect(error)}
          )

          send(__MODULE__, {:tool_execution_failed, error, from})
      end
    end)
  end

  defp select_execution_node(tool_def) do
    required_capabilities = tool_def.capabilities || []

    case required_capabilities do
      [] ->
        # No specific requirements, use load balancer
        case LoadBalancer.select_node() do
          {:ok, node} -> node
          {:error, _} -> Node.self()
        end

      [capability | _] ->
        # Select node with required capability
        case LoadBalancer.select_node(capability) do
          {:ok, node} -> node
          {:error, _} -> Node.self()
        end
    end
  end

  defp execute_tool_locally(tool_def, arguments, session_id) do
    case tool_def.name do
      "cluster_status" ->
        detailed = Map.get(arguments, "detailed", false)

        if detailed do
          Cluster.stats()
        else
          Cluster.health()
        end

      "list_nodes" ->
        filter = Map.get(arguments, "filter", "all")

        case filter do
          "all" -> PrismaticMcpCluster.NodeRegistry.list_nodes()
          "healthy" -> PrismaticMcpCluster.NodeRegistry.healthy_nodes()
          "unhealthy" ->
            all_nodes = PrismaticMcpCluster.NodeRegistry.list_nodes()
            Enum.reject(all_nodes, &(&1.health == :healthy))

          _ ->
            raise ArgumentError, "Invalid filter: #{filter}"
        end

      "execute_on_node" ->
        target_node_name = Map.get(arguments, "node")
        command = Map.get(arguments, "command")
        timeout = Map.get(arguments, "timeout", 5000)

        target_node = safe_node_atom(target_node_name)

        if target_node == Node.self() do
          # Execute locally
          {result, _exit_code} = System.cmd("sh", ["-c", command])
          result
        else
          # Execute on remote node via RPC
          case :rpc.call(target_node, System, :cmd, ["sh", ["-c", command]], timeout) do
            {result, _exit_code} -> result
            {:badrpc, reason} -> raise "RPC failed: #{inspect(reason)}"
          end
        end

      _ ->
        # For custom tools, delegate to tool handlers
        raise "Tool #{tool_def.name} not implemented"
    end
  end

  defp execute_tool_remotely(remote_node, tool_def, arguments, session_id) do
    timeout = tool_def.execution_timeout || 30_000

    case :rpc.call(remote_node, __MODULE__, :execute_tool_locally, [tool_def, arguments, session_id], timeout) do
      {:badrpc, reason} ->
        raise "Remote execution failed: #{inspect(reason)}"

      result ->
        result
    end
  end

  defp get_cached_result(cache, cache_key) do
    case Map.get(cache, cache_key) do
      nil ->
        :miss

      {result, cached_at} ->
        # Check if cache is still valid (5 minutes TTL)
        if DateTime.diff(DateTime.utc_now(), cached_at, :millisecond) < 300_000 do
          {:ok, result}
        else
          :miss
        end
    end
  end

  defp clean_tool_cache(state, tool_name) do
    new_cache = state.execution_cache
                |> Enum.reject(fn {{name, _args_hash}, _result} ->
                  name == tool_name
                end)
                |> Map.new()

    %{state | execution_cache: new_cache}
  end

  # Safe atom conversion for node names - prevents memory leaks
  defp safe_node_atom(node_name) when is_binary(node_name) do
    # Get known nodes from the cluster
    known_nodes = [Node.self() | Node.list()]
    known_node_names = Enum.map(known_nodes, &Atom.to_string/1)

    # Also get registered nodes from NodeRegistry if available
    registry_nodes = case Code.ensure_loaded?(PrismaticMcpCluster.NodeRegistry) do
      true ->
        try do
          PrismaticMcpCluster.NodeRegistry.list_nodes()
          |> Enum.map(fn node -> node.name end)
        rescue
          _ -> []
        end
      false -> []
    end

    all_known_names = (known_node_names ++ registry_nodes) |> Enum.uniq()

    if node_name in all_known_names do
      String.to_existing_atom(node_name)
    else
      # Fallback to self for unknown nodes to prevent atom creation
      Node.self()
    end
  end

  defp safe_node_atom(nil), do: Node.self()
  defp safe_node_atom(_), do: Node.self()
end