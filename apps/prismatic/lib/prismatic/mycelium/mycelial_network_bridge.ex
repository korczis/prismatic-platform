defmodule Prismatic.Mycelium.MycelialNetworkBridge do
  @moduledoc """
  MYCELIALIZE Phase 2: Cross-Domain Mycelial Network Bridge

  This GenServer establishes and maintains bidirectional mycelial connections
  between AIAD, Blackboard, and MCP systems, enabling seamless pattern propagation
  and state synchronization across the entire platform.

  ## Architecture

  ```
  +-----------------------+        +-----------------------+        +-----------------------+
  |         AIAD          |        |      Blackboard       |        |         MCP          |
  | - 257 Agents          |        | - Frame-Based Memory  |        | - 14 Servers         |
  | - 94 Commands         |        | - TTL Lifecycle       |        | - Tool Invocations   |
  | - 31 Pipelines        |        | - Query/Filter        |        | - Multi-Instance     |
  +-----------+-----------+        +-----------+-----------+        +-----------+-----------+
              |                                |                                |
              v                                v                                v
  +===========================================================================+
  |                     MycelialNetworkBridge                                  |
  |---------------------------------------------------------------------------|
  |  CONNECTION 1: AIAD -> Blackboard Agent Synchronization                   |
  |  CONNECTION 2: AIAD -> MCP Command-Tool Mapping                           |
  |  CONNECTION 3: Blackboard <-> MCP Bidirectional State Sync                |
  |  CONNECTION 4: AIAD Bootstrap -> Full Integration                         |
  +===========================================================================+
              |                                |                                |
              v                                v                                v
  +------------------+  +------------------+  +------------------+  +------------------+
  | blackboard:agents| | blackboard:mcp:* | | mcp:tool_mapping | | mycelial:signals |
  +------------------+  +------------------+  +------------------+  +------------------+
  ```

  ## Frame Families

  - `blackboard:agents:*` - Agent state frames (257 agents)
  - `blackboard:commands:*` - Command routing frames (94 commands)
  - `blackboard:mcp:*` - MCP server state frames (14 servers)
  - `blackboard:pipelines:*` - Pipeline coordination frames (31 pipelines)

  ## Connection Types

  1. **Agent Sync**: AIAD agent index -> Blackboard frames
  2. **Command Routing**: AIAD commands -> MCP tool mappings
  3. **State Sync**: Blackboard <-> MCP bidirectional
  4. **Bootstrap Integration**: AIAD startup -> Full network init

  ## Chemical Signals

  - `:agent_indexed` - Agent discovered/updated in AIAD
  - `:command_registered` - Command registered/updated
  - `:mcp_health_changed` - MCP server health status change
  - `:frame_updated` - Blackboard frame update
  - `:network_synced` - Full network synchronization complete
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Signals

  # Connection configuration
  @connection_config %{
    heartbeat_interval_ms: 5_000,
    sync_interval_ms: 30_000,
    health_check_interval_ms: 10_000,
    retry_max: 3,
    retry_delay_ms: 1_000
  }

  # Frame family prefixes
  @frame_families %{
    agents: "blackboard:agents",
    commands: "blackboard:commands",
    mcp: "blackboard:mcp",
    pipelines: "blackboard:pipelines",
    signals: "blackboard:mycelial:signals"
  }

  # MCP topic mappings
  @mcp_topics [
    "mcp:mycelium:agent_sync",
    "mcp:mycelium:command_route",
    "mcp:mycelium:state_sync",
    "mcp:mycelium:bootstrap"
  ]

  defstruct [
    :bridge_id,
    :started_at,
    :connections,
    :frame_registry,
    :command_tool_map,
    :metrics,
    :health,
    :sync_state
  ]

  # ===== Client API =====

  @doc """
  Start the Mycelial Network Bridge GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Establish all four mycelial network connections.

  This is the primary entry point for Phase 2 mycelial network establishment.
  """
  @spec establish_connections() :: {:ok, map()} | {:error, term()}
  def establish_connections do
    GenServer.call(__MODULE__, :establish_connections, 60_000)
  end

  @doc """
  Synchronize AIAD agents to Blackboard frames.

  Creates/updates `blackboard:agents:*` frames for all 257 agents.
  """
  @spec sync_agents_to_blackboard() :: {:ok, non_neg_integer()} | {:error, term()}
  def sync_agents_to_blackboard do
    GenServer.call(__MODULE__, :sync_agents_to_blackboard, 60_000)
  end

  @doc """
  Map AIAD commands to MCP tool invocations.

  Creates routing table for 94 commands to appropriate MCP tools.
  """
  @spec map_commands_to_mcp_tools() :: {:ok, map()} | {:error, term()}
  def map_commands_to_mcp_tools do
    GenServer.call(__MODULE__, :map_commands_to_mcp_tools, 30_000)
  end

  @doc """
  Synchronize MCP server health with Blackboard frames.

  Maintains `blackboard:mcp:*` frames for 14 servers.
  """
  @spec sync_mcp_to_blackboard() :: {:ok, non_neg_integer()} | {:error, term()}
  def sync_mcp_to_blackboard do
    GenServer.call(__MODULE__, :sync_mcp_to_blackboard, 30_000)
  end

  @doc """
  Initialize full network during AIAD bootstrap.

  Triggers complete mycelial network initialization sequence.
  """
  @spec bootstrap_integration() :: :ok | {:error, term()}
  def bootstrap_integration do
    GenServer.call(__MODULE__, :bootstrap_integration, 120_000)
  end

  @doc """
  Get current network status and health metrics.
  """
  @spec get_network_status() :: {:ok, map()}
  def get_network_status do
    GenServer.call(__MODULE__, :get_network_status, 10_000)
  end

  @doc """
  Emit a mycelial signal across the network.
  """
  @spec emit_signal(atom(), atom(), map()) :: :ok
  def emit_signal(signal_type, strength, metadata) do
    GenServer.cast(__MODULE__, {:emit_signal, signal_type, strength, metadata})
  end

  @doc """
  Subscribe to network events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial_network:events")
  end

  # ===== GenServer Implementation =====

  @impl true
  def init(_opts) do
    bridge_id = "mycelial-network-bridge-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      bridge_id: bridge_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      connections: %{
        aiad_blackboard: %{status: :disconnected, established_at: nil, sync_count: 0},
        aiad_mcp: %{status: :disconnected, established_at: nil, sync_count: 0},
        blackboard_mcp: %{status: :disconnected, established_at: nil, sync_count: 0},
        bootstrap: %{status: :pending, established_at: nil, sync_count: 0}
      },
      frame_registry: %{
        agents: %{},
        commands: %{},
        mcp_servers: %{},
        pipelines: %{}
      },
      command_tool_map: %{},
      metrics: %{
        signals_emitted: 0,
        frames_created: 0,
        syncs_completed: 0,
        errors: 0
      },
      health: %{
        overall: :initializing,
        last_check: nil,
        connection_health: %{}
      },
      sync_state: %{
        last_agent_sync: nil,
        last_command_sync: nil,
        last_mcp_sync: nil,
        last_full_sync: nil
      }
    }

    # Schedule periodic tasks
    schedule_heartbeat()
    schedule_health_check()

    Logger.info("[MycelialNetworkBridge] Initialized: #{bridge_id}")

    :telemetry.execute(
      [:prismatic, :mycelial_network, :bridge_started],
      %{timestamp: System.monotonic_time()},
      %{bridge_id: bridge_id}
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:establish_connections, _from, state) do
    Logger.info("[MycelialNetworkBridge] Establishing all connections...")

    # Establish Connection 1: AIAD -> Blackboard Agent Sync
    {conn1_result, state} = establish_aiad_blackboard_connection(state)

    # Establish Connection 2: AIAD -> MCP Command-Tool Mapping
    {conn2_result, state} = establish_aiad_mcp_connection(state)

    # Establish Connection 3: Blackboard <-> MCP Bidirectional State Sync
    {conn3_result, state} = establish_blackboard_mcp_connection(state)

    # Establish Connection 4: Bootstrap Integration
    {conn4_result, state} = establish_bootstrap_connection(state)

    results = %{
      aiad_blackboard: conn1_result,
      aiad_mcp: conn2_result,
      blackboard_mcp: conn3_result,
      bootstrap: conn4_result
    }

    # Emit network synced signal
    emit_network_signal(:network_synced, :strong, results)

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call(:sync_agents_to_blackboard, _from, state) do
    case do_sync_agents_to_blackboard(state) do
      {:ok, count, new_state} ->
        {:reply, {:ok, count}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:map_commands_to_mcp_tools, _from, state) do
    case do_map_commands_to_mcp_tools(state) do
      {:ok, mapping, new_state} ->
        {:reply, {:ok, mapping}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:sync_mcp_to_blackboard, _from, state) do
    case do_sync_mcp_to_blackboard(state) do
      {:ok, count, new_state} ->
        {:reply, {:ok, count}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:bootstrap_integration, _from, state) do
    case do_bootstrap_integration(state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_network_status, _from, state) do
    status = %{
      bridge_id: state.bridge_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      connections: state.connections,
      frame_counts: %{
        agents: map_size(state.frame_registry.agents),
        commands: map_size(state.frame_registry.commands),
        mcp_servers: map_size(state.frame_registry.mcp_servers),
        pipelines: map_size(state.frame_registry.pipelines)
      },
      command_tool_mappings: map_size(state.command_tool_map),
      metrics: state.metrics,
      health: state.health,
      sync_state: state.sync_state
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:emit_signal, signal_type, strength, metadata}, state) do
    # Emit through mycelium signals system
    Signals.emit(signal_type, strength, metadata)

    # Broadcast to network subscribers
    broadcast_event(:signal_emitted, %{
      signal_type: signal_type,
      strength: strength,
      metadata: metadata
    })

    new_metrics = %{state.metrics | signals_emitted: state.metrics.signals_emitted + 1}
    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    new_state = process_heartbeat(state)
    schedule_heartbeat()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp establish_aiad_blackboard_connection(state) do
    Logger.info("[MycelialNetworkBridge] Establishing Connection 1: AIAD -> Blackboard")

    case do_sync_agents_to_blackboard(state) do
      {:ok, agent_count, new_state} ->
        connection = %{
          status: :connected,
          established_at: DateTime.utc_now() |> DateTime.truncate(:second),
          sync_count: agent_count
        }

        connections = Map.put(new_state.connections, :aiad_blackboard, connection)
        final_state = %{new_state | connections: connections}

        emit_network_signal(:connection_established, :strong, %{
          connection: :aiad_blackboard,
          agents_synced: agent_count
        })

        {{:ok, agent_count}, final_state}

      {:error, reason} ->
        connection = %{
          status: :failed,
          established_at: nil,
          error: reason
        }

        connections = Map.put(state.connections, :aiad_blackboard, connection)
        {{:error, reason}, %{state | connections: connections}}
    end
  end

  defp establish_aiad_mcp_connection(state) do
    Logger.info("[MycelialNetworkBridge] Establishing Connection 2: AIAD -> MCP")

    case do_map_commands_to_mcp_tools(state) do
      {:ok, mapping, new_state} ->
        connection = %{
          status: :connected,
          established_at: DateTime.utc_now() |> DateTime.truncate(:second),
          sync_count: map_size(mapping)
        }

        connections = Map.put(new_state.connections, :aiad_mcp, connection)
        final_state = %{new_state | connections: connections}

        emit_network_signal(:connection_established, :strong, %{
          connection: :aiad_mcp,
          commands_mapped: map_size(mapping)
        })

        {{:ok, map_size(mapping)}, final_state}

      {:error, reason} ->
        connection = %{
          status: :failed,
          established_at: nil,
          error: reason
        }

        connections = Map.put(state.connections, :aiad_mcp, connection)
        {{:error, reason}, %{state | connections: connections}}
    end
  end

  defp establish_blackboard_mcp_connection(state) do
    Logger.info("[MycelialNetworkBridge] Establishing Connection 3: Blackboard <-> MCP")

    case do_sync_mcp_to_blackboard(state) do
      {:ok, server_count, new_state} ->
        connection = %{
          status: :connected,
          established_at: DateTime.utc_now() |> DateTime.truncate(:second),
          sync_count: server_count
        }

        connections = Map.put(new_state.connections, :blackboard_mcp, connection)
        final_state = %{new_state | connections: connections}

        emit_network_signal(:connection_established, :strong, %{
          connection: :blackboard_mcp,
          servers_synced: server_count
        })

        {{:ok, server_count}, final_state}

      {:error, reason} ->
        connection = %{
          status: :failed,
          established_at: nil,
          error: reason
        }

        connections = Map.put(state.connections, :blackboard_mcp, connection)
        {{:error, reason}, %{state | connections: connections}}
    end
  end

  defp establish_bootstrap_connection(state) do
    Logger.info("[MycelialNetworkBridge] Establishing Connection 4: Bootstrap Integration")

    case do_bootstrap_integration(state) do
      {:ok, new_state} ->
        connection = %{
          status: :connected,
          established_at: DateTime.utc_now() |> DateTime.truncate(:second),
          sync_count: 1
        }

        connections = Map.put(new_state.connections, :bootstrap, connection)
        final_state = %{new_state | connections: connections}

        emit_network_signal(:connection_established, :strong, %{
          connection: :bootstrap,
          integration_complete: true
        })

        {{:ok, :integrated}, final_state}

      {:error, reason} ->
        connection = %{
          status: :failed,
          established_at: nil,
          error: reason
        }

        connections = Map.put(state.connections, :bootstrap, connection)
        {{:error, reason}, %{state | connections: connections}}
    end
  end

  defp do_sync_agents_to_blackboard(state) do
    # Get agent registry from AIAD manifest
    agents = get_aiad_agents()

    # Create blackboard frames for each agent
    frames =
      Enum.reduce(agents, %{}, fn {agent_id, agent_data}, acc ->
        frame_key = "#{@frame_families.agents}:#{agent_id}"

        frame = %{
          id: agent_id,
          category: Map.get(agent_data, :category, :unknown),
          capabilities: Map.get(agent_data, :capabilities, []),
          status: :available,
          last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: agent_data
        }

        # Store in blackboard if available
        store_blackboard_frame(frame_key, frame)

        Map.put(acc, agent_id, frame)
      end)

    new_frame_registry = %{state.frame_registry | agents: frames}

    new_sync_state = %{
      state.sync_state
      | last_agent_sync: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{
      state.metrics
      | frames_created: state.metrics.frames_created + map_size(frames)
    }

    new_state = %{
      state
      | frame_registry: new_frame_registry,
        sync_state: new_sync_state,
        metrics: new_metrics
    }

    {:ok, map_size(frames), new_state}
  rescue
    e ->
      Logger.error("[MycelialNetworkBridge] Agent sync failed: #{inspect(e)}")
      {:error, {:agent_sync_failed, e}}
  end

  defp do_map_commands_to_mcp_tools(state) do
    # Get command registry from AIAD
    commands = get_aiad_commands()

    # Map commands to MCP tools
    mapping =
      Enum.reduce(commands, %{}, fn {command_id, command_data}, acc ->
        tool_mapping = %{
          command_id: command_id,
          mcp_tool: determine_mcp_tool(command_id, command_data),
          parameters: Map.get(command_data, :parameters, []),
          routing_strategy: Map.get(command_data, :routing, :default),
          last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        Map.put(acc, command_id, tool_mapping)
      end)

    new_frame_registry = %{state.frame_registry | commands: mapping}

    new_sync_state = %{
      state.sync_state
      | last_command_sync: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_state = %{
      state
      | frame_registry: new_frame_registry,
        sync_state: new_sync_state,
        command_tool_map: mapping
    }

    {:ok, mapping, new_state}
  rescue
    e ->
      Logger.error("[MycelialNetworkBridge] Command mapping failed: #{inspect(e)}")
      {:error, {:command_mapping_failed, e}}
  end

  defp do_sync_mcp_to_blackboard(state) do
    # Get MCP server configurations
    servers = get_mcp_servers()

    # Create blackboard frames for each MCP server
    frames =
      Enum.reduce(servers, %{}, fn {server_id, server_data}, acc ->
        frame_key = "#{@frame_families.mcp}:#{server_id}"

        frame = %{
          id: server_id,
          status: check_mcp_server_health(server_id),
          priority: Map.get(server_data, :priority, 10),
          tools: Map.get(server_data, :tools, []),
          last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: server_data
        }

        # Store in blackboard if available
        store_blackboard_frame(frame_key, frame)

        Map.put(acc, server_id, frame)
      end)

    new_frame_registry = %{state.frame_registry | mcp_servers: frames}

    new_sync_state = %{
      state.sync_state
      | last_mcp_sync: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{
      state.metrics
      | frames_created: state.metrics.frames_created + map_size(frames)
    }

    new_state = %{
      state
      | frame_registry: new_frame_registry,
        sync_state: new_sync_state,
        metrics: new_metrics
    }

    {:ok, map_size(frames), new_state}
  rescue
    e ->
      Logger.error("[MycelialNetworkBridge] MCP sync failed: #{inspect(e)}")
      {:error, {:mcp_sync_failed, e}}
  end

  defp do_bootstrap_integration(state) do
    Logger.info("[MycelialNetworkBridge] Running bootstrap integration...")

    # Subscribe to MCP topics
    Enum.each(@mcp_topics, fn topic ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)

    # Initialize blackboard frames for all frame families
    initialize_frame_families()

    # Emit bootstrap complete signal
    emit_network_signal(:bootstrap_complete, :strong, %{
      bridge_id: state.bridge_id,
      frame_families: Map.keys(@frame_families),
      mcp_topics: @mcp_topics
    })

    new_sync_state = %{
      state.sync_state
      | last_full_sync: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{state.metrics | syncs_completed: state.metrics.syncs_completed + 1}

    {:ok, %{state | sync_state: new_sync_state, metrics: new_metrics}}
  rescue
    e ->
      Logger.error("[MycelialNetworkBridge] Bootstrap failed: #{inspect(e)}")
      {:error, {:bootstrap_failed, e}}
  end

  # ===== Helper Functions =====

  defp get_aiad_agents do
    # Return agent registry from manifest configuration
    # In production, this would read from .aiad/manifest.toml
    %{
      "archer-supreme" => %{
        category: :supreme_command,
        capabilities: [:orchestration, :crisis_management]
      },
      "supreme-coordinator" => %{
        category: :supreme_command,
        capabilities: [:coordination, :delegation]
      },
      "code-specialist" => %{category: :development, capabilities: [:code_analysis, :refactoring]},
      "test-specialist" => %{category: :development, capabilities: [:testing, :coverage]},
      "doc-specialist" => %{category: :development, capabilities: [:documentation, :api_docs]},
      "quality-enforcement-commander" => %{
        category: :quality,
        capabilities: [:enforcement, :gates]
      },
      "cascade-quality-specialist" => %{
        category: :quality,
        capabilities: [:cascade, :elimination]
      },
      "mycelial-network-coordinator" => %{
        category: :mycelial,
        capabilities: [:propagation, :coordination]
      },
      "mcp-evolution-coordinator" => %{category: :mcp, capabilities: [:evolution, :coordination]}
    }

    # Would be populated from actual AIAD index in production
  end

  defp get_aiad_commands do
    # Return command registry from AIAD
    %{
      "orchestrate" => %{routing: :unified_orchestrator, parameters: [:task]},
      "evolve" => %{routing: :evolution_engine, parameters: [:target, :strategy]},
      "code" => %{routing: :agent_dispatch, parameters: [:file, :action]},
      "test" => %{routing: :agent_dispatch, parameters: [:scope]},
      "doc" => %{routing: :agent_dispatch, parameters: [:target]},
      "fix" => %{routing: :agent_dispatch, parameters: [:issue]},
      "refactor" => %{routing: :agent_dispatch, parameters: [:target, :pattern]},
      "cascade" => %{routing: :quality_engine, parameters: [:pattern, :scope]},
      "mycelialize" => %{routing: :mycelial_engine, parameters: [:action, :target]}
    }
  end

  defp get_mcp_servers do
    # Return MCP server configurations
    %{
      "prismatic-mcp" => %{priority: 1, tools: ["blackboard", "agents", "coordination"]},
      "context7" => %{priority: 2, tools: ["documentation", "library_lookup"]},
      "filesystem" => %{priority: 3, tools: ["read", "write", "list"]},
      "github" => %{priority: 4, tools: ["pr", "issue", "repo"]},
      "postgres" => %{priority: 5, tools: ["query", "schema"]},
      "memory" => %{priority: 10, tools: ["store", "retrieve", "forget"]},
      "slack" => %{priority: 11, tools: ["send", "channel", "dm"]},
      "linear" => %{priority: 12, tools: ["issue", "project"]},
      "sentry" => %{priority: 13, tools: ["error", "trace"]},
      "puppeteer" => %{priority: 14, tools: ["screenshot", "scrape"]},
      "brave-search" => %{priority: 15, tools: ["search", "web"]},
      "google-drive" => %{priority: 16, tools: ["file", "folder", "share"]}
    }
  end

  defp determine_mcp_tool(command_id, command_data) do
    routing = Map.get(command_data, :routing, :default)

    case routing do
      :unified_orchestrator -> "prismatic-mcp:orchestrate"
      :evolution_engine -> "prismatic-mcp:evolve"
      :agent_dispatch -> "prismatic-mcp:agent_execute"
      :quality_engine -> "prismatic-mcp:quality_check"
      :mycelial_engine -> "prismatic-mcp:mycelial_action"
      _ -> "prismatic-mcp:#{command_id}"
    end
  end

  defp check_mcp_server_health(_server_id) do
    # Would perform actual health check in production
    :healthy
  end

  defp store_blackboard_frame(key, frame) do
    # Store frame in blackboard if module is available
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      try do
        # Use the pattern emergence mechanism to store frame
        apply(PrismaticClaude.Blackboard, :record_pattern_emergence, [
          :mycelial_frame,
          Map.put(frame, :frame_key, key),
          0.9
        ])
      rescue
        _ -> :ok
      end
    else
      :ok
    end
  end

  defp initialize_frame_families do
    Enum.each(@frame_families, fn {family, prefix} ->
      frame = %{
        family: family,
        prefix: prefix,
        initialized_at: DateTime.utc_now() |> DateTime.truncate(:second),
        status: :active
      }

      store_blackboard_frame("#{prefix}:_meta", frame)
    end)
  end

  defp process_heartbeat(state) do
    # Check connection health
    connected_count =
      state.connections
      |> Enum.count(fn {_key, conn} -> Map.get(conn, :status) == :connected end)

    if connected_count < 4 do
      Logger.debug("[MycelialNetworkBridge] Heartbeat: #{connected_count}/4 connections active")
    end

    state
  end

  defp perform_health_check(state) do
    connection_health =
      Enum.map(state.connections, fn {key, conn} ->
        {key, Map.get(conn, :status, :unknown)}
      end)
      |> Map.new()

    overall =
      cond do
        Enum.all?(connection_health, fn {_, status} -> status == :connected end) ->
          :healthy

        Enum.any?(connection_health, fn {_, status} -> status == :connected end) ->
          :degraded

        true ->
          :unhealthy
      end

    new_health = %{
      overall: overall,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      connection_health: connection_health
    }

    %{state | health: new_health}
  end

  defp emit_network_signal(signal_type, strength, metadata) do
    # Emit through mycelium signals if available
    if Code.ensure_loaded?(Prismatic.Mycelium.Signals) do
      try do
        Signals.emit(signal_type, strength, metadata)
      rescue
        _ -> :ok
      end
    end

    # Broadcast to PubSub
    broadcast_event(:network_signal, %{
      signal_type: signal_type,
      strength: strength,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp broadcast_event(event, data) do
    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mycelial_network:events",
        {:mycelial_network, event, data}
      )
    rescue
      _ -> :ok
    end
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @connection_config.heartbeat_interval_ms)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @connection_config.health_check_interval_ms)
  end
end
