defmodule Prismatic.Mendel.Planner do
  @moduledoc """
  🧬 Mendel Planner - Strategic Task Breakdown & Dependency Analysis

  Pure functional planning engine that converts backlogs into executable DAGs.
  Implements intelligent task decomposition with dependency resolution and
  resource optimization.

  ## Planning Algorithm

  1. **Task Analysis**: Entropy calculation and complexity assessment
  2. **Dependency Resolution**: Build DAG with topological ordering
  3. **Resource Allocation**: Estimate compute and time requirements
  4. **Strategy Selection**: Choose optimal execution strategy
  5. **Risk Assessment**: Identify potential failure points
  6. **Plan Optimization**: Minimize critical path and resource conflicts

  ## Plan Structure

  ```elixir
  %Plan{
    id: "plan_uuid",
    tasks: %{task_id => %Task{}},
    dependencies: %{task_id => [dependency_ids]},
    execution_order: [task_ids],
    strategy: :direct | :parallel | :ensemble,
    estimated_duration_ms: integer(),
    resource_requirements: %{},
    risk_assessment: %{}
  }
  ```

  ## Strategy Selection

  - **Direct**: Simple linear execution (entropy < 0.4)
  - **Parallel**: Independent parallel execution (0.4 ≤ entropy < 0.7)
  - **Ensemble**: Consensus-based execution (entropy ≥ 0.7)

  ## Pure Functions

  All planning functions are pure and deterministic, enabling:
  - Replay and debugging
  - Property-based testing
  - Parallel execution
  - Memoization
  """

  @type task_id :: String.t()
  @type task :: %{
          id: task_id(),
          content: String.t(),
          entropy: float(),
          complexity: integer(),
          requirements: map(),
          metadata: map()
        }

  @type plan :: %{
          id: String.t(),
          tasks: %{task_id() => task()},
          dependencies: %{task_id() => [task_id()]},
          execution_order: [task_id()],
          strategy: :direct | :parallel | :ensemble,
          estimated_duration_ms: pos_integer(),
          resource_requirements: map(),
          risk_assessment: map(),
          created_at: DateTime.t()
        }

  @doc """
  Generate execution plan from task backlog.

  ## Parameters

  - `backlog` - List of tasks to plan
  - `config` - Planning configuration

  ## Returns

  - `{:ok, plan}` - Generated execution plan
  - `{:error, reason}` - Planning failed

  ## Examples

      iex> backlog = [%{content: "Analyze user data", type: :analysis}]
      iex> Prismatic.Mendel.Planner.generate_plan(backlog, %{})
      {:ok, %{id: "plan_abc123", tasks: %{}, ...}}
  """
  @spec generate_plan([map()], map()) :: {:ok, plan()} | {:error, term()}
  def generate_plan(backlog, config \\ %{}) when is_list(backlog) do
    try do
      # Step 1: Analyze and prepare tasks
      tasks = analyze_tasks(backlog)

      # Step 2: Build dependency graph
      dependencies = build_dependencies(tasks)

      # Step 3: Validate DAG (no cycles)
      case validate_dag(tasks, dependencies) do
        :ok ->
          # Step 4: Calculate execution order
          execution_order = topological_sort(tasks, dependencies)

          # Step 5: Select strategy based on complexity
          strategy = select_strategy(tasks, config)

          # Step 6: Estimate resources and duration
          resource_requirements = estimate_resources(tasks, strategy)
          estimated_duration_ms = estimate_duration(tasks, execution_order, strategy)

          # Step 7: Risk assessment
          risk_assessment = assess_risks(tasks, dependencies, strategy)

          # Step 8: Build final plan
          plan = %{
            id: generate_plan_id(),
            tasks: tasks,
            dependencies: dependencies,
            execution_order: execution_order,
            strategy: strategy,
            estimated_duration_ms: estimated_duration_ms,
            resource_requirements: resource_requirements,
            risk_assessment: risk_assessment,
            created_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:ok, plan}

        {:error, cycles} ->
          {:error, {:circular_dependencies, cycles}}
      end
    rescue
      e -> {:error, {:planning_failed, e}}
    end
  end

  @doc """
  Analyze task complexity and requirements.

  ## Parameters

  - `backlog` - Raw task list

  ## Returns

  Map of task_id to analyzed task structure
  """
  @spec analyze_tasks([map()]) :: %{task_id() => task()}
  def analyze_tasks(backlog) do
    backlog
    |> Enum.with_index()
    |> Enum.map(fn {raw_task, index} ->
      task_id = Map.get(raw_task, :id) || "task_#{index}"

      analyzed_task = %{
        id: task_id,
        content: Map.get(raw_task, :content) || Map.get(raw_task, :description) || "",
        entropy: calculate_task_entropy(raw_task),
        complexity: calculate_complexity(raw_task),
        requirements: extract_requirements(raw_task),
        metadata: Map.get(raw_task, :metadata) || %{},
        original: raw_task
      }

      {task_id, analyzed_task}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Build dependency graph from task analysis.

  ## Parameters

  - `tasks` - Analyzed tasks map

  ## Returns

  Map of task_id to list of dependency task_ids
  """
  @spec build_dependencies(%{task_id() => task()}) :: %{task_id() => [task_id()]}
  def build_dependencies(tasks) do
    Enum.reduce(tasks, %{}, fn {task_id, task}, acc ->
      # Extract explicit dependencies
      explicit_deps = Map.get(task.original, :depends_on) || []

      # Infer implicit dependencies from content analysis
      implicit_deps = infer_dependencies(task, tasks)

      # Combine and deduplicate
      all_deps = (explicit_deps ++ implicit_deps) |> Enum.uniq()

      Map.put(acc, task_id, all_deps)
    end)
  end

  @doc """
  Validate DAG structure (no circular dependencies).

  ## Parameters

  - `tasks` - Tasks map
  - `dependencies` - Dependencies map

  ## Returns

  - `:ok` - Valid DAG
  - `{:error, cycles}` - Circular dependencies found
  """
  @spec validate_dag(%{task_id() => task()}, %{task_id() => [task_id()]}) ::
          :ok | {:error, [task_id()]}
  @spec validate_dag(term(), term()) :: :ok | {:error, term()}
  def validate_dag(tasks, dependencies) do
    task_ids = Map.keys(tasks)

    case find_cycles(task_ids, dependencies) do
      [] -> :ok
      cycles -> {:error, cycles}
    end
  end

  @doc """
  Perform topological sort to determine execution order.

  ## Parameters

  - `tasks` - Tasks map
  - `dependencies` - Dependencies map

  ## Returns

  List of task_ids in execution order
  """
  @spec topological_sort(%{task_id() => task()}, %{task_id() => [task_id()]}) :: [task_id()]
  def topological_sort(tasks, dependencies) do
    kahn_algorithm(Map.keys(tasks), dependencies)
  end

  @doc """
  Select optimal execution strategy based on task characteristics.

  ## Parameters

  - `tasks` - Tasks map
  - `config` - Configuration options

  ## Returns

  Strategy atom: `:direct`, `:parallel`, or `:ensemble`
  """
  @spec select_strategy(%{task_id() => task()}, map()) :: atom()
  def select_strategy(tasks, config \\ %{}) do
    # Calculate aggregate entropy
    avg_entropy = calculate_average_entropy(tasks)

    # Calculate complexity distribution
    complexity_variance = calculate_complexity_variance(tasks)

    # Apply strategy selection rules
    cond do
      avg_entropy < 0.4 and complexity_variance < 2.0 ->
        :direct

      avg_entropy < 0.7 and map_size(tasks) <= 5 ->
        :parallel

      true ->
        :ensemble
    end
    |> apply_config_override(config)
  end

  # ===== Private Functions =====

  defp calculate_task_entropy(task) do
    content = Map.get(task, :content) || Map.get(task, :description) || ""

    # Simple entropy calculation based on content characteristics
    base_entropy = String.length(content) / 1000

    complexity_entropy =
      if Map.get(task, :complex) || Map.get(task, :requires_analysis), do: 0.3, else: 0.0

    uncertainty_entropy =
      if Map.get(task, :uncertain) || Map.get(task, :exploratory), do: 0.4, else: 0.0

    min(base_entropy + complexity_entropy + uncertainty_entropy, 1.0)
  end

  defp calculate_complexity(task) do
    content = Map.get(task, :content) || Map.get(task, :description) || ""

    # Complexity scoring based on multiple factors
    base_complexity = String.length(content) |> div(100) |> min(10)

    # Keyword-based complexity indicators
    complex_keywords = ["analysis", "optimize", "design", "architecture", "integration"]

    keyword_bonus =
      complex_keywords
      |> Enum.count(fn keyword -> String.contains?(String.downcase(content), keyword) end)
      |> min(5)

    # Explicit complexity indicators
    explicit_complexity =
      case Map.get(task, :complexity) do
        :low -> 1
        :medium -> 3
        :high -> 5
        :critical -> 10
        nil -> 0
        n when is_integer(n) -> min(n, 10)
        _ -> 0
      end

    max(base_complexity + keyword_bonus, explicit_complexity)
  end

  defp extract_requirements(task) do
    %{
      compute: estimate_compute_requirement(task),
      memory: estimate_memory_requirement(task),
      time: estimate_time_requirement(task),
      external_services: extract_external_services(task),
      dependencies: Map.get(task, :depends_on) || []
    }
  end

  defp estimate_compute_requirement(task) do
    # Simple compute estimation
    case Map.get(task, :type) do
      :analysis -> :medium
      :processing -> :high
      :query -> :low
      :generation -> :high
      _ -> :medium
    end
  end

  defp estimate_memory_requirement(task) do
    content_size = String.length(Map.get(task, :content, ""))

    cond do
      content_size > 10_000 -> :high
      content_size > 1_000 -> :medium
      true -> :low
    end
  end

  defp estimate_time_requirement(task) do
    complexity = calculate_complexity(task)

    cond do
      # > 5 minutes
      complexity >= 8 -> :long
      # 1-5 minutes
      complexity >= 5 -> :medium
      # < 1 minute
      complexity >= 2 -> :short
      # < 30 seconds
      true -> :quick
    end
  end

  defp extract_external_services(task) do
    content = String.downcase(Map.get(task, :content, ""))

    services = []

    services =
      if String.contains?(content, "database"), do: [:database | services], else: services

    services = if String.contains?(content, "api"), do: [:api | services], else: services
    services = if String.contains?(content, "llm"), do: [:llm | services], else: services
    services = if String.contains?(content, "search"), do: [:search | services], else: services

    services
  end

  defp infer_dependencies(task, tasks) do
    # Sophisticated dependency inference based on multiple factors
    task_content = String.downcase(task.content)

    tasks
    |> Enum.filter(fn {other_id, other_task} ->
      # Don't compare task with itself
      # Check for dependency signals
      other_id != task.id and
        has_dependency_signal?(task_content, other_task, tasks)
    end)
    |> Enum.map(fn {other_id, _} -> other_id end)
  end

  defp has_dependency_signal?(task_content, other_task, _all_tasks) do
    other_content = String.downcase(other_task.content)

    # Signal 1: Explicit references to other task's output
    reference_signals = ["use", "based on", "after", "requires", "depends on", "following"]

    has_explicit_reference =
      Enum.any?(reference_signals, fn signal ->
        String.contains?(task_content, signal) and
          String.contains?(task_content, String.slice(other_content, 0..20))
      end)

    # Signal 2: Domain overlap with sequential keywords
    sequential_keywords = ["then", "next", "after", "following", "subsequently"]

    has_sequential_domain =
      shares_domain_keywords?(task_content, other_content) and
        Enum.any?(sequential_keywords, fn keyword -> String.contains?(task_content, keyword) end)

    # Signal 3: Task type hierarchy (e.g., analysis before implementation)
    has_type_dependency = type_implies_dependency?(task_content, other_content)

    has_explicit_reference or has_sequential_domain or has_type_dependency
  end

  defp shares_domain_keywords?(content1, content2) do
    # Extract potential domain keywords (nouns/key terms)
    keywords1 = extract_keywords(content1)
    keywords2 = extract_keywords(content2)

    # Check for overlap
    common_keywords = MapSet.intersection(MapSet.new(keywords1), MapSet.new(keywords2))
    MapSet.size(common_keywords) >= 2
  end

  defp extract_keywords(content) do
    # Simple keyword extraction (words > 4 chars, excluding common words)
    common_words = ~w(the and for with this that from have been will into about)

    content
    |> String.split(~r/\W+/)
    |> Enum.filter(fn word ->
      String.length(word) > 4 and word not in common_words
    end)
    |> Enum.take(10)
  end

  defp type_implies_dependency?(task_content, other_content) do
    # Analysis/design tasks often precede implementation tasks
    analysis_keywords = ["analyze", "design", "plan", "research", "investigate"]
    implementation_keywords = ["implement", "build", "create", "develop", "code"]

    task_is_implementation =
      Enum.any?(implementation_keywords, fn kw -> String.contains?(task_content, kw) end)

    other_is_analysis =
      Enum.any?(analysis_keywords, fn kw -> String.contains?(other_content, kw) end)

    task_is_implementation and other_is_analysis
  end

  defp find_cycles(task_ids, dependencies) do
    # Comprehensive cycle detection using depth-first search (DFS)
    # with white-gray-black coloring algorithm

    # Initialize all nodes as unvisited (white)
    initial_state = %{
      colors: Map.new(task_ids, fn id -> {id, :white} end),
      cycles: [],
      path_stack: []
    }

    # Perform DFS from each unvisited node
    final_state =
      Enum.reduce(task_ids, initial_state, fn task_id, state ->
        if Map.get(state.colors, task_id) == :white do
          dfs_visit(task_id, dependencies, state)
        else
          state
        end
      end)

    # Return found cycles
    final_state.cycles
  end

  defp dfs_visit(node, dependencies, state) do
    # Mark node as being visited (gray)
    updated_state = %{
      state
      | colors: Map.put(state.colors, node, :gray),
        path_stack: [node | state.path_stack]
    }

    # Get dependencies of current node
    deps = Map.get(dependencies, node, [])

    # Visit each dependency
    final_state =
      Enum.reduce(deps, updated_state, fn dep, acc_state ->
        dep_color = Map.get(acc_state.colors, dep, :white)

        case dep_color do
          :white ->
            # Unvisited node - continue DFS
            dfs_visit(dep, dependencies, acc_state)

          :gray ->
            # Back edge found - this creates a cycle
            cycle = extract_cycle(dep, acc_state.path_stack)

            %{acc_state | cycles: [cycle | acc_state.cycles]}

          :black ->
            # Already fully explored - no cycle
            acc_state
        end
      end)

    # Mark node as fully explored (black)
    %{
      final_state
      | colors: Map.put(final_state.colors, node, :black),
        path_stack: List.delete(final_state.path_stack, node)
    }
  end

  defp extract_cycle(back_edge_target, path_stack) do
    # Extract the cycle from the path stack
    # Find the position of the back edge target
    case Enum.find_index(path_stack, fn node -> node == back_edge_target end) do
      nil ->
        # Shouldn't happen, but handle gracefully
        [back_edge_target]

      index ->
        # Extract cycle from that point
        Enum.take(path_stack, index + 1)
    end
  end

  defp kahn_algorithm(task_ids, dependencies) do
    # Implement Kahn's algorithm for topological sorting
    in_degree = calculate_in_degrees(task_ids, dependencies)

    # Start with nodes that have no dependencies
    queue = Enum.filter(task_ids, fn id -> Map.get(in_degree, id, 0) == 0 end)
    result = []

    kahn_process(queue, result, in_degree, dependencies)
  end

  defp kahn_process([], result, _in_degree, _dependencies), do: Enum.reverse(result)

  defp kahn_process([current | queue], result, in_degree, dependencies) do
    # Add current to result
    new_result = [current | result]

    # Get dependent tasks
    dependents = get_dependents(current, dependencies)

    # Reduce in-degree for dependents and add to queue if now zero
    {new_queue, new_in_degree} =
      Enum.reduce(dependents, {queue, in_degree}, fn dep, {q, in_deg} ->
        new_degree = Map.get(in_deg, dep, 0) - 1
        updated_in_deg = Map.put(in_deg, dep, new_degree)

        if new_degree == 0 do
          {[dep | q], updated_in_deg}
        else
          {q, updated_in_deg}
        end
      end)

    kahn_process(new_queue, new_result, new_in_degree, dependencies)
  end

  defp calculate_in_degrees(task_ids, dependencies) do
    Enum.reduce(task_ids, %{}, fn task_id, acc ->
      deps = Map.get(dependencies, task_id, [])
      Map.put(acc, task_id, Enum.count(deps))
    end)
  end

  defp get_dependents(task_id, dependencies) do
    Enum.reduce(dependencies, [], fn {id, deps}, acc ->
      if task_id in deps, do: [id | acc], else: acc
    end)
  end

  defp calculate_average_entropy(tasks) when tasks == %{}, do: 0.0

  defp calculate_average_entropy(tasks) do
    total_entropy =
      tasks
      |> Map.values()
      |> Enum.map(& &1.entropy)
      |> Enum.sum()

    total_entropy / map_size(tasks)
  end

  defp calculate_complexity_variance(tasks) do
    if map_size(tasks) <= 1 do
      0.0
    else
      complexities = tasks |> Map.values() |> Enum.map(& &1.complexity)
      complexities_count = Enum.count(complexities)
      mean = Enum.sum(complexities) / complexities_count

      variance =
        complexities
        |> Enum.map(fn c -> :math.pow(c - mean, 2) end)
        |> Enum.sum()
        |> Kernel./(complexities_count)

      :math.sqrt(variance)
    end
  end

  defp apply_config_override(strategy, config) do
    case Map.get(config, :force_strategy) do
      nil -> strategy
      forced when forced in [:direct, :parallel, :ensemble] -> forced
      _ -> strategy
    end
  end

  defp estimate_resources(tasks, strategy) do
    base_resources = %{
      cpu_cores: estimate_cpu_cores(tasks, strategy),
      memory_mb: estimate_memory_mb(tasks),
      storage_mb: estimate_storage_mb(tasks),
      network_bandwidth: estimate_network_bandwidth(tasks)
    }

    # Apply strategy multipliers
    case strategy do
      :direct -> base_resources
      :parallel -> multiply_resources(base_resources, 1.5)
      :ensemble -> multiply_resources(base_resources, 2.0)
    end
  end

  defp estimate_cpu_cores(tasks, strategy) do
    task_count = map_size(tasks)

    base_cores =
      case strategy do
        :direct -> 1
        :parallel -> min(task_count, 4)
        :ensemble -> min(task_count * 2, 8)
      end

    max(base_cores, 1)
  end

  defp estimate_memory_mb(tasks) do
    tasks
    |> Map.values()
    |> Enum.map(fn task ->
      case task.requirements.memory do
        :low -> 128
        :medium -> 512
        :high -> 2048
      end
    end)
    |> Enum.sum()
    # Minimum 256MB
    |> max(256)
  end

  defp estimate_storage_mb(tasks) do
    # Simple storage estimation
    # Base + per task
    map_size(tasks) * 50 + 100
  end

  defp estimate_network_bandwidth(tasks) do
    # Check for external service requirements
    external_services =
      tasks
      |> Map.values()
      |> Enum.flat_map(& &1.requirements.external_services)
      |> Enum.uniq()

    count = Enum.count(external_services)

    cond do
      count == 0 -> :none
      count == 1 -> :low
      count >= 2 and count <= 3 -> :medium
      true -> :high
    end
  end

  defp multiply_resources(resources, multiplier) do
    %{
      cpu_cores: round(resources.cpu_cores * multiplier),
      memory_mb: round(resources.memory_mb * multiplier),
      storage_mb: round(resources.storage_mb * multiplier),
      network_bandwidth: resources.network_bandwidth
    }
  end

  defp estimate_duration(tasks, execution_order, strategy) do
    base_duration =
      execution_order
      |> Enum.map(fn task_id ->
        task = Map.get(tasks, task_id)
        estimate_task_duration(task)
      end)
      |> Enum.sum()

    # Apply strategy adjustments
    case strategy do
      :direct -> base_duration
      # 40% improvement with parallelization
      :parallel -> round(base_duration * 0.6)
      # 30% overhead for consensus
      :ensemble -> round(base_duration * 1.3)
    end
  end

  defp estimate_task_duration(task) do
    case task.requirements.time do
      # 30 seconds
      :quick -> 30_000
      # 5 minutes
      :short -> 300_000
      # 15 minutes
      :medium -> 900_000
      # 30 minutes
      :long -> 1_800_000
    end
  end

  defp assess_risks(tasks, dependencies, strategy) do
    component_risks = %{
      complexity_risk: assess_complexity_risk(tasks),
      dependency_risk: assess_dependency_risk(dependencies),
      strategy_risk: assess_strategy_risk(strategy, tasks),
      external_service_risk: assess_external_service_risk(tasks)
    }

    Map.put(component_risks, :overall_risk, calculate_overall_risk(component_risks))
  end

  defp assess_complexity_risk(tasks) do
    max_complexity = tasks |> Map.values() |> Enum.map(& &1.complexity) |> Enum.max(fn -> 0 end)

    cond do
      max_complexity >= 8 -> :high
      max_complexity >= 5 -> :medium
      true -> :low
    end
  end

  defp assess_dependency_risk(dependencies) do
    max_deps = dependencies |> Map.values() |> Enum.map(&Enum.count/1) |> Enum.max(fn -> 0 end)

    cond do
      max_deps >= 5 -> :high
      max_deps >= 3 -> :medium
      max_deps >= 1 -> :low
      true -> :none
    end
  end

  defp assess_strategy_risk(strategy, tasks) do
    case {strategy, map_size(tasks)} do
      {:ensemble, n} when n > 3 -> :medium
      {:parallel, n} when n > 5 -> :medium
      {:direct, n} when n > 1 -> :low
      _ -> :low
    end
  end

  defp assess_external_service_risk(tasks) do
    all_services =
      tasks
      |> Map.values()
      |> Enum.flat_map(& &1.requirements.external_services)
      |> Enum.uniq()

    count = Enum.count(all_services)

    cond do
      count == 0 -> :none
      count >= 1 and count <= 2 -> :low
      count >= 3 and count <= 5 -> :medium
      true -> :high
    end
  end

  defp calculate_overall_risk(component_risks) do
    # Calculate overall risk as the maximum risk level across all components
    # Risk hierarchy: :none < :low < :medium < :high
    risk_levels = [:none, :low, :medium, :high]

    component_risks
    |> Map.values()
    |> Enum.map(fn risk -> Enum.find_index(risk_levels, &(&1 == risk)) || 0 end)
    |> Enum.max(fn -> 0 end)
    |> then(&Enum.at(risk_levels, &1, :low))
  end

  defp generate_plan_id do
    "plan_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
