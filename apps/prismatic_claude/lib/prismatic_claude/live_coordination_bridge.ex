defmodule PrismaticClaude.LiveCoordinationBridge do
  @moduledoc """
  🔗 Bidirectional Claude-Prismatic Live Coordination Bridge

  This module implements the bidirectional coordination protocol between Claude Code
  and the Prismatic Platform via MCP, enabling seamless live communication in both directions:

  ## Claude → Prismatic Communication

  - Real-time task delegation to Prismatic agents
  - Live status updates and progress tracking
  - Resource requests and capability queries
  - Artifact sharing and result collection

  ## Prismatic → Claude Communication

  - Agent completion notifications
  - System health alerts and warnings
  - Resource availability updates
  - Coordination requests and proposals

  ## Live Coordination Features

  - **Real-time MCP Tools** - Claude tools available as MCP endpoints
  - **Bidirectional Event Streaming** - Live SSE streams in both directions
  - **Shared State Synchronization** - Blackboard state mirroring
  - **Auto-recovery Mechanisms** - Connection resilience and retry logic
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Blackboard
  alias PrismaticClaude.Bridges.McpConnector

  @doc """
  Starts the live coordination bridge
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.LiveCoordinationBridge.start_link(arg_1)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.start_link(arg_2)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  @doc """
  Initializes  given opts.

    iex> PrismaticClaude.LiveCoordinationBridge.init([])
    result

    iex> PrismaticClaude.LiveCoordinationBridge.init([])
    result

    iex> PrismaticClaude.LiveCoordinationBridge.init([])
    result
  """
  def init(opts) do
    # Subscribe to all coordination topics
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "claude:commands")

    # Initialize state
    state = %{
      claude_connection: :initializing,
      prismatic_connection: :connected,
      coordination_buffer: [],
      message_queue: :queue.new(),
      retry_count: 0,
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
      tools_registered: false,
      opts: opts
    }

    # Schedule connection initialization
    send(self(), :initialize_connection)

    # Schedule periodic heartbeat
    :timer.send_interval(30_000, self(), :heartbeat)

    {:ok, state}
  end

  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  @doc """
  Handles info given state.

    iex> PrismaticClaude.LiveCoordinationBridge.handle_info(:value, %{})
    result

    iex> PrismaticClaude.LiveCoordinationBridge.handle_info(:value, %{})
    result

    iex> PrismaticClaude.LiveCoordinationBridge.handle_info(:value, %{})
    result
  """
  def handle_info(:initialize_connection, state) do
    case establish_claude_connection() do
      {:ok, _connection} ->
        Logger.info("Live coordination bridge: Claude connection established")

        # Register MCP tools with Claude
        register_mcp_tools()

        state = %{state |
          claude_connection: :connected,
          tools_registered: true
        }

        # Process any queued messages
        process_message_queue(state)

        {:noreply, state}

      {:error, reason} ->
        Logger.warning("Live coordination bridge: Failed to establish Claude connection: #{reason}")

        # Retry with exponential backoff
        retry_delay = min(1000 * :math.pow(2, state.retry_count), 30_000) |> round()
        Process.send_after(self(), :initialize_connection, retry_delay)

        {:noreply, %{state | retry_count: state.retry_count + 1}}
    end
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Send heartbeat to maintain connection
    heartbeat_result = send_claude_heartbeat()

    state = %{state |
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
      claude_connection: if(heartbeat_result == :ok, do: :connected, else: :disconnected)
    }

    {:noreply, state}
  end

  @impl true
  def handle_info({:agent_deployed, agent_data}, state) do
    # Forward agent deployment event to Claude
    claude_message = %{
      event: "agent_deployed",
      data: agent_data,
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    send_to_claude(claude_message, state)
  end

  @impl true
  def handle_info({:agent_completed, completion_data}, state) do
    # Forward agent completion event to Claude
    claude_message = %{
      event: "agent_completed",
      data: completion_data,
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    send_to_claude(claude_message, state)
  end

  @impl true
  def handle_info({:coordination_request, request_data}, state) do
    # Forward coordination request to Claude
    claude_message = %{
      event: "coordination_request",
      data: request_data,
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    send_to_claude(claude_message, state)
  end

  @impl true
  def handle_info({:artifacts_shared, artifact_data}, state) do
    # Forward artifact sharing event to Claude
    claude_message = %{
      event: "artifacts_shared",
      data: artifact_data,
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    send_to_claude(claude_message, state)
  end

  @impl true
  def handle_info({:claude_command, command_data}, state) do
    # Handle incoming Claude commands
    process_claude_command(command_data, state)
  end

  @impl true
  def handle_info({:claude_query, query_data}, state) do
    # Handle incoming Claude queries
    process_claude_query(query_data, state)
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("Live coordination bridge received unhandled message: #{inspect(message)}")
    {:noreply, state}
  end

  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:send_to_claude, message}, _from, state) do
    result = send_to_claude(message, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:query_prismatic, query}, _from, state) do
    result = query_prismatic_state(query)
    {:reply, result, state}
  end

  @impl true
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.LiveCoordinationBridge.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticClaude.LiveCoordinationBridge.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticClaude.LiveCoordinationBridge.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status = %{
      claude_connection: state.claude_connection,
      prismatic_connection: state.prismatic_connection,
      tools_registered: state.tools_registered,
      last_heartbeat: state.last_heartbeat,
      queue_size: :queue.len(state.message_queue)
    }

    {:reply, status, state}
  end

  # Public API

  @doc """
  Send a message to Claude Code
  """
  @spec send_to_claude(term()) :: term()
  @doc """
  Sends to claude given message.

    iex> PrismaticClaude.LiveCoordinationBridge.send_to_claude(arg_1)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.send_to_claude(arg_2)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.send_to_claude(arg_3)
    result
  """
  def send_to_claude(message) do
    GenServer.call(__MODULE__, {:send_to_claude, message}, 30_000)
  end

  @doc """
  Query Prismatic platform state
  """
  @spec query_prismatic(term()) :: term()
  @doc """
  Executes query prismatic.

    iex> PrismaticClaude.LiveCoordinationBridge.query_prismatic(arg_1)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.query_prismatic(arg_2)
    result

    iex> PrismaticClaude.LiveCoordinationBridge.query_prismatic(arg_3)
    result
  """
  def query_prismatic(query) do
    GenServer.call(__MODULE__, {:query_prismatic, query}, 30_000)
  end

  @doc """
  Get current bridge status
  """
  @spec get_status() :: {:ok, term()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  # Private functions

  defp establish_claude_connection do
    # Check MCP connector status (it auto-connects on app startup)
    status = McpConnector.status()

    if Map.get(status, :connected, false) do
      # Test connection with describe call
      case McpConnector.describe() do
        {:ok, _capabilities} ->
          Logger.info("Live coordination bridge: Connected to MCP server")
          {:ok, :connected}
        {:error, reason} ->
          Logger.warning("Live coordination bridge: MCP describe failed: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.warning("Live coordination bridge: MCP connector not connected")
      {:error, :not_connected}
    end
  end

  defp register_mcp_tools do
    # Register Prismatic MCP tools with Claude Code
    tools = [
      %{
        name: "prismatic.agent_deploy",
        description: "Deploy specialized Prismatic agent",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_name: %{type: "string"},
            task: %{type: "string"},
            estimated_duration: %{type: "string"}
          },
          required: ["agent_name", "task"]
        }
      },
      %{
        name: "prismatic.blackboard_query",
        description: "Query Prismatic blackboard state",
        inputSchema: %{
          type: "object",
          properties: %{
            frame: %{type: "string"},
            filter: %{type: "object"}
          },
          required: ["frame"]
        }
      },
      %{
        name: "prismatic.system_status",
        description: "Get current Prismatic system status",
        inputSchema: %{
          type: "object",
          properties: %{}
        }
      },
      %{
        name: "prismatic.coordination_request",
        description: "Request coordination with Prismatic agents",
        inputSchema: %{
          type: "object",
          properties: %{
            task: %{type: "string"},
            priority: %{type: "string"},
            required_capabilities: %{type: "array"}
          },
          required: ["task"]
        }
      }
    ]

    # MCP tool registration happens via HTTP API (/api/mcp/describe endpoint)
    # Tools are auto-discovered by Claude Code when it connects
    Logger.info("Live coordination bridge: #{length(tools)} MCP tools available for coordination")
    Logger.debug("Available tools: #{inspect(Enum.map(tools, & &1.name))}")
    :ok
  end

  defp send_claude_heartbeat do
    # Heartbeat via MCP state query
    case McpConnector.state(:system) do
      {:ok, _state} -> :ok
      {:error, _} -> :error
    end
  end

  defp send_to_claude(message, state) do
    case state.claude_connection do
      :connected ->
        # Send message via Phoenix PubSub (Claude subscribes to these topics)
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "claude:messages",
          {:outbound_message, message}
        )

        Logger.debug("Message broadcast to Claude: #{inspect(message)}")
        {:ok, :sent}

      _ ->
        # Queue message if not connected
        new_queue = :queue.in(message, state.message_queue)
        {:error, :not_connected, %{state | message_queue: new_queue}}
    end
  end

  defp process_message_queue(state) do
    case :queue.out(state.message_queue) do
      {{:value, message}, new_queue} ->
        case send_to_claude(message, state) do
          {:ok, :sent} ->
            # Message sent successfully, continue processing queue
            process_message_queue(%{state | message_queue: new_queue})

          {:error, _, new_state} ->
            # Failed to send, stop processing queue
            new_state
        end

      {:empty, _} ->
        # Queue is empty, return current state
        state
    end
  end

  defp process_claude_command(command_data, state) do
    Logger.info("Processing Claude command: #{inspect(command_data)}")

    case command_data do
      %{"command" => "agent.deploy", "args" => args} ->
        handle_claude_agent_deploy(args)

      %{"command" => "blackboard.query", "args" => args} ->
        handle_claude_blackboard_query(args)

      %{"command" => "system.status"} ->
        handle_claude_system_status()

      %{"command" => "coordination.request", "args" => args} ->
        handle_claude_coordination_request(args)

      _ ->
        Logger.warning("Unknown Claude command: #{inspect(command_data)}")
    end

    {:noreply, state}
  end

  defp process_claude_query(query_data, state) do
    Logger.info("Processing Claude query: #{inspect(query_data)}")

    result = query_prismatic_state(query_data)

    # Send response back to Claude
    response = %{
      query_id: query_data["query_id"],
      result: result,
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }

    send_to_claude(response, state)

    {:noreply, state}
  end

  defp handle_claude_agent_deploy(args) do
    # Deploy agent based on Claude request
    case Blackboard.put("agents", args["agent_name"], args) do
      {:ok, _} ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:agents",
          {:agent_deployed_from_claude, args})
        {:ok, "Agent deployed"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp handle_claude_blackboard_query(args) do
    # Query blackboard based on Claude request
    {:ok, messages} = Blackboard.query(args["frame"])
    {:ok, messages}
  end

  defp handle_claude_system_status do
    # Return current system status
    {:ok, %{
      uptime: :wall_clock |> :erlang.statistics() |> elem(0),
      memory: :total |> :erlang.memory(),
      active_agents: Blackboard.query("agents") |> elem(1) |> length(),
      active_tasks: Blackboard.query("tasks") |> elem(1) |> length(),
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }}
  end

  defp handle_claude_coordination_request(args) do
    # Handle coordination request from Claude
    request_data = Map.merge(args, %{
      source: "claude_code",
      requested_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    })

    Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:coordination",
      {:coordination_request, request_data})

    {:ok, "Coordination request broadcast"}
  end

  defp query_prismatic_state(query) do
    case query do
      %{"type" => "agents"} ->
        get_agent_state()

      %{"type" => "tasks"} ->
        get_task_state()

      %{"type" => "system"} ->
        get_system_state()

      %{"type" => "blackboard", "frame" => frame} ->
        get_blackboard_state(frame)

      _ ->
        {:error, "Unknown query type"}
    end
  end

  defp get_agent_state do
    {:ok, messages} = Blackboard.query("agents")
    agents = Enum.map(messages, & &1.value)
    {:ok, %{agents: agents, count: length(agents)}}
  end

  defp get_task_state do
    {:ok, messages} = Blackboard.query("tasks")
    tasks = Enum.map(messages, & &1.value)
    {:ok, %{tasks: tasks, count: length(tasks)}}
  end

  defp get_system_state do
    {:ok, %{
      uptime_seconds: :wall_clock |> :erlang.statistics() |> elem(0) |> div(1000),
      memory_total: :total |> :erlang.memory() |> div(1024 * 1024),
      process_count: :erlang.system_info(:process_count),
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
    }}
  end

  defp get_blackboard_state(frame) do
    {:ok, messages} = Blackboard.query(frame)
    data = Enum.reduce(messages, %{}, fn msg, acc ->
      Map.put(acc, msg.key, msg.value)
    end)
    {:ok, data}
  end
end
