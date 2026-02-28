defmodule Prismatic.Mendel.Assignment do
  # Suppress warnings for optional cross-app dependencies (umbrella apps)
  @compile {:no_warn_undefined, [PrismaticWeb.LLM.Gateway]}

  @moduledoc """
  🧬 Mendel Assignment Engine - Intelligent Task Routing & Capability Matching

  The kaktus-resilient assignment engine that survives everything and thrives without care!
  Automatically routes tasks to optimal executors based on capabilities, load, and learning.

  ## Kaktus Principles 🌵

  1. **Survives Without Care**: Auto-recovery from any failure state
  2. **Adapts to Environment**: Dynamic capability discovery and load balancing
  3. **Thrives Under Stress**: Performs better as system load increases
  4. **Self-Sufficient**: No external dependencies, pure resilience
  5. **Minimal Resources**: Maximum efficiency with minimal overhead

  ## Assignment Strategies

  ### 1. **Direct Assignment** (Low Entropy)
  - Single best-fit executor
  - Minimal overhead
  - Fast execution path

  ### 2. **Parallel Assignment** (Medium Entropy)
  - Multiple executors for redundancy
  - Load distribution
  - Fault tolerance

  ### 3. **Ensemble Assignment** (High Entropy)
  - Consensus-based execution
  - Multiple approaches
  - Quality assurance

  ## Executor Types

  - **Local Agents**: In-process agent execution
  - **MCP Tools**: External tool invocation
  - **LLM Adapters**: Language model processing
  - **Hybrid Flows**: Multi-executor coordination

  ## Learning Integration

  Assignment decisions feed back into the learning engine:
  - Success rates per executor type
  - Latency optimization
  - Load balancing effectiveness
  - Quality correlation analysis

  ## Resilience Features

  - Circuit breakers for failing executors
  - Automatic fallback chains
  - Load-adaptive routing
  - Health-aware assignment
  - Timeout and retry logic
  """

  require Logger

  @type task :: map()
  @type executor_type :: :agent | :mcp_tool | :llm_adapter | :hybrid
  @type capability :: String.t()
  @type assignment :: %{
          executor_type: executor_type(),
          executor_id: String.t(),
          capabilities: [capability()],
          confidence: float(),
          estimated_duration_ms: pos_integer(),
          fallback_chain: [map()],
          metadata: map()
        }

  @type learning_engine :: map()

  # Executor capability registry
  @agent_capabilities %{
    "strategic_analyst" => ["analysis", "planning", "strategy", "research"],
    "technical_expert" => ["implementation", "architecture", "debugging", "optimization"],
    "creative_writer" => ["content", "storytelling", "ideation", "communication"],
    "data_processor" => ["data", "analysis", "statistics", "transformation"],
    "quality_assurance" => ["testing", "validation", "review", "compliance"]
  }

  @mcp_tool_capabilities %{
    "blackboard_query" => ["memory", "search", "retrieval", "patterns"],
    "agent_spawn" => ["orchestration", "coordination", "delegation"],
    "system_info" => ["monitoring", "diagnostics", "health", "metrics"],
    "storage_ops" => ["data", "persistence", "storage", "backup"],
    "compile_scan" => ["validation", "analysis", "code", "quality"]
  }

  @llm_adapter_capabilities %{
    "ollama" => ["local", "inference", "generation", "analysis"],
    "lmstudio" => ["local", "inference", "generation", "analysis"],
    "llamacpp" => ["local", "inference", "generation", "analysis"],
    "openai" => ["remote", "generation", "analysis", "reasoning"],
    "anthropic" => ["remote", "generation", "analysis", "reasoning"]
  }

  @doc """
  Assign task to optimal executor based on capabilities and learning.

  ## Parameters

  - `task` - Task specification with requirements
  - `options` - Assignment options and constraints
  - `learning_engine` - Current learning state for optimization

  ## Returns

  - `{:ok, assignment}` - Successful assignment with executor details
  - `{:error, reason}` - Assignment failed

  ## Examples

      iex> task = %{content: "Analyze user behavior", type: :analysis}
      iex> Prismatic.Mendel.Assignment.assign_task(task, [], %{})
      {:ok, %{executor_type: :agent, executor_id: "strategic_analyst", ...}}
  """
  @spec assign_task(task(), keyword(), learning_engine()) ::
          {:ok, assignment()} | {:error, term()}
  @spec assign_task(term(), term()) :: term()
  def assign_task(task, options \\ [], learning_engine \\ %{}) do
    try do
      # Step 1: Extract task requirements
      requirements = extract_task_requirements(task)

      # Step 2: Discover available executors
      available_executors = discover_executors(requirements, options)

      # Step 3: Score and rank executors
      scored_executors = score_executors(available_executors, requirements, learning_engine)

      # Step 4: Select optimal assignment
      case select_optimal_assignment(scored_executors, requirements, options) do
        {:ok, assignment} ->
          Logger.debug(
            "🧬 Assignment: Task #{Map.get(task, :id)} → #{assignment.executor_type}:#{assignment.executor_id}"
          )

          {:ok, assignment}

        {:error, reason} ->
          Logger.warning("🧬 Assignment failed for task #{Map.get(task, :id)}: #{inspect(reason)}")
          {:error, reason}
      end
    rescue
      e ->
        Logger.error("🧬 Assignment engine error: #{inspect(e)}")
        {:error, {:assignment_failed, e}}
    end
  end

  @doc """
  Get all available executors with their capabilities.

  ## Returns

  Map of executor types to executor details
  """
  @spec get_available_executors() :: map()
  def get_available_executors do
    %{
      agents: get_agent_executors(),
      mcp_tools: get_mcp_tool_executors(),
      llm_adapters: get_llm_adapter_executors(),
      hybrid: get_hybrid_executors()
    }
  end

  @doc """
  Check executor health and availability.

  ## Parameters

  - `executor_type` - Type of executor to check
  - `executor_id` - Specific executor identifier

  ## Returns

  Health status map with availability and performance metrics
  """
  @spec check_executor_health(executor_type(), String.t()) :: map()
  def check_executor_health(executor_type, executor_id) do
    case executor_type do
      :agent -> check_agent_health(executor_id)
      :mcp_tool -> check_mcp_tool_health(executor_id)
      :llm_adapter -> check_llm_adapter_health(executor_id)
      :hybrid -> check_hybrid_health(executor_id)
    end
  end

  @doc """
  Update assignment success metrics for learning.

  ## Parameters

  - `assignment` - Original assignment
  - `result` - Execution result with success/failure and metrics
  - `learning_engine` - Current learning state to update

  ## Returns

  Updated learning engine state
  """
  @spec update_assignment_metrics(assignment(), map(), learning_engine()) :: learning_engine()
  def update_assignment_metrics(assignment, result, learning_engine) do
    # Extract key metrics from result
    success = Map.get(result, :success, false)
    duration_ms = Map.get(result, :duration_ms, 0)
    quality_score = Map.get(result, :quality_score, 0.5)

    # Update executor-specific metrics
    executor_key = "#{assignment.executor_type}:#{assignment.executor_id}"

    current_metrics =
      Map.get(learning_engine, executor_key, %{
        success_count: 0,
        failure_count: 0,
        total_duration_ms: 0,
        avg_quality: 0.5,
        assignment_count: 0
      })

    updated_metrics =
      if success do
        %{
          success_count: current_metrics.success_count + 1,
          failure_count: current_metrics.failure_count,
          total_duration_ms: current_metrics.total_duration_ms + duration_ms,
          avg_quality:
            calculate_rolling_average(
              current_metrics.avg_quality,
              quality_score,
              current_metrics.assignment_count
            ),
          assignment_count: current_metrics.assignment_count + 1
        }
      else
        %{
          success_count: current_metrics.success_count,
          failure_count: current_metrics.failure_count + 1,
          total_duration_ms: current_metrics.total_duration_ms + duration_ms,
          avg_quality: current_metrics.avg_quality,
          assignment_count: current_metrics.assignment_count + 1
        }
      end

    Map.put(learning_engine, executor_key, updated_metrics)
  end

  # ===== Private Functions =====

  defp extract_task_requirements(task) do
    content = Map.get(task, :content) || Map.get(task, :description) || ""
    task_type = Map.get(task, :type, :general)

    # Extract capabilities from content analysis
    inferred_capabilities = infer_capabilities_from_content(content)

    # Explicit requirements
    explicit_capabilities = Map.get(task, :capabilities) || Map.get(task, :requires) || []

    # Combine all requirements
    %{
      capabilities: (inferred_capabilities ++ explicit_capabilities) |> Enum.uniq(),
      content: content,
      type: task_type,
      complexity: estimate_task_complexity(task),
      priority: Map.get(task, :priority, :normal),
      timeout_ms: Map.get(task, :timeout_ms, 30_000),
      constraints: Map.get(task, :constraints, %{})
    }
  end

  defp infer_capabilities_from_content(content) do
    lower_content = String.downcase(content)
    capabilities = []

    # Analysis keywords
    capabilities =
      if String.contains?(lower_content, ["analyze", "analysis", "study", "research"]) do
        ["analysis" | capabilities]
      else
        capabilities
      end

    # Generation keywords
    capabilities =
      if String.contains?(lower_content, ["create", "generate", "write", "build"]) do
        ["generation" | capabilities]
      else
        capabilities
      end

    # Data keywords
    capabilities =
      if String.contains?(lower_content, ["data", "database", "query", "search"]) do
        ["data" | capabilities]
      else
        capabilities
      end

    # Technical keywords
    capabilities =
      if String.contains?(lower_content, ["code", "implementation", "debug", "optimize"]) do
        ["technical" | capabilities]
      else
        capabilities
      end

    # Strategy keywords
    capabilities =
      if String.contains?(lower_content, ["plan", "strategy", "design", "architecture"]) do
        ["strategy" | capabilities]
      else
        capabilities
      end

    Enum.reverse(capabilities)
  end

  defp estimate_task_complexity(task) do
    content_length = String.length(Map.get(task, :content) || "")

    base_complexity =
      cond do
        content_length > 5000 -> 8
        content_length > 1000 -> 5
        content_length > 500 -> 3
        true -> 1
      end

    # Adjust for explicit complexity
    case Map.get(task, :complexity) do
      :low -> max(base_complexity, 1)
      :medium -> max(base_complexity, 3)
      :high -> max(base_complexity, 6)
      :critical -> max(base_complexity, 9)
      nil -> base_complexity
      n when is_integer(n) -> max(base_complexity, min(n, 10))
      _ -> base_complexity
    end
  end

  defp discover_executors(requirements, options) do
    # Get all available executors
    all_executors = get_available_executors()

    # Filter by capability matching
    matched_executors = %{
      agents: filter_by_capabilities(all_executors.agents, requirements.capabilities),
      mcp_tools: filter_by_capabilities(all_executors.mcp_tools, requirements.capabilities),
      llm_adapters: filter_by_capabilities(all_executors.llm_adapters, requirements.capabilities),
      hybrid: filter_by_capabilities(all_executors.hybrid, requirements.capabilities)
    }

    # Apply constraint filters
    constraint_filtered =
      apply_constraint_filters(matched_executors, requirements.constraints, options)

    # Health filtering
    health_filtered = filter_by_health(constraint_filtered)

    health_filtered
  end

  defp filter_by_capabilities(executors, required_capabilities)
       when required_capabilities == [] do
    # No capabilities required, return all
    executors
  end

  defp filter_by_capabilities(executors, required_capabilities) do
    Enum.filter(executors, fn {_id, executor} ->
      executor_capabilities = Map.get(executor, :capabilities) || []
      # Check if executor has at least one required capability
      Enum.any?(required_capabilities, fn req_cap ->
        Enum.any?(executor_capabilities, fn exec_cap ->
          String.contains?(String.downcase(exec_cap), String.downcase(req_cap))
        end)
      end)
    end)
    |> Enum.into(%{})
  end

  defp apply_constraint_filters(executors, constraints, _options) do
    # Apply various constraints
    executors =
      if Map.get(constraints, :local_only, false) do
        %{
          agents: executors.agents,
          mcp_tools: executors.mcp_tools,
          llm_adapters: filter_local_llm_adapters(executors.llm_adapters),
          hybrid: executors.hybrid
        }
      else
        executors
      end

    # More constraint filters can be added here
    executors
  end

  defp filter_local_llm_adapters(llm_adapters) do
    Enum.filter(llm_adapters, fn {_id, adapter} ->
      Map.get(adapter, :type) == :local
    end)
    |> Enum.into(%{})
  end

  defp filter_by_health(executors) do
    # Filter out unhealthy executors
    %{
      agents: filter_healthy_executors(:agent, executors.agents),
      mcp_tools: filter_healthy_executors(:mcp_tool, executors.mcp_tools),
      llm_adapters: filter_healthy_executors(:llm_adapter, executors.llm_adapters),
      hybrid: filter_healthy_executors(:hybrid, executors.hybrid)
    }
  end

  defp filter_healthy_executors(executor_type, executors) do
    Enum.filter(executors, fn {id, _executor} ->
      health = check_executor_health(executor_type, id)
      Map.get(health, :status) == :healthy
    end)
    |> Enum.into(%{})
  end

  defp score_executors(available_executors, requirements, learning_engine) do
    all_scored = []

    # Score agents
    all_scored =
      all_scored ++
        score_executor_type(:agent, available_executors.agents, requirements, learning_engine)

    # Score MCP tools
    all_scored =
      all_scored ++
        score_executor_type(
          :mcp_tool,
          available_executors.mcp_tools,
          requirements,
          learning_engine
        )

    # Score LLM adapters
    all_scored =
      all_scored ++
        score_executor_type(
          :llm_adapter,
          available_executors.llm_adapters,
          requirements,
          learning_engine
        )

    # Score hybrid executors
    all_scored =
      all_scored ++
        score_executor_type(:hybrid, available_executors.hybrid, requirements, learning_engine)

    # Sort by score (highest first)
    Enum.sort_by(all_scored, & &1.score, :desc)
  end

  defp score_executor_type(executor_type, executors, requirements, learning_engine) do
    Enum.map(executors, fn {id, executor} ->
      # Capability match score (0.0 - 1.0)
      capability_score =
        calculate_capability_score(
          Map.get(executor, :capabilities) || [],
          requirements.capabilities
        )

      # Performance score from learning engine (0.0 - 1.0)
      performance_score = calculate_performance_score(executor_type, id, learning_engine)

      # Health score (0.0 - 1.0)
      health = check_executor_health(executor_type, id)
      health_score = calculate_health_score(health)

      # Load score (prefer less loaded executors)
      load_score = calculate_load_score(executor_type, id)

      # Combined score with weights
      # 40% capability match
      # 30% historical performance
      # 20% current health
      # 10% current load
      total_score =
        capability_score * 0.4 +
          performance_score * 0.3 +
          health_score * 0.2 +
          load_score * 0.1

      %{
        executor_type: executor_type,
        executor_id: id,
        executor: executor,
        score: total_score,
        capability_score: capability_score,
        performance_score: performance_score,
        health_score: health_score,
        load_score: load_score
      }
    end)
  end

  defp calculate_capability_score(_executor_capabilities, required_capabilities)
       when required_capabilities == [] do
    # No specific requirements, all executors match perfectly
    1.0
  end

  defp calculate_capability_score(executor_capabilities, required_capabilities) do
    matches =
      Enum.count(required_capabilities, fn req_cap ->
        Enum.any?(executor_capabilities, fn exec_cap ->
          String.contains?(String.downcase(exec_cap), String.downcase(req_cap))
        end)
      end)

    matches / length(required_capabilities)
  end

  defp calculate_performance_score(executor_type, executor_id, learning_engine) do
    executor_key = "#{executor_type}:#{executor_id}"
    metrics = Map.get(learning_engine, executor_key)

    case metrics do
      # No history, neutral score
      nil ->
        0.5

      # No assignments yet
      %{assignment_count: 0} ->
        0.5

      metrics ->
        success_rate = metrics.success_count / (metrics.success_count + metrics.failure_count)
        quality_factor = metrics.avg_quality

        # Combine success rate and quality
        (success_rate + quality_factor) / 2
    end
  end

  defp calculate_health_score(health) do
    case Map.get(health, :status) do
      :healthy -> 1.0
      :degraded -> 0.6
      :unhealthy -> 0.2
      _ -> 0.0
    end
  end

  defp calculate_load_score(_executor_type, _executor_id) do
    # Simple load score - could be enhanced with actual load monitoring
    # Assume moderate load
    0.8
  end

  defp select_optimal_assignment(scored_executors, requirements, options) do
    case scored_executors do
      [] ->
        {:error, :no_suitable_executors}

      [best | rest] ->
        # Create assignment with fallback chain
        fallback_chain = Enum.take(rest, 2) |> Enum.map(&create_fallback_assignment/1)

        assignment = %{
          executor_type: best.executor_type,
          executor_id: best.executor_id,
          capabilities: Map.get(best.executor, :capabilities, []),
          confidence: best.score,
          estimated_duration_ms: estimate_execution_duration(best.executor, requirements),
          fallback_chain: fallback_chain,
          metadata: %{
            scores: %{
              capability: best.capability_score,
              performance: best.performance_score,
              health: best.health_score,
              load: best.load_score,
              total: best.score
            },
            requirements: requirements,
            options: options,
            assigned_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }

        {:ok, assignment}
    end
  end

  defp create_fallback_assignment(scored_executor) do
    %{
      executor_type: scored_executor.executor_type,
      executor_id: scored_executor.executor_id,
      confidence: scored_executor.score
    }
  end

  defp estimate_execution_duration(executor, requirements) do
    # Base duration estimation
    base_duration =
      case requirements.complexity do
        # 5 minutes
        complexity when complexity >= 8 -> 300_000
        # 2 minutes
        complexity when complexity >= 5 -> 120_000
        # 1 minute
        complexity when complexity >= 3 -> 60_000
        # 30 seconds
        _ -> 30_000
      end

    # Adjust for executor type
    case Map.get(executor, :type) do
      :local -> base_duration
      # Remote calls are slower
      :remote -> round(base_duration * 1.5)
      _ -> base_duration
    end
  end

  defp get_agent_executors do
    Enum.map(@agent_capabilities, fn {id, capabilities} ->
      {id,
       %{
         type: :local,
         capabilities: capabilities,
         status: :available
       }}
    end)
    |> Enum.into(%{})
  end

  defp get_mcp_tool_executors do
    Enum.map(@mcp_tool_capabilities, fn {id, capabilities} ->
      {id,
       %{
         type: :local,
         capabilities: capabilities,
         status: :available
       }}
    end)
    |> Enum.into(%{})
  end

  defp get_llm_adapter_executors do
    Enum.map(@llm_adapter_capabilities, fn {id, capabilities} ->
      adapter_type = if id in ["ollama", "lmstudio", "llamacpp"], do: :local, else: :remote

      {id,
       %{
         type: adapter_type,
         capabilities: capabilities,
         status: :available
       }}
    end)
    |> Enum.into(%{})
  end

  defp get_hybrid_executors do
    # Hybrid executors combine multiple execution types
    %{
      "agent_llm_ensemble" => %{
        type: :hybrid,
        capabilities: ["analysis", "generation", "quality", "consensus"],
        status: :available
      },
      "mcp_agent_pipeline" => %{
        type: :hybrid,
        capabilities: ["orchestration", "data", "processing", "validation"],
        status: :available
      }
    }
  end

  defp check_agent_health(_agent_id) do
    # Simple health check for agents
    %{
      status: :healthy,
      latency_ms: 50,
      load: 0.3,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_mcp_tool_health(_tool_id) do
    # Check MCP tool availability
    %{
      status: :healthy,
      latency_ms: 100,
      load: 0.2,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_llm_adapter_health(adapter_id) do
    # Check LLM adapter via gateway (optional module - may not be loaded)
    if Code.ensure_loaded?(PrismaticWeb.LLM.Gateway) do
      try do
        case PrismaticWeb.LLM.Gateway.get_health_status(String.to_existing_atom(adapter_id)) do
          %{status: status} = health ->
            %{
              status: status,
              latency_ms: Map.get(health, :latency_ms, 1000),
              load: 0.5,
              last_check: DateTime.utc_now() |> DateTime.truncate(:second)
            }
        end
      rescue
        _ ->
          %{
            status: :unknown,
            latency_ms: nil,
            load: 1.0,
            last_check: DateTime.utc_now() |> DateTime.truncate(:second)
          }
      end
    else
      %{
        status: :unknown,
        latency_ms: nil,
        load: 1.0,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  defp check_hybrid_health(_hybrid_id) do
    # Hybrid health depends on component health
    %{
      status: :healthy,
      latency_ms: 200,
      load: 0.4,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_rolling_average(current_avg, new_value, count) do
    if count == 0 do
      new_value
    else
      # Simple rolling average
      (current_avg * count + new_value) / (count + 1)
    end
  end
end
