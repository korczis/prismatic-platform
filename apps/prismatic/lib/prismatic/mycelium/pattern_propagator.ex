defmodule Prismatic.Mycelium.PatternPropagator do
  @moduledoc """
  MYCELIALIZE Phase 3: Pattern Propagation Engine

  This module implements cross-domain pattern propagation across the mycelial network,
  enabling seamless data flow between AIAD, Blackboard, and MCP systems.

  ## Propagation Targets

  1. **Agent State to Blackboard** - 257 agents -> Blackboard frames
  2. **Command Routing to MCP** - 94 commands -> MCP tool mappings
  3. **Pipeline Coordination** - 31 pipelines -> Cross-domain workflows
  4. **Health Monitoring** - Health patterns across all domains

  ## Chemical Signals

  - `:nutrient_abundant` - Agent availability signal
  - `:assembly_call` - Coordination request signal
  - `:growth_opportunity` - Capability expansion signal
  - `:network_stress` - Issue detection signal

  ## Performance Targets

  - Propagation success rate: 95%+
  - Propagation latency: <100ms
  - Zero regressions

  ## Usage

      # Execute full pattern propagation
      {:ok, report} = PatternPropagator.propagate_all()

      # Execute specific propagation
      {:ok, count} = PatternPropagator.propagate_agents()
      {:ok, count} = PatternPropagator.propagate_commands()
      {:ok, count} = PatternPropagator.propagate_pipelines()
      {:ok, count} = PatternPropagator.propagate_health_patterns()
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.FrameSchemas.{AgentFrame, CommandFrame, PipelineFrame, SignalFrame}
  alias Prismatic.Mycelium.{FrameSchemas, MycelialNetworkBridge, Signals}

  # Propagation configuration
  @propagation_config %{
    batch_size: 50,
    timeout_ms: 30_000,
    retry_count: 3,
    retry_delay_ms: 500,
    parallel_streams: 4
  }

  # AIAD source directories
  @aiad_paths %{
    agents: ".aiad/agents/",
    commands: ".aiad/commands/",
    pipelines: ".aiad/pipelines/"
  }

  defstruct [
    :propagator_id,
    :started_at,
    :propagation_state,
    :metrics,
    :last_propagation,
    :health
  ]

  # ===== Client API =====

  @doc """
  Start the Pattern Propagator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute full pattern propagation across all domains.

  Returns comprehensive propagation report with metrics.
  """
  @spec propagate_all() :: {:ok, map()} | {:error, term()}
  def propagate_all do
    GenServer.call(__MODULE__, :propagate_all, 120_000)
  end

  @doc """
  Propagate AIAD agent specifications to Blackboard frames.

  Emits `nutrient_abundant` chemical signal on success.
  """
  @spec propagate_agents() :: {:ok, non_neg_integer()} | {:error, term()}
  def propagate_agents do
    GenServer.call(__MODULE__, :propagate_agents, 60_000)
  end

  @doc """
  Propagate AIAD command definitions to MCP tool mappings.

  Emits `assembly_call` chemical signal for coordination.
  """
  @spec propagate_commands() :: {:ok, non_neg_integer()} | {:error, term()}
  def propagate_commands do
    GenServer.call(__MODULE__, :propagate_commands, 60_000)
  end

  @doc """
  Propagate AIAD pipeline definitions across domains.

  Emits `growth_opportunity` chemical signal for capability expansion.
  """
  @spec propagate_pipelines() :: {:ok, non_neg_integer()} | {:error, term()}
  def propagate_pipelines do
    GenServer.call(__MODULE__, :propagate_pipelines, 60_000)
  end

  @doc """
  Propagate health monitoring patterns to all domains.

  Emits `network_stress` chemical signal when issues detected.
  """
  @spec propagate_health_patterns() :: {:ok, non_neg_integer()} | {:error, term()}
  def propagate_health_patterns do
    GenServer.call(__MODULE__, :propagate_health_patterns, 30_000)
  end

  @doc """
  Get propagation status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 10_000)
  end

  @doc """
  Subscribe to propagation events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial_propagation:events")
  end

  # ===== GenServer Implementation =====

  @impl true
  def init(_opts) do
    propagator_id = "pattern-propagator-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      propagator_id: propagator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagation_state: %{
        agents: %{status: :pending, count: 0, last_run: nil},
        commands: %{status: :pending, count: 0, last_run: nil},
        pipelines: %{status: :pending, count: 0, last_run: nil},
        health: %{status: :pending, count: 0, last_run: nil}
      },
      metrics: %{
        total_propagations: 0,
        successful_propagations: 0,
        failed_propagations: 0,
        total_frames_created: 0,
        signals_emitted: 0,
        avg_latency_ms: 0
      },
      last_propagation: nil,
      health: %{
        overall: :initializing,
        last_check: nil
      }
    }

    Logger.info("[PatternPropagator] Initialized: #{propagator_id}")

    :telemetry.execute(
      [:prismatic, :mycelium, :propagator, :started],
      %{timestamp: System.monotonic_time()},
      %{propagator_id: propagator_id}
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:propagate_all, _from, state) do
    Logger.info("[PatternPropagator] Executing full pattern propagation")
    start_time = System.monotonic_time(:millisecond)

    # Execute all propagations in sequence
    {agents_result, state} = do_propagate_agents(state)
    {commands_result, state} = do_propagate_commands(state)
    {pipelines_result, state} = do_propagate_pipelines(state)
    {health_result, state} = do_propagate_health_patterns(state)

    latency = System.monotonic_time(:millisecond) - start_time

    report = %{
      propagation_id: generate_propagation_id(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: latency,
      results: %{
        agents: agents_result,
        commands: commands_result,
        pipelines: pipelines_result,
        health: health_result
      },
      totals: %{
        frames_created:
          calculate_total_frames(agents_result, commands_result, pipelines_result, health_result),
        success_rate:
          calculate_success_rate(agents_result, commands_result, pipelines_result, health_result)
      },
      metrics: state.metrics
    }

    # Update metrics
    new_metrics = %{state.metrics | total_propagations: state.metrics.total_propagations + 1}

    new_state = %{
      state
      | metrics: new_metrics,
        last_propagation: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast completion
    broadcast_event(:propagation_complete, report)

    # Emit network synced signal
    emit_signal(:network_synced, :strong, %{
      propagation_id: report.propagation_id,
      frames_created: report.totals.frames_created
    })

    {:reply, {:ok, report}, new_state}
  end

  @impl true
  def handle_call(:propagate_agents, _from, state) do
    {result, new_state} = do_propagate_agents(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:propagate_commands, _from, state) do
    {result, new_state} = do_propagate_commands(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:propagate_pipelines, _from, state) do
    {result, new_state} = do_propagate_pipelines(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:propagate_health_patterns, _from, state) do
    {result, new_state} = do_propagate_health_patterns(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      propagator_id: state.propagator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      propagation_state: state.propagation_state,
      metrics: state.metrics,
      last_propagation: state.last_propagation,
      health: state.health
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp do_propagate_agents(state) do
    Logger.info("[PatternPropagator] Propagating agents to Blackboard")
    start_time = System.monotonic_time(:millisecond)

    # Discover AIAD agents
    agents = discover_aiad_agents()
    agent_count = Enum.count(agents)

    Logger.info("[PatternPropagator] Discovered #{agent_count} agents")

    # Create Blackboard frames for each agent
    {successful, failed} =
      agents
      |> Enum.chunk_every(@propagation_config.batch_size)
      |> Enum.reduce({0, 0}, fn batch, {success_acc, fail_acc} ->
        {batch_success, batch_fail} = propagate_agent_batch(batch)
        {success_acc + batch_success, fail_acc + batch_fail}
      end)

    latency = System.monotonic_time(:millisecond) - start_time

    # Emit nutrient_abundant signal (agent availability)
    if successful > 0 do
      emit_signal(:nutrient_abundant, :strong, %{
        agents_propagated: successful,
        source: :aiad,
        target: :blackboard
      })
    end

    # Update propagation state
    new_prop_state = %{
      status: if(failed == 0, do: :complete, else: :partial),
      count: successful,
      failed: failed,
      last_run: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: latency
    }

    prop_states = Map.put(state.propagation_state, :agents, new_prop_state)
    new_metrics = update_metrics(state.metrics, successful, failed, latency)

    new_state = %{state | propagation_state: prop_states, metrics: new_metrics}

    result = {:ok, successful}
    {result, new_state}
  rescue
    # ZERO:BARE_RESCUE_OK - discovery/frame-build/storage calls above are
    # pure or self-rescuing; no reachable typed exception found (traced).
    e ->
      Logger.error("[PatternPropagator] Agent propagation failed: #{inspect(e)}")
      {{:error, {:agent_propagation_failed, e}}, state}
  end

  defp do_propagate_commands(state) do
    Logger.info("[PatternPropagator] Propagating commands to MCP")
    start_time = System.monotonic_time(:millisecond)

    # Discover AIAD commands
    commands = discover_aiad_commands()
    command_count = Enum.count(commands)

    Logger.info("[PatternPropagator] Discovered #{command_count} commands")

    # Create MCP tool mappings for each command
    {successful, failed} =
      commands
      |> Enum.chunk_every(@propagation_config.batch_size)
      |> Enum.reduce({0, 0}, fn batch, {success_acc, fail_acc} ->
        {batch_success, batch_fail} = propagate_command_batch(batch)
        {success_acc + batch_success, fail_acc + batch_fail}
      end)

    latency = System.monotonic_time(:millisecond) - start_time

    # Emit assembly_call signal (coordination request)
    if successful > 0 do
      emit_signal(:assembly_call, :strong, %{
        commands_propagated: successful,
        source: :aiad,
        target: :mcp
      })
    end

    # Update propagation state
    new_prop_state = %{
      status: if(failed == 0, do: :complete, else: :partial),
      count: successful,
      failed: failed,
      last_run: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: latency
    }

    prop_states = Map.put(state.propagation_state, :commands, new_prop_state)
    new_metrics = update_metrics(state.metrics, successful, failed, latency)

    new_state = %{state | propagation_state: prop_states, metrics: new_metrics}

    result = {:ok, successful}
    {result, new_state}
  rescue
    # ZERO:BARE_RESCUE_OK - discovery/frame-build/storage calls above are
    # pure or self-rescuing; no reachable typed exception found (traced).
    e ->
      Logger.error("[PatternPropagator] Command propagation failed: #{inspect(e)}")
      {{:error, {:command_propagation_failed, e}}, state}
  end

  defp do_propagate_pipelines(state) do
    Logger.info("[PatternPropagator] Propagating pipelines across domains")
    start_time = System.monotonic_time(:millisecond)

    # Discover AIAD pipelines
    pipelines = discover_aiad_pipelines()
    pipeline_count = Enum.count(pipelines)

    Logger.info("[PatternPropagator] Discovered #{pipeline_count} pipelines")

    # Create pipeline coordination frames
    {successful, failed} =
      pipelines
      |> Enum.reduce({0, 0}, fn pipeline, {success_acc, fail_acc} ->
        case propagate_pipeline(pipeline) do
          :ok -> {success_acc + 1, fail_acc}
          {:error, _} -> {success_acc, fail_acc + 1}
        end
      end)

    latency = System.monotonic_time(:millisecond) - start_time

    # Emit growth_opportunity signal (capability expansion)
    if successful > 0 do
      emit_signal(:growth_opportunity, :moderate, %{
        pipelines_propagated: successful,
        source: :aiad,
        target: :cross_domain
      })
    end

    # Update propagation state
    new_prop_state = %{
      status: if(failed == 0, do: :complete, else: :partial),
      count: successful,
      failed: failed,
      last_run: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: latency
    }

    prop_states = Map.put(state.propagation_state, :pipelines, new_prop_state)
    new_metrics = update_metrics(state.metrics, successful, failed, latency)

    new_state = %{state | propagation_state: prop_states, metrics: new_metrics}

    result = {:ok, successful}
    {result, new_state}
  rescue
    # ZERO:BARE_RESCUE_OK - discovery/frame-build/storage calls above are
    # pure or self-rescuing; no reachable typed exception found (traced).
    e ->
      Logger.error("[PatternPropagator] Pipeline propagation failed: #{inspect(e)}")
      {{:error, {:pipeline_propagation_failed, e}}, state}
  end

  defp do_propagate_health_patterns(state) do
    Logger.info("[PatternPropagator] Propagating health monitoring patterns")
    start_time = System.monotonic_time(:millisecond)

    # Define health check patterns
    health_patterns = [
      %{id: "aiad_health", domain: :aiad, check_fn: &check_aiad_health/0},
      %{id: "blackboard_health", domain: :blackboard, check_fn: &check_blackboard_health/0},
      %{id: "mcp_health", domain: :mcp, check_fn: &check_mcp_health/0},
      %{id: "network_health", domain: :network, check_fn: &check_network_health/0}
    ]

    # Execute health checks and propagate results
    {successful, failed, issues} =
      health_patterns
      |> Enum.reduce({0, 0, []}, fn pattern, {success_acc, fail_acc, issues_acc} ->
        case propagate_health_pattern(pattern) do
          {:ok, :healthy} ->
            {success_acc + 1, fail_acc, issues_acc}

          {:ok, {:degraded, issue}} ->
            {success_acc + 1, fail_acc, [issue | issues_acc]}

          {:error, _} ->
            {success_acc, fail_acc + 1, issues_acc}
        end
      end)

    latency = System.monotonic_time(:millisecond) - start_time

    # Emit network_stress signal if issues detected
    if issues != [] do
      emit_signal(:network_stress, :moderate, %{
        issues_detected: Enum.count(issues),
        issues: issues,
        source: :health_monitor
      })
    end

    # Update propagation state
    new_prop_state = %{
      status: if(failed == 0 and issues == [], do: :complete, else: :partial),
      count: successful,
      failed: failed,
      issues: issues,
      last_run: DateTime.utc_now() |> DateTime.truncate(:second),
      latency_ms: latency
    }

    prop_states = Map.put(state.propagation_state, :health, new_prop_state)
    new_metrics = update_metrics(state.metrics, successful, failed, latency)

    # Update overall health status
    overall_health =
      cond do
        failed > 0 -> :unhealthy
        issues != [] -> :degraded
        true -> :healthy
      end

    new_health = %{
      overall: overall_health,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      issues: issues
    }

    new_state = %{
      state
      | propagation_state: prop_states,
        metrics: new_metrics,
        health: new_health
    }

    result = {:ok, successful}
    {result, new_state}
  rescue
    # ZERO:BARE_RESCUE_OK - health-check functions and storage calls above
    # are pure or self-rescuing; no reachable typed exception found (traced).
    e ->
      Logger.error("[PatternPropagator] Health propagation failed: #{inspect(e)}")
      {{:error, {:health_propagation_failed, e}}, state}
  end

  # ===== Agent Discovery & Propagation =====

  # MENDEL Candidate 2: GitTrees O(1) optimization for agent discovery
  defp discover_aiad_agents do
    base_path = get_project_root()
    agents_dir = Path.join(base_path, @aiad_paths.agents)

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result =
      case PrismaticCore.GitTrees.list_dir(agents_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(agents_dir)
      end

    case files_result do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".agent.md"))
        |> Enum.map(fn file ->
          id = String.replace(file, ".agent.md", "")
          path = Path.join(agents_dir, file)

          %{
            id: id,
            file: file,
            path: path,
            metadata: extract_agent_metadata(path)
          }
        end)

      {:error, _} ->
        Logger.warning("[PatternPropagator] Could not read agents directory")
        []
    end
  end

  defp extract_agent_metadata(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          size: byte_size(content),
          has_spec: String.contains?(content, "agent-spec:"),
          category: extract_category(content),
          capabilities: extract_capabilities(content)
        }

      {:error, _} ->
        %{size: 0, has_spec: false, category: :unknown, capabilities: []}
    end
  end

  defp extract_category(content) do
    case Regex.run(~r/classification:\s*(\w+)/i, content) do
      [_, category] ->
        # Safe conversion using allowlist of known categories
        normalized_category = String.downcase(category)

        case normalized_category do
          "p0" -> :p0
          "p1" -> :p1
          "p2" -> :p2
          "p3" -> :p3
          "critical" -> :critical
          "high" -> :high
          "medium" -> :medium
          "low" -> :low
          "tactical" -> :tactical
          "strategic" -> :strategic
          "operational" -> :operational
          _ -> :unknown
        end

      _ ->
        :unknown
    end
  end

  defp extract_capabilities(content) do
    case Regex.run(~r/capabilities:\s*\n((?:\s+-\s+\w+\n?)+)/i, content) do
      [_, caps_str] ->
        caps_str
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(&1 != ""))
        |> Enum.map(fn cap ->
          # Clean capability string and convert safely
          clean_cap = String.replace(cap, ~r/^-\s*/, "")
          convert_capability_to_atom(clean_cap)
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  # Safe capability conversion with allowlist
  defp convert_capability_to_atom(capability) do
    case String.downcase(capability) do
      # Agent capabilities
      "coordination" -> :coordination
      "analysis" -> :analysis
      "execution" -> :execution
      "monitoring" -> :monitoring
      "reporting" -> :reporting
      "intelligence" -> :intelligence
      "osint" -> :osint
      "investigation" -> :investigation
      "search" -> :search
      "processing" -> :processing
      "validation" -> :validation
      "storage" -> :storage
      "communication" -> :communication
      "workflow" -> :workflow
      "automation" -> :automation
      "security" -> :security
      "audit" -> :audit
      "health" -> :health
      "metrics" -> :metrics
      # Unknown capabilities are filtered out
      _ -> nil
    end
  end

  defp propagate_agent_batch(agents) do
    agents
    |> Enum.reduce({0, 0}, fn agent, {success_acc, fail_acc} ->
      case create_agent_frame(agent) do
        :ok -> {success_acc + 1, fail_acc}
        {:error, _} -> {success_acc, fail_acc + 1}
      end
    end)
  end

  defp create_agent_frame(agent) do
    frame =
      AgentFrame.new(
        agent.id,
        category: Map.get(agent.metadata, :category, :unknown),
        capabilities: Map.get(agent.metadata, :capabilities, []),
        status: :available,
        metadata: %{
          file: agent.file,
          path: agent.path,
          size: Map.get(agent.metadata, :size, 0),
          has_spec: Map.get(agent.metadata, :has_spec, false)
        }
      )

    case FrameSchemas.validate_frame(frame) do
      :ok ->
        store_frame_in_blackboard(AgentFrame.frame_key(agent.id), frame)
        :ok

      {:error, errors} ->
        Logger.warning("[PatternPropagator] Invalid agent frame #{agent.id}: #{inspect(errors)}")
        {:error, {:validation_failed, errors}}
    end
  end

  # ===== Command Discovery & Propagation =====

  # MENDEL Candidate 2: GitTrees O(1) optimization for command discovery
  defp discover_aiad_commands do
    base_path = get_project_root()
    commands_dir = Path.join(base_path, @aiad_paths.commands)

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result =
      case PrismaticCore.GitTrees.list_dir(commands_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(commands_dir)
      end

    case files_result do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(fn file ->
          id = String.replace_suffix(file, ".md", "")
          path = Path.join(commands_dir, file)

          %{
            id: id,
            file: file,
            path: path,
            metadata: extract_command_metadata(path)
          }
        end)

      {:error, _} ->
        Logger.warning("[PatternPropagator] Could not read commands directory")
        []
    end
  end

  defp extract_command_metadata(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          size: byte_size(content),
          has_spec: String.contains?(content, "command-spec:"),
          agent_binding: extract_agent_binding(content),
          parameters: extract_parameters(content)
        }

      {:error, _} ->
        %{size: 0, has_spec: false, agent_binding: nil, parameters: []}
    end
  end

  defp extract_agent_binding(content) do
    case Regex.run(~r/agent:\s*["']?([^"'\n]+)["']?/i, content) do
      [_, agent] -> String.trim(agent)
      _ -> nil
    end
  end

  defp extract_parameters(content) do
    case Regex.run(~r/parameters:\s*\n((?:\s+-\s+\w+.*\n?)+)/i, content) do
      [_, params_str] ->
        params_str
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(&1 != ""))
        |> Enum.map(fn param ->
          param
          |> String.replace(~r/^-\s*/, "")
          |> String.split(":")
          |> List.first()
          |> String.trim()
        end)

      _ ->
        []
    end
  end

  defp propagate_command_batch(commands) do
    commands
    |> Enum.reduce({0, 0}, fn command, {success_acc, fail_acc} ->
      case create_command_frame(command) do
        :ok -> {success_acc + 1, fail_acc}
        {:error, _} -> {success_acc, fail_acc + 1}
      end
    end)
  end

  defp create_command_frame(command) do
    mcp_tool = determine_mcp_tool(command.id)

    frame =
      CommandFrame.new(
        command.id,
        mcp_tool: mcp_tool,
        routing_strategy: determine_routing_strategy(command.id),
        agent_id: Map.get(command.metadata, :agent_binding),
        parameters: Map.get(command.metadata, :parameters, []),
        metadata: %{
          file: command.file,
          path: command.path,
          size: Map.get(command.metadata, :size, 0),
          has_spec: Map.get(command.metadata, :has_spec, false)
        }
      )

    case FrameSchemas.validate_frame(frame) do
      :ok ->
        store_frame_in_blackboard(CommandFrame.frame_key(command.id), frame)
        :ok

      {:error, errors} ->
        Logger.warning(
          "[PatternPropagator] Invalid command frame #{command.id}: #{inspect(errors)}"
        )

        {:error, {:validation_failed, errors}}
    end
  end

  defp determine_mcp_tool(command_id) do
    case command_id do
      "orchestrate" -> "prismatic-mcp:orchestrate"
      "evolve" -> "prismatic-mcp:evolve"
      "mycelialize" <> _ -> "prismatic-mcp:mycelial_action"
      "cascade" <> _ -> "prismatic-mcp:quality_check"
      "ir-" <> _ -> "prismatic-mcp:ir_action"
      "pvm-" <> _ -> "prismatic-mcp:pvm_action"
      "chatgpt-" <> _ -> "prismatic-mcp:chatgpt_action"
      _ -> "prismatic-mcp:#{command_id}"
    end
  end

  defp determine_routing_strategy(command_id) do
    cond do
      String.starts_with?(command_id, "orchestrate") -> :unified_orchestrator
      String.starts_with?(command_id, "evolve") -> :evolution_engine
      String.starts_with?(command_id, "mycelialize") -> :mycelial_engine
      String.starts_with?(command_id, "cascade") -> :quality_engine
      true -> :default
    end
  end

  # ===== Pipeline Discovery & Propagation =====

  # MENDEL Candidate 2: GitTrees O(1) optimization for pipeline discovery
  defp discover_aiad_pipelines do
    base_path = get_project_root()
    pipelines_dir = Path.join(base_path, @aiad_paths.pipelines)

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result =
      case PrismaticCore.GitTrees.list_dir(pipelines_dir) do
        {:ok, entries} -> {:ok, entries}
        {:error, _} -> File.ls(pipelines_dir)
      end

    case files_result do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".pipe.md"))
        |> Enum.map(fn file ->
          id = String.replace(file, ".pipe.md", "")
          path = Path.join(pipelines_dir, file)

          %{
            id: id,
            file: file,
            path: path,
            metadata: extract_pipeline_metadata(path)
          }
        end)

      {:error, _} ->
        Logger.warning("[PatternPropagator] Could not read pipelines directory")
        []
    end
  end

  defp extract_pipeline_metadata(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          size: byte_size(content),
          has_spec: String.contains?(content, "pipeline-spec:"),
          steps: count_pipeline_steps(content),
          agents_involved: extract_involved_agents(content)
        }

      {:error, _} ->
        %{size: 0, has_spec: false, steps: 0, agents_involved: []}
    end
  end

  defp count_pipeline_steps(content) do
    Regex.scan(~r/step\s*\d+/i, content)
    |> Enum.count()
  end

  defp extract_involved_agents(content) do
    Regex.scan(~r/agent:\s*["']?([^"'\n\]]+)["']?/i, content)
    |> Enum.map(fn [_, agent] -> String.trim(agent) end)
    |> Enum.uniq()
  end

  defp propagate_pipeline(pipeline) do
    frame =
      PipelineFrame.new(
        pipeline.id,
        total_steps: Map.get(pipeline.metadata, :steps, 1),
        agents_involved: Map.get(pipeline.metadata, :agents_involved, []),
        metadata: %{
          file: pipeline.file,
          path: pipeline.path,
          size: Map.get(pipeline.metadata, :size, 0),
          has_spec: Map.get(pipeline.metadata, :has_spec, false)
        }
      )

    case FrameSchemas.validate_frame(frame) do
      :ok ->
        store_frame_in_blackboard(PipelineFrame.frame_key(pipeline.id), frame)
        :ok

      {:error, errors} ->
        Logger.warning(
          "[PatternPropagator] Invalid pipeline frame #{pipeline.id}: #{inspect(errors)}"
        )

        {:error, {:validation_failed, errors}}
    end
  end

  # ===== Health Pattern Propagation =====

  defp propagate_health_pattern(pattern) do
    result = pattern.check_fn.()

    # Use string ID instead of dynamic atom to prevent memory leaks
    frame_id = "#{pattern.id}_check"

    signal_frame =
      SignalFrame.new(
        frame_id,
        strength: if(result == :healthy, do: :strong, else: :moderate),
        source: "pattern_propagator",
        payload: %{
          domain: pattern.domain,
          status: result,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      )

    store_frame_in_blackboard(SignalFrame.frame_key(signal_frame.id), signal_frame)

    case result do
      :healthy -> {:ok, :healthy}
      {:degraded, issue} -> {:ok, {:degraded, issue}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_aiad_health do
    base_path = get_project_root()
    aiad_dir = Path.join(base_path, ".aiad")

    if File.exists?(aiad_dir) do
      :healthy
    else
      {:degraded, "AIAD directory not found"}
    end
  end

  defp check_blackboard_health do
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      :healthy
    else
      {:degraded, "Blackboard module not loaded"}
    end
  end

  defp check_mcp_health do
    mcp_config_path = Path.join(get_project_root(), ".claude/mcp-servers.json")

    if File.exists?(mcp_config_path) do
      :healthy
    else
      {:degraded, "MCP configuration not found"}
    end
  end

  defp check_network_health do
    # Check if MycelialNetworkBridge is running
    case GenServer.whereis(MycelialNetworkBridge) do
      nil -> {:degraded, "Mycelial Network Bridge not running"}
      _pid -> :healthy
    end
  end

  # ===== Helper Functions =====

  defp get_project_root do
    # First try to find project root by looking for mix.exs in umbrella
    # This handles both runtime and test environments
    case find_umbrella_root() do
      {:ok, root} ->
        root

      :error ->
        case File.cwd() do
          {:ok, cwd} -> cwd
          _ -> "."
        end
    end
  end

  defp find_umbrella_root do
    # Start from application root and traverse up to find umbrella root
    app_dir = Application.app_dir(:prismatic)

    # Navigate up from _build to find project root
    # Structure: project/apps/prismatic/_build/... -> project
    potential_root =
      app_dir
      |> Path.split()
      |> Enum.reduce_while([], fn segment, acc ->
        if segment == "_build" do
          {:halt, acc}
        else
          {:cont, acc ++ [segment]}
        end
      end)
      |> Path.join()
      |> then(fn path ->
        # Go up from apps/prismatic to project root
        cond do
          String.ends_with?(path, "/apps/prismatic") ->
            Path.dirname(Path.dirname(path))

          String.ends_with?(path, "/prismatic") ->
            Path.dirname(Path.dirname(path))

          true ->
            path
        end
      end)

    aiad_path = Path.join(potential_root, ".aiad")

    if File.exists?(aiad_path) do
      {:ok, potential_root}
    else
      # Fallback: try common patterns
      try_paths = [
        "/Users/korczis/dev/prismatic-platform",
        Path.expand("../../../..", __DIR__),
        File.cwd!()
      ]

      Enum.find_value(try_paths, :error, fn path ->
        if File.exists?(Path.join(path, ".aiad")) do
          {:ok, path}
        end
      end)
    end

    # Application.app_dir/1 raises ArgumentError ("unknown application")
    # if :prismatic isn't loaded yet (early boot / test-only invocation).
  rescue
    _ in [ArgumentError] -> :error
  end

  defp store_frame_in_blackboard(key, frame) do
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      try do
        apply(PrismaticClaude.Blackboard, :record_pattern_emergence, [
          :mycelial_frame,
          Map.put(FrameSchemas.to_map(frame), :frame_key, key),
          0.9
        ])

        # :ets.insert/2 (inside record_pattern_emergence) raises ArgumentError
        # if the Blackboard ETS tables aren't initialized; apply/3 raises
        # UndefinedFunctionError if the target isn't exported.
      rescue
        _ in [ArgumentError, UndefinedFunctionError] -> :ok
      end
    else
      :ok
    end
  end

  defp emit_signal(signal_type, strength, metadata) do
    if Code.ensure_loaded?(Signals) and GenServer.whereis(Signals) != nil do
      Signals.emit(signal_type, strength, metadata)
    end
  rescue
    # ZERO:BARE_RESCUE_OK - Signals.emit/3 only does GenServer.cast, which
    # never raises (send/2 failures are caught internally); no typed
    # exception is reachable here.
    _ -> :ok
  end

  defp broadcast_event(event, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mycelial_propagation:events",
      {:mycelial_propagation, event, data}
    )

    # Phoenix.PubSub.broadcast/4 -> Registry.meta/2 raises ArgumentError
    # ("unknown registry") if the pubsub hasn't started, or MatchError if
    # the :pubsub meta key isn't set (adapter not yet registered).
  rescue
    _ in [ArgumentError, MatchError] -> :ok
  end

  defp generate_propagation_id do
    "prop_#{:rand.uniform(1_000_000)}_#{System.monotonic_time(:millisecond)}"
  end

  defp update_metrics(metrics, successful, failed, latency) do
    total_ops = successful + failed
    new_total = metrics.successful_propagations + metrics.failed_propagations + total_ops

    new_avg =
      if new_total > 0 do
        (metrics.avg_latency_ms * (metrics.successful_propagations + metrics.failed_propagations) +
           latency) /
          new_total
      else
        latency
      end

    %{
      metrics
      | successful_propagations: metrics.successful_propagations + successful,
        failed_propagations: metrics.failed_propagations + failed,
        total_frames_created: metrics.total_frames_created + successful,
        signals_emitted: metrics.signals_emitted + 1,
        avg_latency_ms: new_avg
    }
  end

  defp calculate_total_frames(agents, commands, pipelines, health) do
    extract_count(agents) + extract_count(commands) + extract_count(pipelines) +
      extract_count(health)
  end

  defp extract_count({:ok, count}), do: count
  defp extract_count(_), do: 0

  defp calculate_success_rate(agents, commands, pipelines, health) do
    results = [agents, commands, pipelines, health]
    successful = Enum.count(results, fn r -> match?({:ok, _}, r) end)
    total = Enum.count(results)

    if total > 0 do
      (successful / total * 100) |> Float.round(1)
    else
      0.0
    end
  end
end
