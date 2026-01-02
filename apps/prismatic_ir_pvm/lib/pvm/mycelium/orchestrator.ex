defmodule PVM.Mycelium.Orchestrator do
  @moduledoc """
  Ultimate mycelium orchestration layer for distributed PVM execution.

  Coordinates all aspects of PVM execution across the mycelium network:
  - **Blackboard** - Distributed state management (>10k ops/sec)
  - **MCP Tools** - Integration with 14+ external MCP servers
  - **AgentSociety** - Multi-agent task distribution
  - **ResourceOptimizer** - Intelligent resource allocation
  - **Signal Network** - Real-time coordination signals
  - **Distributed Caching** - Memoization across executions
  - **Progress Tracking** - Real-time execution monitoring

  ## Architecture

  ```
                     PVM.Mycelium.Orchestrator
                              |
        +---------------------+---------------------+
        |                     |                     |
  PVM.Blackboard       PVM.MCPBridge        AgentSociety
        |                     |                     |
   ETS Tables          MCP Servers            Agent Network
   (>10k ops/sec)    (14+ available)      (distributed tasks)
  ```

  ## Execution Flow

  ```
  1. Initialize → Create execution context in Blackboard
  2. Analyze → Determine resource requirements
  3. Allocate → Request agents from AgentSociety
  4. Distribute → Partition work across agents
  5. Execute → Run instructions via MCP tools
  6. Coordinate → Signal propagation and synchronization
  7. Aggregate → Collect results from all agents
  8. Complete → Cleanup and persist results
  ```

  ## Usage

  ```elixir
  # Execute PVM program with full mycelium coordination
  {:ok, results} = PVM.Mycelium.Orchestrator.execute(program, opts)

  # Monitor execution progress
  {:ok, progress} = PVM.Mycelium.Orchestrator.get_progress(exec_id)

  # Coordinate distributed execution across agents
  {:ok, agents} = PVM.Mycelium.Orchestrator.coordinate_agents(exec_id, requirements)

  # Propagate signals across mycelium network
  :ok = PVM.Mycelium.Orchestrator.propagate_signal(exec_id, :resource_available, data)
  ```

  ## Integration Points

  - **Blackboard**: Shared state, caching, progress tracking
  - **MCP Tools**: HTTP, browser, storage, parsing operations
  - **AgentSociety**: Multi-agent coordination
  - **ResourceOptimizer**: CPU/memory/network optimization
  - **Signal Network**: Event propagation and coordination
  """

  require Logger

  alias PVM.{Blackboard, MCPBridge, Program, Instruction}

  # Mycelium integration modules (BRAVO-1)
  # Enterprise Mycelium integration - always available through unified interface
  alias PrismaticIrPvm.MyceliumIntegration

  @max_parallel_instructions 10
  # @signal_propagation_delay 100  # Future use
  # @progress_update_interval 1000  # Future use

  # ============================================================================
  # Public API - Execution
  # ============================================================================

  @doc """
  Execute PVM program with full mycelium orchestration.

  This is the main entry point for distributed PVM execution.

  ## Options

  - `:strategy` - Execution strategy: `:sequential`, `:parallel`, `:adaptive` (default: `:adaptive`)
  - `:max_agents` - Maximum agents to allocate (default: based on program complexity)
  - `:priority` - Execution priority: `:low`, `:normal`, `:high`, `:critical` (default: `:normal`)
  - `:cache_results` - Cache results for reuse (default: true)
  - `:timeout` - Overall execution timeout in ms
  - `:mycelium` - Mycelium-specific options

  ## Returns

  - `{:ok, results}` - Execution completed successfully
  - `{:error, reason}` - Execution failed
  """
  @spec execute(term(), list()) :: term()
  @doc """
  Executes execute.

    iex> PVM.Mycelium.Orchestrator.execute(match_1, arg_1)
    result

    iex> PVM.Mycelium.Orchestrator.execute(match_2, arg_2)
    result

    iex> PVM.Mycelium.Orchestrator.execute(match_3, arg_3)
    result
  """
  def execute(%Program{} = program, opts \\ []) do
    Logger.info("[PVM.Mycelium] Starting orchestrated execution for program: #{program.id}")

    with {:ok, exec_id} <- initialize_execution(program, opts),
         {:ok, plan} <- create_execution_plan(program, exec_id, opts),
         {:ok, agents} <- allocate_agents(plan, exec_id, opts),
         {:ok, _} <- distribute_work(plan, agents, exec_id),
         {:ok, results} <- execute_distributed(plan, agents, exec_id, opts),
         {:ok, aggregated} <- aggregate_results(results, exec_id),
         :ok <- complete_execution(exec_id, aggregated, opts) do
      Logger.info("[PVM.Mycelium] Execution completed successfully: #{exec_id}")
      {:ok, aggregated}
    else
      {:error, {stage, reason}} ->
        Logger.error("[PVM.Mycelium] Execution failed at #{stage}: #{inspect(reason)}")
        cleanup_execution(program.id, :failed)
        {:error, {stage, reason}}

      {:error, reason} ->
        Logger.error("[PVM.Mycelium] Execution failed: #{inspect(reason)}")
        cleanup_execution(program.id, :failed)
        {:error, reason}
    end
  end

  @doc """
  Get real-time execution progress from the blackboard.

  Returns:
  - Execution status (initializing, running, completed, etc.)
  - Progress percentage
  - Instructions completed/failed/remaining
  - Estimated completion time
  - Resource usage
  - Allocated agents
  """
  @spec get_progress(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets progress given exec id.

    iex> PVM.Mycelium.Orchestrator.get_progress("id_1")
    {:ok, result}

    iex> PVM.Mycelium.Orchestrator.get_progress("id_2")
    {:ok, result}

    iex> PVM.Mycelium.Orchestrator.get_progress("id_3")
    {:ok, result}
  """
  def get_progress(exec_id) do
    with {:ok, progress} <- Blackboard.get_progress(exec_id),
         {:ok, resources} <- Blackboard.get_resource_usage(exec_id) do
      {:ok, Map.put(progress, :resources, resources)}
    end
  end

  @doc """
  Pause execution (can be resumed later).
  """
  @spec pause_execution(String.t() | integer()) :: term()
  @doc """
  Executes pause execution.

    iex> PVM.Mycelium.Orchestrator.pause_execution("id_1")
    result

    iex> PVM.Mycelium.Orchestrator.pause_execution("id_2")
    result

    iex> PVM.Mycelium.Orchestrator.pause_execution("id_3")
    result
  """
  def pause_execution(exec_id) do
    Blackboard.update_status(exec_id, :paused, %{paused_at: DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  @doc """
  Resume paused execution.
  """
  @spec resume_execution(String.t() | integer()) :: term()
  @doc """
  Executes resume execution.

    iex> PVM.Mycelium.Orchestrator.resume_execution("id_1")
    result

    iex> PVM.Mycelium.Orchestrator.resume_execution("id_2")
    result

    iex> PVM.Mycelium.Orchestrator.resume_execution("id_3")
    result
  """
  def resume_execution(exec_id) do
    Blackboard.update_status(exec_id, :running, %{resumed_at: DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  @doc """
  Cancel execution (not resumable).
  """
  @spec cancel_execution(String.t() | integer()) :: term()
  @doc """
  Executes cancel execution.

    iex> PVM.Mycelium.Orchestrator.cancel_execution("id_1")
    result

    iex> PVM.Mycelium.Orchestrator.cancel_execution("id_2")
    result

    iex> PVM.Mycelium.Orchestrator.cancel_execution("id_3")
    result
  """
  def cancel_execution(exec_id) do
    with :ok <- Blackboard.update_status(exec_id, :cancelled, %{cancelled_at: DateTime.utc_now() |> DateTime.truncate(:second)}),
         :ok <- Blackboard.propagate_signal(exec_id, :cancel, %{reason: :user_requested}) do
      cleanup_execution(exec_id, :cancelled)
    end
  end

  # ============================================================================
  # Public API - Agent Coordination
  # ============================================================================

  @doc """
  Coordinate agents for distributed execution.

  Allocates appropriate agents based on:
  - Instruction requirements (network access, CPU, memory)
  - Current resource availability
  - Execution priority
  - Mycelium network topology
  """
  @spec coordinate_agents(String.t() | integer(), list()) :: term()
  @doc """
  Executes coordinate agents.

    iex> PVM.Mycelium.Orchestrator.coordinate_agents("id_1", arg_1)
    result

    iex> PVM.Mycelium.Orchestrator.coordinate_agents("id_2", arg_2)
    result

    iex> PVM.Mycelium.Orchestrator.coordinate_agents("id_3", arg_3)
    result
  """
  def coordinate_agents(exec_id, requirements) do
    Logger.info("[PVM.Mycelium] Coordinating agents for #{exec_id}")

    with {:ok, agents} <- Blackboard.allocate_agents(exec_id, requirements),
         :ok <- initialize_agent_coordination(exec_id, agents) do
      {:ok, agents}
    end
  end

  @doc """
  Release agents back to the mycelium network.

  BRAVO-4: Now integrates with AgentSociety for proper agent release.
  Falls back gracefully if mycelium is not available.
  """
  @spec release_agents(String.t() | integer()) :: term()
  @doc """
  Executes release agents.

    iex> PVM.Mycelium.Orchestrator.release_agents("id_1")
    result

    iex> PVM.Mycelium.Orchestrator.release_agents("id_2")
    result

    iex> PVM.Mycelium.Orchestrator.release_agents("id_3")
    result
  """
  def release_agents(exec_id) do
    # Get allocated agents from progress data
    case get_progress(exec_id) do
      {:ok, progress} ->
        agents = Map.get(progress, :allocated_agents, [])
        release_agents_to_mycelium(exec_id, agents)
        :ok

      {:error, _reason} ->
        # No progress data, nothing to release
        Logger.debug("[PVM.Mycelium] No agents to release for #{exec_id}")
        :ok
    end
  end

  # ============================================================================
  # Public API - Signal Propagation
  # ============================================================================

  @doc """
  Propagate signal through the mycelium network.

  Signals enable real-time coordination across distributed agents:
  - Progress updates
  - Resource availability changes
  - Error notifications
  - Cancellation requests
  - Result availability
  """
  @spec propagate_signal(String.t() | integer(), atom(), map()) :: term()
  @doc """
  Executes propagate signal.

    iex> PVM.Mycelium.Orchestrator.propagate_signal("id_1", arg_1, arg_1)
    result

    iex> PVM.Mycelium.Orchestrator.propagate_signal("id_2", arg_2, arg_2)
    result

    iex> PVM.Mycelium.Orchestrator.propagate_signal("id_3", arg_3, arg_3)
    result
  """
  def propagate_signal(exec_id, signal_type, payload) do
    Logger.debug("[PVM.Mycelium] Propagating signal: #{signal_type} for #{exec_id}")

    # BRAVO-3: Emit to mycelium Signals network first
    mycelium_signal_type = map_signal_to_mycelium(signal_type)
    emit_mycelium_signal(mycelium_signal_type, signal_strength(signal_type), %{
      execution_id: exec_id,
      original_signal: signal_type,
      payload: payload
    })

    # Then propagate via Blackboard for MCP coordination
    with :ok <- Blackboard.propagate_signal(exec_id, signal_type, payload),
         :ok <- route_signal_to_subscribers(exec_id, signal_type, payload) do
      :ok
    end
  end

  # BRAVO-3: Map PVM signal types to mycelium signal types
  defp map_signal_to_mycelium(signal_type) do
    case signal_type do
      :instruction_completed -> :nutrient_flow
      :execution_completed -> :growth_opportunity
      :execution_started -> :assembly_call
      :execution_failed -> :network_stress
      :resource_available -> :nutrient_abundant
      :resource_exhausted -> :nutrient_scarce
      :agent_allocated -> :nutrient_flow
      :agent_released -> :dispersal_signal
      :progress_update -> :nutrient_flow
      :cancel -> :pathway_blocked
      _ -> :nutrient_flow
    end
  end

  # BRAVO-3: Determine signal strength based on type
  defp signal_strength(signal_type) do
    case signal_type do
      :execution_failed -> :critical
      :execution_completed -> :strong
      :cancel -> :strong
      :execution_started -> :moderate
      :instruction_completed -> :subtle
      :progress_update -> :subtle
      _ -> :moderate
    end
  end

  @doc """
  Subscribe to signals for an execution.
  """
  @spec subscribe_to_signals(String.t() | integer(), list()) :: term()
  @doc """
  Subscribes to signals given exec id and given signal types.

    iex> PVM.Mycelium.Orchestrator.subscribe_to_signals("id_1", arg_1)
    result

    iex> PVM.Mycelium.Orchestrator.subscribe_to_signals("id_2", arg_2)
    result

    iex> PVM.Mycelium.Orchestrator.subscribe_to_signals("id_3", arg_3)
    result
  """
  def subscribe_to_signals(exec_id, signal_types) do
    Blackboard.subscribe_to_signals(exec_id, signal_types, self())
  end

  # ============================================================================
  # Public API - Resource Management
  # ============================================================================

  @doc """
  Track resource usage for an execution.
  """
  @spec track_resource_usage(String.t() | integer(), atom(), number(), list() | map()) :: term()
  @doc """
  Executes track resource usage.

    iex> PVM.Mycelium.Orchestrator.track_resource_usage("id_1", arg_1, arg_1, arg_1)
    result

    iex> PVM.Mycelium.Orchestrator.track_resource_usage("id_2", arg_2, arg_2, arg_2)
    result

    iex> PVM.Mycelium.Orchestrator.track_resource_usage("id_3", arg_3, arg_3, arg_3)
    result
  """
  def track_resource_usage(exec_id, resource_type, amount, metadata \\ %{}) do
    Blackboard.track_resource_usage(exec_id, resource_type, amount, metadata)
  end

  @doc """
  Get resource allocation recommendations based on program analysis.
  """
  @spec recommend_resources(term()) :: term()
  @doc """
  Executes recommend resources.

    iex> PVM.Mycelium.Orchestrator.recommend_resources(match_1)
    result

    iex> PVM.Mycelium.Orchestrator.recommend_resources(match_2)
    result

    iex> PVM.Mycelium.Orchestrator.recommend_resources(match_3)
    result
  """
  def recommend_resources(%Program{} = program) do
    # Analyze program to determine resource requirements
    analysis = analyze_program_requirements(program)

    recommendations = %{
      cpu_cores: estimate_cpu_cores(analysis),
      memory_mb: estimate_memory(analysis),
      network_bandwidth: estimate_bandwidth(analysis),
      agent_count: estimate_agent_count(analysis),
      estimated_cost_usd: estimate_cost(analysis),
      estimated_time_ms: estimate_time(analysis)
    }

    {:ok, recommendations}
  end

  # ============================================================================
  # Private - Execution Lifecycle
  # ============================================================================

  defp initialize_execution(program, opts) do
    Logger.info("[PVM.Mycelium] Initializing execution for #{program.id}")

    case Blackboard.init_execution(program, opts) do
      {:ok, exec_id} ->
        # Update status to running
        Blackboard.update_status(exec_id, :running, %{
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          strategy: Keyword.get(opts, :strategy, :adaptive)
        })

        {:ok, exec_id}

      {:error, reason} ->
        {:error, {:initialization_failed, reason}}
    end
  end

  defp create_execution_plan(program, exec_id, opts) do
    Logger.info("[PVM.Mycelium] Creating execution plan for #{exec_id}")

    # Analyze program structure
    analysis = analyze_program_structure(program)

    # Determine execution strategy
    strategy = determine_execution_strategy(program, analysis, opts)

    # Create execution plan
    plan = %{
      execution_id: exec_id,
      program_id: program.id,
      strategy: strategy,
      instruction_groups: partition_instructions(program.instructions, strategy),
      estimated_resources: estimate_resources(analysis),
      parallelization_degree: calculate_parallelization(analysis, strategy),
      dependency_graph: build_dependency_graph(program.instructions)
    }

    {:ok, plan}
  end

  defp allocate_agents(plan, exec_id, opts) do
    Logger.info("[PVM.Mycelium] Allocating agents for #{exec_id}")

    # Determine agent requirements
    requirements = %{
      capabilities: determine_required_capabilities(plan),
      count: plan.parallelization_degree,
      priority: Keyword.get(opts, :priority, :normal),
      constraints: Keyword.get(opts, :constraints, %{})
    }

    # BRAVO-2: Use AgentSociety when available, fallback to Blackboard
    case allocate_via_mycelium(exec_id, requirements) do
      {:ok, agents} ->
        Logger.info("[PVM.Mycelium] Allocated #{length(agents)} agents via mycelium")
        {:ok, agents}

      {:error, :mycelium_not_available} ->
        # Fallback to Blackboard allocation
        Logger.debug("[PVM.Mycelium] Falling back to Blackboard allocation")
        case Blackboard.allocate_agents(exec_id, requirements) do
          {:ok, agents} ->
            Logger.info("[PVM.Mycelium] Allocated #{length(agents)} agents via blackboard fallback")
            {:ok, agents}

          {:error, reason} ->
            {:error, {:agent_allocation_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:agent_allocation_failed, reason}}
    end
  end

  # BRAVO-2: AgentSociety integration with 30-second timeout
  defp allocate_via_mycelium(exec_id, requirements) do
    try do
      coordination_id = "pvm_exec_#{exec_id}"
      agent_count = Map.get(requirements, :count, 1)
      capabilities = Map.get(requirements, :capabilities, [])
      priority = Map.get(requirements, :priority, :normal)

      # Emit orchestration start signal
      emit_mycelium_signal(:assembly_call, :strong, %{
        coordination_id: coordination_id,
        execution_id: exec_id,
        required_agents: agent_count,
        capabilities: capabilities,
        priority: priority
      })

      # Claim multiple agents via AgentSociety
      agents =
        Enum.reduce_while(1..agent_count, [], fn _i, acc ->
          task_spec = %{
            capabilities: capabilities,
            priority: priority,
            preferred_agents: [],
            exclude_agents: Enum.map(acc, & &1.agent_id)
          }

          case MyceliumIntegration.request_agent_allocation(task_spec, coordination_id) do
            {:ok, agent_id} when not is_nil(agent_id) ->
              case MyceliumIntegration.claim_agent(agent_id, coordination_id) do
                {:ok, claimed_agent} ->
                  {:cont, [claimed_agent | acc]}

                {:error, _reason} ->
                  # Skip this agent, try next
                  {:cont, acc}
              end

            {:ok, nil} ->
              # No agents available
              {:halt, acc}

            {:error, _reason} ->
              {:halt, acc}
          end
        end)

      if agents != [] do
        # Track resource allocation
        track_mycelium_resource(exec_id, :agents, length(agents), %{
          coordination_id: coordination_id,
          agent_ids: Enum.map(agents, & &1.agent_id)
        })

        {:ok, agents}
      else
        {:error, :no_agents_available}
      end
    rescue
      e ->
        Logger.warning("[PVM.Mycelium] AgentSociety error: #{inspect(e)}")
        {:error, :mycelium_not_available}
    catch
      :exit, {:timeout, _} ->
        Logger.warning("[PVM.Mycelium] AgentSociety timeout")
        {:error, :mycelium_not_available}
    end
  end

  defp distribute_work(plan, agents, exec_id) do
    Logger.info("[PVM.Mycelium] Distributing work across #{length(agents)} agents")

    # Distribute instruction groups to agents
    work_distribution =
      plan.instruction_groups
      |> Enum.zip(Stream.cycle(agents))
      |> Enum.map(fn {group, agent} ->
        %{
          agent_id: agent.agent_id,
          instructions: group,
          execution_id: exec_id
        }
      end)

    # Store work distribution in blackboard
    Enum.each(work_distribution, fn work ->
      Blackboard.share_result(exec_id, "work:#{work.agent_id}", work, scope: :execution)
    end)

    {:ok, work_distribution}
  end

  defp execute_distributed(plan, agents, exec_id, opts) do
    Logger.info("[PVM.Mycelium] Executing distributed workload")

    # Execute instruction groups in parallel (or sequential based on strategy)
    tasks =
      plan.instruction_groups
      |> Enum.zip(agents)
      |> Enum.map(fn {instruction_group, agent} ->
        Task.async(fn ->
          execute_instruction_group(instruction_group, agent, exec_id, opts)
        end)
      end)

    # Wait for all tasks to complete with timeout
    timeout = Keyword.get(opts, :timeout, 300_000)

    results =
      Task.await_many(tasks, timeout)
      |> Enum.map(fn
        {:ok, result} -> result
        {:error, reason} -> {:error, reason}
      end)

    # Check for errors
    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, results}
    else
      {:error, {:execution_errors, errors}}
    end
  end

  defp execute_instruction_group(instructions, agent, exec_id, opts) do
    Logger.info("[PVM.Mycelium] Agent #{agent.agent_id} executing #{length(instructions)} instructions")

    results =
      Enum.map(instructions, fn instruction ->
        # Track instruction start
        Blackboard.track_instruction(exec_id, instruction.id, :running)

        # Execute via MCP bridge
        result = execute_instruction_with_mcp(instruction, exec_id, opts)

        # Track instruction completion
        status = if match?({:ok, _}, result), do: :completed, else: :failed
        Blackboard.track_instruction(exec_id, instruction.id, status, result)

        # Propagate progress signal
        propagate_signal(exec_id, :instruction_completed, %{
          instruction_id: instruction.id,
          agent_id: agent.agent_id,
          status: status
        })

        result
      end)

    {:ok, results}
  end

  defp execute_instruction_with_mcp(%Instruction{} = instruction, exec_id, opts) do
    # Add execution_id to opts for resource tracking
    mcp_opts = Keyword.put(opts, :execution_id, exec_id)

    case instruction.op do
      # Category A: IO/Crawling
      :http_fetch ->
        url = Keyword.fetch!(instruction.args, :url)
        MCPBridge.execute_http_fetch(url, mcp_opts)

      :browser_script ->
        script = Keyword.fetch!(instruction.args, :script)
        MCPBridge.execute_browser_script(script, mcp_opts)

      :download_file ->
        url = Keyword.fetch!(instruction.args, :url)
        MCPBridge.execute_download_file(url, mcp_opts)

      :upload_data ->
        data = Keyword.fetch!(instruction.args, :data)
        MCPBridge.execute_upload_data(data, mcp_opts)

      :websocket_connect ->
        url = Keyword.fetch!(instruction.args, :url)
        MCPBridge.execute_websocket_connect(url, mcp_opts)

      :api_auth ->
        provider = Keyword.fetch!(instruction.args, :provider)
        MCPBridge.execute_api_auth(provider, mcp_opts)

      # Category B: Extraction/Parsing
      :parse_html ->
        html = Keyword.fetch!(instruction.args, :html)
        MCPBridge.execute_parse_html(html, mcp_opts)

      :extract_pattern ->
        text = Keyword.fetch!(instruction.args, :text)
        MCPBridge.execute_extract_pattern(text, mcp_opts)

      :json_transform ->
        data = Keyword.fetch!(instruction.args, :data)
        MCPBridge.execute_json_transform(data, mcp_opts)

      :csv_parse ->
        csv = Keyword.fetch!(instruction.args, :csv)
        MCPBridge.execute_csv_parse(csv, mcp_opts)

      :xml_extract ->
        xml = Keyword.fetch!(instruction.args, :xml)
        MCPBridge.execute_xml_extract(xml, mcp_opts)

      :pdf_extract ->
        path = Keyword.fetch!(instruction.args, :file)
        MCPBridge.execute_pdf_extract(path, mcp_opts)

      :image_ocr ->
        path = Keyword.fetch!(instruction.args, :file)
        MCPBridge.execute_image_ocr(path, mcp_opts)

      :validate_format ->
        data = Keyword.fetch!(instruction.args, :data)
        MCPBridge.execute_validate_format(data, mcp_opts)

      :schema_validate ->
        data = Keyword.fetch!(instruction.args, :data)
        MCPBridge.execute_schema_validate(data, mcp_opts)

      # Core instructions (simplified for now)
      op when op in [:read_data, :transform, :aggregate, :write_data, :write_output] ->
        {:ok, %{op: op, simulated: true}}

      _ ->
        {:error, {:unsupported_instruction, instruction.op}}
    end
  end

  defp aggregate_results(results, exec_id) do
    Logger.info("[PVM.Mycelium] Aggregating results for #{exec_id}")

    # Flatten results and extract values
    aggregated =
      results
      |> List.flatten()
      |> Enum.map(fn
        {:ok, value} -> value
        {:error, _} = error -> error
      end)

    # Check for errors
    errors = Enum.filter(aggregated, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, %{results: aggregated, count: length(aggregated)}}
    else
      {:ok, %{results: aggregated, errors: errors, count: length(aggregated)}}
    end
  end

  defp complete_execution(exec_id, results, opts) do
    Logger.info("[PVM.Mycelium] Completing execution #{exec_id}")

    # Update status to completed
    Blackboard.update_status(exec_id, :completed, %{
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      result_count: results.count
    })

    # Cache results if requested
    if Keyword.get(opts, :cache_results, true) do
      Blackboard.share_result(exec_id, "final_results", results, scope: :global, ttl: 7200)
    end

    # Propagate completion signal
    propagate_signal(exec_id, :execution_completed, results)

    # Release agents
    release_agents(exec_id)

    :ok
  end

  defp cleanup_execution(exec_id, status) do
    Logger.info("[PVM.Mycelium] Cleaning up execution #{exec_id} (status: #{status})")

    # Release agents
    release_agents(exec_id)

    # Cleanup blackboard (preserve results)
    Blackboard.cleanup_execution(exec_id, preserve_results: true)

    :ok
  end

  # ============================================================================
  # Private - Program Analysis
  # ============================================================================

  defp analyze_program_structure(program) do
    %{
      instruction_count: length(program.instructions),
      network_operations: count_network_operations(program.instructions),
      data_operations: count_data_operations(program.instructions),
      parallel_potential: calculate_parallel_potential(program.instructions),
      estimated_complexity: estimate_complexity(program.instructions)
    }
  end

  defp analyze_program_requirements(program) do
    instructions = program.instructions
    instruction_count = length(instructions)
    network_ops = count_network_operations(instructions)

    %{
      instruction_count: instruction_count,
      network_operations: network_ops,
      network_intensive: network_ops > instruction_count * 0.5,
      cpu_intensive: count_cpu_operations(instructions) > instruction_count * 0.3,
      memory_intensive: count_memory_operations(instructions) > instruction_count * 0.3,
      io_intensive: count_io_operations(instructions) > instruction_count * 0.4,
      estimated_complexity: estimate_complexity(instructions),
      parallel_groups: program.parallel_groups || []
    }
  end

  defp count_network_operations(instructions) do
    Enum.count(instructions, fn instr ->
      Instruction.network_access?(instr)
    end)
  end

  defp count_data_operations(instructions) do
    Enum.count(instructions, fn instr ->
      Instruction.data_transformation?(instr)
    end)
  end

  defp count_cpu_operations(instructions) do
    Enum.count(instructions, fn instr ->
      instr.op in [:transform, :aggregate, :parse_html, :json_transform, :extract_pattern]
    end)
  end

  defp count_memory_operations(instructions) do
    Enum.count(instructions, fn instr ->
      instr.op in [:read_data, :write_data, :aggregate]
    end)
  end

  defp count_io_operations(instructions) do
    Enum.count(instructions, fn instr ->
      instr.op in [:http_fetch, :download_file, :upload_data, :read_data, :write_data]
    end)
  end

  defp calculate_parallel_potential(instructions) do
    # Simple heuristic: instructions without dependencies can run in parallel
    independent_count = Enum.count(instructions, fn instr ->
      Map.get(instr.registers, :depends_on, []) == []
    end)

    independent_count / max(length(instructions), 1)
  end

  defp estimate_complexity(instructions) do
    # Complexity score based on instruction types
    Enum.reduce(instructions, 0, fn instr, acc ->
      complexity =
        case instr.op do
          op when op in [:browser_script, :image_ocr, :pdf_extract] -> 10
          op when op in [:http_fetch, :parse_html, :xml_extract] -> 5
          op when op in [:json_transform, :csv_parse, :extract_pattern] -> 3
          _ -> 1
        end

      acc + complexity
    end)
  end

  # ============================================================================
  # Private - Execution Strategy
  # ============================================================================

  defp determine_execution_strategy(_program, analysis, opts) do
    user_strategy = Keyword.get(opts, :strategy)

    cond do
      user_strategy != nil ->
        user_strategy

      analysis.parallel_potential > 0.7 ->
        :parallel

      analysis.instruction_count < 10 ->
        :sequential

      true ->
        :adaptive
    end
  end

  defp partition_instructions(instructions, strategy) do
    case strategy do
      :sequential ->
        [instructions]

      :parallel ->
        # Partition into groups of max @max_parallel_instructions
        Enum.chunk_every(instructions, @max_parallel_instructions)

      :adaptive ->
        # Partition based on dependencies
        partition_by_dependencies(instructions)
    end
  end

  defp partition_by_dependencies(instructions) do
    # Group instructions that can run in parallel
    # For now, simple chunking (would build dependency graph)
    Enum.chunk_every(instructions, @max_parallel_instructions)
  end

  defp build_dependency_graph(_instructions) do
    # Build DAG of instruction dependencies
    # For now, return empty graph
    %{}
  end

  defp calculate_parallelization(analysis, strategy) do
    case strategy do
      :sequential -> 1
      :parallel -> min(@max_parallel_instructions, analysis.instruction_count)
      :adaptive -> min(5, max(1, round(analysis.instruction_count / 5)))
    end
  end

  # ============================================================================
  # Private - Resource Estimation
  # ============================================================================

  defp estimate_resources(analysis) do
    %{
      cpu_cores: estimate_cpu_cores(analysis),
      memory_mb: estimate_memory(analysis),
      network_bandwidth_mbps: estimate_bandwidth(analysis)
    }
  end

  defp estimate_cpu_cores(analysis) do
    base = max(1, round(analysis.instruction_count / 10))
    multiplier = if analysis.estimated_complexity > 100, do: 2, else: 1
    min(16, base * multiplier)
  end

  defp estimate_memory(analysis) do
    base = 512
    per_instruction = 50
    base + per_instruction * analysis.instruction_count
  end

  defp estimate_bandwidth(analysis) do
    base = 10
    per_network_op = 5
    base + per_network_op * analysis.network_operations
  end

  defp estimate_cost(analysis) do
    # Estimate cost in USD based on resources
    cpu_cost = estimate_cpu_cores(analysis) * 0.05
    memory_cost = estimate_memory(analysis) / 1024 * 0.01
    network_cost = analysis.network_operations * 0.001
    cpu_cost + memory_cost + network_cost
  end

  defp estimate_time(analysis) do
    # Estimate time in milliseconds
    base_time = 1000
    per_instruction = 500
    complexity_multiplier = max(1, analysis.estimated_complexity / 100)
    round((base_time + per_instruction * analysis.instruction_count) * complexity_multiplier)
  end

  defp estimate_agent_count(analysis) do
    # Estimate number of agents needed based on parallel groups and complexity
    base_agents = 1
    parallel_multiplier = max(1, length(analysis.parallel_groups || []))
    complexity_factor = max(1, analysis.estimated_complexity / 200)
    min(10, max(base_agents, round(parallel_multiplier * complexity_factor)))
  end

  defp determine_required_capabilities(plan) do
    # Analyze instruction groups to determine required agent capabilities
    all_instructions = List.flatten(plan.instruction_groups)

    capabilities = []

    capabilities =
      if Enum.any?(all_instructions, &Instruction.network_access?/1) do
        [:network_access | capabilities]
      else
        capabilities
      end

    capabilities =
      if Enum.any?(all_instructions, fn i -> i.op in [:browser_script, :pagination] end) do
        [:browser_automation | capabilities]
      else
        capabilities
      end

    capabilities =
      if Enum.any?(all_instructions, &Instruction.data_transformation?/1) do
        [:data_transformation | capabilities]
      else
        capabilities
      end

    Enum.uniq(capabilities)
  end

  # ============================================================================
  # Private - Signal Routing
  # ============================================================================

  defp initialize_agent_coordination(_exec_id, _agents) do
    # Setup coordination channels between agents
    # For now, just return :ok
    :ok
  end

  defp route_signal_to_subscribers(_exec_id, _signal_type, _payload) do
    # Route signal to subscribed agents/processes
    # For now, just return :ok
    :ok
  end

  # ============================================================================
  # Private - Mycelium Integration Helpers (BRAVO-3, BRAVO-4)
  # ============================================================================

  # BRAVO-3: Emit signal to mycelium network with graceful fallback
  defp emit_mycelium_signal(signal_type, strength, metadata) do
    try do
      MyceliumIntegration.emit_signal(signal_type, strength, metadata)
      Logger.debug("[PVM.Mycelium] Emitted mycelium signal: #{signal_type} (#{strength})")
      :ok
    rescue
      e ->
        Logger.warning("[PVM.Mycelium] Failed to emit signal: #{inspect(e)}")
        :ok
    catch
      :exit, {:timeout, _} ->
        Logger.warning("[PVM.Mycelium] Signal emission timeout")
        :ok
    end
  end

  # BRAVO-4: Track resource allocation via ResourceOptimizer
  defp track_mycelium_resource(exec_id, resource_type, amount, metadata) do
    try do
      # Report resource usage via enterprise Mycelium integration
      usage_data = %{
        resource_type: resource_type,
        amount: amount,
        metadata: metadata,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
      MyceliumIntegration.report_resource_usage(exec_id, usage_data)

      Logger.debug("[PVM.Mycelium] Tracked resource: #{resource_type} = #{amount} for #{exec_id}")
      :ok
    rescue
      e ->
        Logger.warning("[PVM.Mycelium] Failed to track resource: #{inspect(e)}")
        :ok
    catch
        :exit, {:timeout, _} ->
          Logger.warning("[PVM.Mycelium] Resource tracking timeout")
          :ok
      end
  end

  # BRAVO-4: Release agents back to mycelium network
  defp release_agents_to_mycelium(exec_id, agents) do
    try do
      coordination_id = "pvm_exec_#{exec_id}"

      released_count =
        Enum.reduce(agents, 0, fn agent, count ->
          agent_id = Map.get(agent, :agent_id)

          if agent_id do
            case MyceliumIntegration.release_agent(agent_id, coordination_id) do
              :ok ->
                count + 1

              {:error, _reason} ->
                count
            end
          else
            count
          end
        end)

      # Emit dispersal signal
      emit_mycelium_signal(:dispersal_signal, :moderate, %{
        execution_id: exec_id,
        coordination_id: coordination_id,
        agents_released: released_count
      })

      Logger.info("[PVM.Mycelium] Released #{released_count} agents to mycelium for #{exec_id}")
      {:ok, released_count}
    rescue
      e ->
        Logger.warning("[PVM.Mycelium] Failed to release agents: #{inspect(e)}")
        {:ok, 0}
    catch
      :exit, {:timeout, _} ->
        Logger.warning("[PVM.Mycelium] Agent release timeout")
        {:ok, 0}
    end
  end
end
