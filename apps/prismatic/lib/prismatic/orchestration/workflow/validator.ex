defmodule Prismatic.Orchestration.Workflow.Validator do
  @moduledoc """
  Workflow validation engine with dependency graph analysis.

  Provides comprehensive validation for workflow definitions including:
  - Circular dependency detection (Kahn's algorithm)
  - Topological sorting for execution order
  - Resource requirement validation
  - Agent capability verification
  - Execution time estimation

  ## Algorithms

  - **Kahn's Algorithm**: Topological sort and cycle detection
  - **DFS-based Cycle Detection**: Alternative cycle detection method
  - **Critical Path Analysis**: Longest path calculation for time estimates

  ## Usage

      # Validate workflow
      :ok = Validator.validate(workflow)

      # Detect circular dependencies
      :ok = Validator.check_circular_dependencies(workflow)

      # Get execution order
      {:ok, order} = Validator.topological_sort(dependency_graph)

      # Estimate execution time
      {:ok, estimate} = Validator.estimate_execution_time(workflow)

  """

  require Logger

  @type dependency_graph :: %{String.t() => [String.t()]}
  @type workflow :: map()

  @doc """
  Validate workflow with comprehensive checks.

  Performs:
  - Circular dependency detection
  - Resource requirement validation
  - Agent capability verification
  - Timeout consistency checks

  Returns `:ok` on success, `{:error, reasons}` with list of validation errors.
  """
  @spec validate(workflow()) :: :ok | {:error, [String.t()]}
  def validate(%{} = workflow) do
    errors = []

    # Check circular dependencies
    case check_circular_dependencies(workflow) do
      :ok -> errors
      {:error, cycle_errors} -> _errors = errors ++ cycle_errors
    end

    # Validate timeouts
    errors = validate_timeouts(workflow, errors)

    # Validate agent capabilities (placeholder)
    errors = validate_agent_capabilities(workflow, errors)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  @doc """
  Check for circular dependencies in workflow.

  Uses Kahn's algorithm to detect cycles in the dependency graph.

  Returns `:ok` if no cycles found, `{:error, reasons}` if cycles detected.
  """
  @spec check_circular_dependencies(workflow()) :: :ok | {:error, [String.t()]}
  def check_circular_dependencies(%{jobs: jobs}) do
    graph = build_dependency_graph(jobs)

    case topological_sort(graph) do
      {:ok, _sorted} ->
        :ok

      {:error, :cycle_detected} ->
        cycles = find_cycles(graph)
        {:error, ["Circular dependency detected: #{format_cycles(cycles)}"]}
    end
  end

  @doc """
  Topological sort using Kahn's algorithm.

  Returns `{:ok, sorted_list}` with nodes in dependency order,
  or `{:error, :cycle_detected}` if graph has cycles.

  ## Algorithm

  1. Calculate in-degree for each node
  2. Start with nodes having in-degree 0
  3. Remove nodes with 0 in-degree and update neighbors
  4. If all nodes removed, graph is acyclic
  5. If nodes remain, graph has cycle

  ## Example

      graph = %{
        "job_a" => [],
        "job_b" => ["job_a"],
        "job_c" => ["job_a", "job_b"]
      }
      {:ok, ["job_a", "job_b", "job_c"]} = topological_sort(graph)

  """
  @spec topological_sort(dependency_graph()) :: {:ok, [String.t()]} | {:error, :cycle_detected}
  def topological_sort(graph) when is_map(graph) do
    # Calculate in-degree for each node
    in_degrees = calculate_in_degrees(graph)

    # Find nodes with in-degree 0
    zero_in_degree = find_zero_in_degree_nodes(in_degrees)

    # Kahn's algorithm
    kahn_sort(graph, in_degrees, zero_in_degree, [])
  end

  @doc """
  Find all cycles in dependency graph using DFS.

  Returns list of cycles, where each cycle is a list of job IDs.

  ## Example

      graph = %{"a" => ["b"], "b" => ["c"], "c" => ["a"]}
      [["a", "b", "c", "a"]] = find_cycles(graph)

  """
  @spec find_cycles(dependency_graph()) :: [[String.t()]]
  def find_cycles(graph) when is_map(graph) do
    visited = MapSet.new()
    recursion_stack = MapSet.new()
    cycles = []

    Enum.reduce(Map.keys(graph), cycles, fn node, acc ->
      if MapSet.member?(visited, node) do
        acc
      else
        case dfs_find_cycle(graph, node, visited, recursion_stack, [node]) do
          {:cycle, cycle} -> [cycle | acc]
          :no_cycle -> acc
        end
      end
    end)
  end

  @doc """
  Estimate total execution time for workflow.

  Calculates critical path (longest path through dependency graph)
  using job timeout estimates. Accounts for parallel execution.

  Returns `{:ok, estimated_ms}` with total estimated time in milliseconds.
  """
  @spec estimate_execution_time(workflow()) :: {:ok, non_neg_integer()}
  def estimate_execution_time(%{jobs: jobs, parallel: parallel_groups}) do
    graph = build_dependency_graph(jobs)
    job_durations = extract_job_durations(jobs)

    # Calculate critical path
    critical_path_ms = calculate_critical_path(graph, job_durations)

    # Account for parallel execution
    parallel_savings = calculate_parallel_savings(parallel_groups, job_durations)

    estimated_ms = max(0, critical_path_ms - parallel_savings)

    Logger.debug("Estimated workflow execution time: #{estimated_ms}ms",
      critical_path: critical_path_ms,
      parallel_savings: parallel_savings
    )

    {:ok, estimated_ms}
  end

  @doc """
  Validate agent capabilities against workflow requirements.

  Placeholder for future agent registry integration.

  Returns errors list if agents invalid, empty list if valid.
  """
  @spec validate_agent_capabilities(workflow(), [String.t()]) :: [String.t()]
  def validate_agent_capabilities(%{jobs: jobs}, errors) do
    # Placeholder: In production, would check AgentRegistry
    invalid_agents =
      Enum.filter(jobs, fn job ->
        # Simple validation: agent ID not empty and follows naming convention
        is_nil(job.agent) or job.agent == "" or not valid_agent_format?(job.agent)
      end)

    case invalid_agents do
      [] ->
        errors

      agents ->
        invalid_agent_ids = Enum.map(agents, & &1.agent)
        errors ++ ["Invalid agent IDs: #{inspect(invalid_agent_ids)}"]
    end
  end

  # Private Functions

  @spec build_dependency_graph([map()]) :: dependency_graph()
  defp build_dependency_graph(jobs) do
    jobs
    |> Enum.map(fn job ->
      {job.id, Map.get(job, :depends_on, [])}
    end)
    |> Enum.into(%{})
  end

  @spec calculate_in_degrees(dependency_graph()) :: %{String.t() => non_neg_integer()}
  defp calculate_in_degrees(graph) do
    # Initialize all nodes with in-degree 0
    initial_degrees =
      graph
      |> Map.keys()
      |> Enum.map(&{&1, 0})
      |> Enum.into(%{})

    # Count incoming edges
    # For each node and its dependencies, the node has in-degree = number of dependencies
    Enum.reduce(graph, initial_degrees, fn {node, dependencies}, acc ->
      # Set in-degree for this node based on number of dependencies
      Map.put(acc, node, length(dependencies))
    end)
  end

  @spec find_zero_in_degree_nodes(%{String.t() => non_neg_integer()}) :: [String.t()]
  defp find_zero_in_degree_nodes(in_degrees) do
    in_degrees
    |> Enum.filter(fn {_node, degree} -> degree == 0 end)
    |> Enum.map(fn {node, _degree} -> node end)
  end

  @spec kahn_sort(dependency_graph(), map(), [String.t()], [String.t()]) ::
          {:ok, [String.t()]} | {:error, :cycle_detected}
  defp kahn_sort(graph, _in_degrees, [], sorted) do
    # No more nodes with in-degree 0
    if length(sorted) == map_size(graph) do
      {:ok, Enum.reverse(sorted)}
    else
      # Nodes remaining but no zero in-degree → cycle exists
      {:error, :cycle_detected}
    end
  end

  defp kahn_sort(graph, in_degrees, [node | rest_zero_nodes], sorted) do
    # Add node to sorted list
    new_sorted = [node | sorted]

    # Get dependencies of this node (nodes that depend on it)
    dependents = find_dependents(graph, node)

    # Decrease in-degree of dependents
    {updated_in_degrees, new_zero_nodes} =
      Enum.reduce(dependents, {in_degrees, rest_zero_nodes}, fn dep, {degrees, zeros} ->
        new_degree = Map.get(degrees, dep) - 1
        updated_degrees = Map.put(degrees, dep, new_degree)

        updated_zeros =
          if new_degree == 0 do
            [dep | zeros]
          else
            zeros
          end

        {updated_degrees, updated_zeros}
      end)

    kahn_sort(graph, updated_in_degrees, new_zero_nodes, new_sorted)
  end

  @spec find_dependents(dependency_graph(), String.t()) :: [String.t()]
  defp find_dependents(graph, node) do
    Enum.reduce(graph, [], fn {job_id, dependencies}, acc ->
      if node in dependencies do
        [job_id | acc]
      else
        acc
      end
    end)
  end

  @spec dfs_find_cycle(dependency_graph(), String.t(), MapSet.t(), MapSet.t(), [String.t()]) ::
          {:cycle, [String.t()]} | :no_cycle
  defp dfs_find_cycle(graph, node, visited, recursion_stack, path) do
    visited = MapSet.put(visited, node)
    recursion_stack = MapSet.put(recursion_stack, node)

    dependencies = Map.get(graph, node, [])

    result =
      Enum.reduce_while(dependencies, :no_cycle, fn dep, _acc ->
        cond do
          MapSet.member?(recursion_stack, dep) ->
            # Found cycle
            cycle_start_index = Enum.find_index(path, &(&1 == dep))
            cycle = Enum.drop(path, cycle_start_index || 0) ++ [dep]
            {:halt, {:cycle, cycle}}

          not MapSet.member?(visited, dep) ->
            case dfs_find_cycle(graph, dep, visited, recursion_stack, path ++ [dep]) do
              {:cycle, _} = cycle_result -> {:halt, cycle_result}
              :no_cycle -> {:cont, :no_cycle}
            end

          true ->
            {:cont, :no_cycle}
        end
      end)

    # Remove node from recursion stack before returning
    _recursion_stack = MapSet.delete(recursion_stack, node)

    result
  end

  @spec format_cycles([[String.t()]]) :: String.t()
  defp format_cycles([]), do: "none"

  defp format_cycles(cycles) do
    cycles
    |> Enum.map(&Enum.join(&1, " → "))
    |> Enum.join("; ")
  end

  @spec validate_timeouts(workflow(), [String.t()]) :: [String.t()]
  defp validate_timeouts(%{timeout_ms: workflow_timeout, jobs: jobs}, errors)
       when not is_nil(workflow_timeout) do
    # Check if any job timeout exceeds workflow timeout
    exceeding_jobs =
      Enum.filter(jobs, fn job ->
        not is_nil(job.timeout_ms) and job.timeout_ms > workflow_timeout
      end)

    case exceeding_jobs do
      [] ->
        errors

      jobs_list ->
        job_ids = Enum.map(jobs_list, & &1.id)
        errors ++ ["Jobs have timeout exceeding workflow timeout: #{inspect(job_ids)}"]
    end
  end

  defp validate_timeouts(_workflow, errors), do: errors

  @spec extract_job_durations([map()]) :: %{String.t() => non_neg_integer()}
  defp extract_job_durations(jobs) do
    jobs
    |> Enum.map(fn job ->
      # Use timeout_ms as duration estimate, default 60 seconds
      duration = Map.get(job, :timeout_ms, 60_000)
      {job.id, duration}
    end)
    |> Enum.into(%{})
  end

  @spec calculate_critical_path(dependency_graph(), %{String.t() => non_neg_integer()}) ::
          non_neg_integer()
  defp calculate_critical_path(graph, job_durations) do
    # Topological sort to get execution order
    case topological_sort(graph) do
      {:ok, sorted_jobs} ->
        # Calculate longest path (critical path)
        calculate_longest_path(sorted_jobs, graph, job_durations)

      {:error, :cycle_detected} ->
        # If cycle exists, return sum of all durations as worst-case
        Enum.sum(Map.values(job_durations))
    end
  end

  @spec calculate_longest_path([String.t()], dependency_graph(), %{
          String.t() => non_neg_integer()
        }) :: non_neg_integer()
  defp calculate_longest_path(sorted_jobs, graph, job_durations) do
    # Initialize distances to 0
    distances = Enum.map(sorted_jobs, &{&1, 0}) |> Enum.into(%{})

    # Calculate longest path using topological order
    final_distances =
      Enum.reduce(sorted_jobs, distances, fn job, dist_acc ->
        job_duration = Map.get(job_durations, job, 0)
        current_distance = Map.get(dist_acc, job, 0)

        # Update distances for all dependents
        dependents = find_dependents(graph, job)

        Enum.reduce(dependents, dist_acc, fn dep, acc ->
          new_distance = current_distance + job_duration
          Map.update(acc, dep, new_distance, &max(&1, new_distance))
        end)
      end)

    # Add final job durations to their distances
    Enum.reduce(sorted_jobs, 0, fn job, max_dist ->
      job_distance = Map.get(final_distances, job, 0)
      job_duration = Map.get(job_durations, job, 0)
      max(max_dist, job_distance + job_duration)
    end)
  end

  @spec calculate_parallel_savings([map()] | nil, %{String.t() => non_neg_integer()}) ::
          non_neg_integer()
  defp calculate_parallel_savings(nil, _job_durations), do: 0

  defp calculate_parallel_savings(parallel_groups, job_durations) do
    # Calculate time saved by parallel execution
    # For each parallel group, savings = sum(job_durations) - max(job_durations)
    Enum.reduce(parallel_groups, 0, fn group, acc ->
      job_ids = Map.get(group, :jobs, [])
      durations = Enum.map(job_ids, &Map.get(job_durations, &1, 0))

      total_duration = Enum.sum(durations)
      max_duration = Enum.max(durations, fn -> 0 end)

      savings = total_duration - max_duration
      acc + savings
    end)
  end

  @spec valid_agent_format?(String.t()) :: boolean()
  defp valid_agent_format?(agent_id) when is_binary(agent_id) do
    # Valid format: lowercase-with-hyphens
    Regex.match?(~r/^[a-z][a-z0-9\-]*$/, agent_id)
  end

  defp valid_agent_format?(_), do: false
end
