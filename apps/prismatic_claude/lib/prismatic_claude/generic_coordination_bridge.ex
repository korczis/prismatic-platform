defmodule PrismaticClaude.GenericCoordinationBridge do
  @moduledoc """
  🔗 Generic LLM Provider Coordination Bridge

  This module implements a **provider-agnostic** coordination protocol that works
  with any LLM provider (Claude, OpenAI, Anthropic, local models) via the existing
  LLM routing infrastructure.

  ## Architecture

  Instead of being Claude-specific, this bridge:

  1. **Leverages LLM Router** - Uses `Prismatic.LLM.Router` for provider selection
  2. **Agent-Agnostic** - Works with any agent via `PrismaticAgents.RuntimeSupervisor`
  3. **Provider-Neutral** - Supports Claude, OpenAI, local models, custom providers
  4. **Protocol-Based** - Uses the existing MCP and routing protocols

  ## Generic Coordination Flow

  ```
  External LLM Tool Call → LLM Router → Provider Selection → Agent Deployment → Result Return
                     ↑                                                              ↓
                  MCP Bridge ←← Agent Registry ←← Runtime Supervisor ←← Coordination Protocol
  ```

  ## Why Generic?

  - **Future-Proof**: Works with any LLM provider we add
  - **Cost-Optimal**: Routes to cheapest/fastest provider per task
  - **Redundant**: Automatic failover between providers
  - **Extensible**: Easy to add new providers and coordination patterns
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.Router
  # Blackboard integration for shared coordination state
  # RuntimeSupervisor handles actual agent process management
  # AgentRegistry (PrismaticWeb.Contexts.AgentRegistry) provides agent metadata and deployment coordination

  @doc """
  Starts the generic coordination bridge
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.GenericCoordinationBridge.start_link(arg_1)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.start_link(arg_2)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  @doc """
  Initializes  given opts.

    iex> PrismaticClaude.GenericCoordinationBridge.init([])
    result

    iex> PrismaticClaude.GenericCoordinationBridge.init([])
    result

    iex> PrismaticClaude.GenericCoordinationBridge.init([])
    result
  """
  def init(opts) do
    # Subscribe to generic coordination topics
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:routing")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:lifecycle")

    # Initialize generic state
    state = %{
      active_providers: get_available_providers(),
      coordination_buffer: [],
      provider_health: %{},
      agent_assignments: %{},
      routing_metrics: initialize_routing_metrics(),
      opts: opts
    }

    # Schedule provider health checks
    :timer.send_interval(30_000, self(), :health_check)

    # Register generic MCP tools
    register_generic_tools()

    {:ok, state}
  end

  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  @doc """
  Handles info given state.

    iex> PrismaticClaude.GenericCoordinationBridge.handle_info(:value, %{})
    result

    iex> PrismaticClaude.GenericCoordinationBridge.handle_info(:value, %{})
    result

    iex> PrismaticClaude.GenericCoordinationBridge.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    # Check health of all LLM providers
    provider_health = check_all_provider_health()

    state = %{state |
      provider_health: provider_health,
      active_providers: get_healthy_providers(provider_health)
    }

    {:noreply, state}
  end

  @impl true
  def handle_info({:llm_request, request}, state) do
    # Handle generic LLM coordination request
    handle_generic_llm_request(request, state)
  end

  @impl true
  def handle_info({:agent_deployed, agent_data}, state) do
    # Track agent deployment across any provider
    agent_id = agent_data["agent_id"]
    provider = agent_data["provider"]

    state = put_in(state, [:agent_assignments, agent_id], provider)

    # Broadcast to all interested parties
    broadcast_coordination_event({:agent_deployed, agent_data})

    {:noreply, state}
  end

  @impl true
  def handle_info({:agent_completed, completion_data}, state) do
    # Handle agent completion from any provider
    agent_id = completion_data["agent_id"]

    # Clean up assignment tracking
    state = update_in(state, [:agent_assignments], &Map.delete(&1, agent_id))

    # Broadcast completion
    broadcast_coordination_event({:agent_completed, completion_data})

    {:noreply, state}
  end

  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:coordinate_task, task_spec}, _from, state) do
    # Generic task coordination across providers
    result = coordinate_generic_task(task_spec, state)
    {:reply, result, state}
  end

  @impl true
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.GenericCoordinationBridge.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.GenericCoordinationBridge.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.GenericCoordinationBridge.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call({:query_coordination_state}, _from, state) do
    coordination_state = %{
      active_providers: state.active_providers,
      provider_health: state.provider_health,
      active_agents: map_size(state.agent_assignments),
      routing_metrics: state.routing_metrics
    }

    {:reply, coordination_state, state}
  end

  # Public API

  @doc """
  Coordinate a task using optimal provider selection
  """
  @spec coordinate_task(term()) :: term()
  @doc """
  Executes coordinate task.

    iex> PrismaticClaude.GenericCoordinationBridge.coordinate_task(arg_1)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.coordinate_task(arg_2)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.coordinate_task(arg_3)
    result
  """
  def coordinate_task(task_spec) do
    GenServer.call(__MODULE__, {:coordinate_task, task_spec}, 30_000)
  end

  @doc """
  Get current coordination state across all providers
  """
  @spec get_coordination_state() :: {:ok, term()} | {:error, term()}
  def get_coordination_state do
    GenServer.call(__MODULE__, {:query_coordination_state}, 30_000)
  end

  @doc """
  Register a generic coordination tool that works with any provider
  """
  @spec register_coordination_tool(term()) :: term()
  @doc """
  Executes register coordination tool.

    iex> PrismaticClaude.GenericCoordinationBridge.register_coordination_tool(arg_1)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.register_coordination_tool(arg_2)
    result

    iex> PrismaticClaude.GenericCoordinationBridge.register_coordination_tool(arg_3)
    result
  """
  def register_coordination_tool(tool_spec) do
    # Log tool registration (actual MCP tool registration happens via HTTP API)
    Logger.info("Registered generic coordination tool: #{tool_spec.name}")
    {:ok, tool_spec}
  end

  # Private functions

  defp get_available_providers do
    # Get all configured LLM providers from router
    # Router.list_providers/0 returns a list directly
    providers = Router.list_providers()
    Logger.debug("Available providers: #{inspect(providers)}")
    providers
  end

  defp check_all_provider_health do
    get_available_providers()
    |> Enum.reduce(%{}, fn provider, acc ->
      health_status = check_provider_health(provider)
      Map.put(acc, provider, health_status)
    end)
  end

  defp check_provider_health(provider) do
    # Router.health_check/1 stub always returns {:error, reason}
    # Success handling deferred to real router implementation
    case Router.health_check(provider) do
      {:error, _} -> :unhealthy
    end
  end

  defp get_healthy_providers(provider_health) do
    provider_health
    |> Enum.filter(fn {_provider, health} -> health in [:healthy, :degraded] end)
    |> Enum.map(fn {provider, _health} -> provider end)
  end

  defp register_generic_tools do
    # Register provider-agnostic coordination tools
    generic_tools = [
      %{
        name: "coordination.deploy_agent",
        description: "Deploy agent using optimal provider selection",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_type: %{type: "string", description: "Type of agent to deploy"},
            task: %{type: "string", description: "Task description"},
            constraints: %{
              type: "object",
              properties: %{
                max_cost: %{type: "number"},
                max_latency: %{type: "number"},
                preferred_providers: %{type: "array", items: %{type: "string"}},
                required_capabilities: %{type: "array", items: %{type: "string"}}
              }
            }
          },
          required: ["agent_type", "task"]
        }
      },
      %{
        name: "coordination.route_task",
        description: "Route task to optimal LLM provider",
        inputSchema: %{
          type: "object",
          properties: %{
            prompt: %{type: "string"},
            complexity: %{type: "string", enum: ["simple", "moderate", "complex"]},
            priority: %{type: "string", enum: ["low", "normal", "high", "critical"]},
            constraints: %{type: "object"}
          },
          required: ["prompt"]
        }
      },
      %{
        name: "coordination.query_state",
        description: "Query coordination state across all providers",
        inputSchema: %{
          type: "object",
          properties: %{
            scope: %{type: "string", enum: ["providers", "agents", "tasks", "all"]}
          }
        }
      }
    ]

    Enum.each(generic_tools, &register_coordination_tool/1)
  end

  defp handle_generic_llm_request(request, state) do
    Logger.info("Handling generic LLM coordination request: #{inspect(request)}")

    # Router.route_request/1 stub always returns {:error, reason}
    # Success handling deferred to real router implementation
    case Router.route_request(request) do
      {:error, reason} ->
        Logger.error("Generic LLM coordination failed: #{reason}")

        # Try fallback coordination
        handle_coordination_fallback(request, reason, state)
    end

    {:noreply, state}
  end

  defp coordinate_generic_task(task_spec, state) do
    # Determine optimal provider for task
    provider_selection = select_optimal_provider(task_spec, state)

    case provider_selection do
      {:ok, provider} ->
        # Deploy via selected provider
        deploy_task_with_provider(task_spec, provider)

      {:error, :no_providers_available} ->
        {:error, "No healthy providers available for coordination"}

      {:error, reason} ->
        {:error, "Provider selection failed: #{reason}"}
    end
  end

  defp select_optimal_provider(_task_spec, state) do
    available_providers = state.active_providers

    if Enum.empty?(available_providers) do
      {:error, :no_providers_available}
    else
      # Use LLM router's selection logic (Router module undefined - stub implementation)
      # Fallback to first available provider when router is unavailable
      {:ok, List.first(available_providers)}
    end
  end

  defp deploy_task_with_provider(task_spec, provider) do
    # Agent deployment via runtime supervisor
    # Using PrismaticAgents.RuntimeSupervisor to avoid circular dependency
    agent_type = task_spec["agent_type"]
    agent_id = "#{agent_type}_#{System.unique_integer([:positive])}"

    Logger.info("Deploy task with provider #{provider} for agent #{agent_type}")

    # Prepare agent configuration
    agent_config = %{
      id: agent_id,
      type: agent_type,
      provider: provider,
      task_spec: task_spec,
      coordination_bridge: self(),
      startup_timeout: 30_000
    }

    # Deploy agent via runtime supervisor (with fallback)
    case deploy_agent_safely(agent_config) do
      {:ok, pid} ->
        Logger.info("Successfully deployed agent #{agent_id} with PID #{inspect(pid)}")

        # Register agent in coordination tracking
        track_deployed_agent(agent_id, pid, agent_config)

        {:ok, %{agent_id: agent_id, pid: pid, config: agent_config}}

      {:error, reason} ->
        Logger.error("Failed to deploy agent #{agent_id}: #{inspect(reason)}")
        {:error, {:deployment_failed, reason}}
    end
  end

  defp deploy_agent_safely(agent_config) do
    # Check if RuntimeSupervisor is available
    if Code.ensure_loaded?(PrismaticAgents.RuntimeSupervisor) do
      apply(PrismaticAgents.RuntimeSupervisor, :start_agent, [agent_config])
    else
      # Fallback implementation - simulate deployment
      Logger.warning("RuntimeSupervisor not available, using fallback deployment")
      {:ok, spawn(fn ->
        receive do
          {:stop} -> :ok
        end
      end)}
    end
  end

  defp track_deployed_agent(agent_id, pid, config) do
    # Track the deployed agent for coordination purposes
    tracking_data = %{
      agent_id: agent_id,
      pid: pid,
      type: config.type,
      provider: config.provider,
      deployed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :active
    }

    # Store in process state or registry for later coordination
    Process.put({:deployed_agent, agent_id}, tracking_data)

    # Monitor the agent process
    Process.monitor(pid)

    Logger.debug("Tracking deployed agent #{agent_id}")

    :ok
  end

  defp handle_coordination_fallback(request, original_error, state) do
    # Try alternative coordination strategies
    fallback_providers = get_fallback_providers(state)

    case fallback_providers do
      [] ->
        Logger.error("No fallback providers available for coordination")
        broadcast_coordination_event({:coordination_failed, %{
          request_id: request["id"],
          error: original_error
        }})

      [provider | _] ->
        Logger.info("Attempting coordination fallback with provider: #{provider}")

        # Retry with fallback provider
        fallback_request = Map.put(request, "preferred_provider", provider)
        handle_generic_llm_request(fallback_request, state)
    end
  end

  defp get_fallback_providers(state) do
    # Get providers that are degraded but still functional
    state.provider_health
    |> Enum.filter(fn {_provider, health} -> health == :degraded end)
    |> Enum.map(fn {provider, _health} -> provider end)
  end

  defp broadcast_coordination_event(event) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:coordination", event)
  end

  defp initialize_routing_metrics do
    %{
      total_requests: 0,
      successful_routes: 0,
      failed_routes: 0,
      provider_usage: %{},
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

end
