defmodule Prismatic.Orchestrator.DependencyGraph do
  @moduledoc """
  Directed Acyclic Graph (DAG) operations for job dependency management.

  Provides graph validation, cycle detection, topological sorting, and dependency
  resolution for parallel job execution.

  ## Features

  - **Cycle detection** - Validates DAG properties (acyclic)
  - **Topological sort** - Determines safe execution order using Kahn's algorithm
  - **Dependency validation** - Ensures all dependencies exist
  - **Execution levels** - Groups jobs by parallelizable levels

  ## Usage

      # Build graph from jobs
      jobs = [
        %Job{id: "job-1", dependencies: []},
        %Job{id: "job-2", dependencies: ["job-1"]},
        %Job{id: "job-3", dependencies: ["job-1"]},
        %Job{id: "job-4", dependencies: ["job-2", "job-3"]}
      ]

      {:ok, graph} = DependencyGraph.build(jobs)

      # Validate graph (check for cycles)
      :ok = DependencyGraph.validate(graph)

      # Get topological order
      {:ok, ordered_jobs} = DependencyGraph.topological_sort(jobs)
      # => ["job-1", "job-2", "job-3", "job-4"]

      # Get execution levels for parallel execution
      {:ok, levels} = DependencyGraph.execution_levels(jobs)
      # => [
      #   ["job-1"],           # Level 0: no dependencies
      #   ["job-2", "job-3"],  # Level 1: depend on job-1
      #   ["job-4"]            # Level 2: depend on job-2, job-3
      # ]

  """

  require Logger

  alias Prismatic.Orchestrator.Job

  @type graph :: %{
          required(:nodes) => MapSet.t(String.t()),
          required(:edges) => %{String.t() => [String.t()]},
          required(:in_degree) => %{String.t() => non_neg_integer()}
        }

  @type validation_error ::
          :cycle_detected
          | :missing_dependency
          | :invalid_job_structure
          | {:invalid_dependency, String.t()}

  @doc """
  Build dependency graph from list of jobs.

  ## Parameters

  - `jobs` - List of Job structs with dependencies

  ## Returns

  `{:ok, graph}` with graph structure or `{:error, reason}` if invalid.

  ## Examples

      iex> jobs = [
      ...>   %Job{id: "job-1", dependencies: []},
      ...>   %Job{id: "job-2", dependencies: ["job-1"]}
      ...> ]
      iex> {:ok, graph} = DependencyGraph.build(jobs)
      iex> MapSet.member?(graph.nodes, "job-1")
      true
      iex> MapSet.member?(graph.nodes, "job-2")
      true

  """
  @spec build([Job.t()]) :: {:ok, graph()} | {:error, validation_error()}
  def build(jobs) when is_list(jobs) do
    # Extract nodes
    nodes = jobs |> Enum.map(& &1.id) |> MapSet.new()

    # Build edges and in-degree map
    {edges, in_degree} =
      Enum.reduce(jobs, {%{}, %{}}, fn job, {edges_acc, in_degree_acc} ->
        # Initialize job node
        edges_acc = Map.put_new(edges_acc, job.id, [])
        in_degree_acc = Map.put_new(in_degree_acc, job.id, 0)

        # Process dependencies
        Enum.reduce(job.dependencies, {edges_acc, in_degree_acc}, fn dep, {e_acc, d_acc} ->
          # Add edge from dependency to job
          e_acc = Map.update(e_acc, dep, [job.id], &[job.id | &1])
          # Increment in-degree for job
          d_acc = Map.update(d_acc, job.id, 1, &(&1 + 1))

          {e_acc, d_acc}
        end)
      end)

    graph = %{
      nodes: nodes,
      edges: edges,
      in_degree: in_degree
    }

    {:ok, graph}
  end

  @doc """
  Validate DAG properties (acyclic, all dependencies exist).

  ## Parameters

  - `graph` - Graph structure from build/1

  ## Returns

  `:ok` if valid, `{:error, reason}` if invalid.

  ## Examples

      iex> jobs = [%Job{id: "job-1", dependencies: []}]
      iex> {:ok, graph} = DependencyGraph.build(jobs)
      iex> DependencyGraph.validate(graph)
      :ok

      iex> jobs = [
      ...>   %Job{id: "job-1", dependencies: ["job-2"]},
      ...>   %Job{id: "job-2", dependencies: ["job-1"]}
      ...> ]
      iex> {:ok, graph} = DependencyGraph.build(jobs)
      iex> DependencyGraph.validate(graph)
      {:error, :cycle_detected}

  """
  @spec validate(graph()) :: :ok | {:error, validation_error()}
  def validate(%{nodes: nodes, edges: edges, in_degree: in_degree}) do
    # Check 1: All edge targets exist in nodes
    with :ok <- validate_edges_exist(edges, nodes) do
      # Check 2: No cycles (topological sort succeeds)
      case topological_sort_internal(nodes, edges, in_degree) do
        {:ok, sorted} ->
          # Verify all nodes were sorted
          if length(sorted) == MapSet.size(nodes) do
            :ok
          else
            {:error, :cycle_detected}
          end

        {:error, _reason} = error ->
          error
      end
    end
  end

  @doc """
  Perform topological sort on jobs using Kahn's algorithm.

  Returns jobs in dependency-respecting order: if job A depends on job B,
  B will appear before A in the result.

  ## Parameters

  - `jobs` - List of Job structs with dependencies

  ## Returns

  `{:ok, [job_id]}` with ordered job IDs, or `{:error, reason}` if cycle detected.

  ## Examples

      iex> jobs = [
      ...>   %Job{id: "job-3", dependencies: ["job-1"]},
      ...>   %Job{id: "job-1", dependencies: []},
      ...>   %Job{id: "job-2", dependencies: ["job-1"]}
      ...> ]
      iex> {:ok, ordered} = DependencyGraph.topological_sort(jobs)
      iex> [first | rest] = ordered
      iex> first
      "job-1"
      iex> Enum.sort(rest)
      ["job-2", "job-3"]

  """
  @spec topological_sort([Job.t()]) :: {:ok, [String.t()]} | {:error, validation_error()}
  def topological_sort(jobs) when is_list(jobs) do
    with {:ok, graph} <- build(jobs),
         :ok <- validate(graph) do
      topological_sort_internal(graph.nodes, graph.edges, graph.in_degree)
    end
  end

  @doc """
  Calculate execution levels for parallel scheduling.

  Groups jobs into levels where all jobs in a level can execute in parallel
  (no dependencies within level, all dependencies in previous levels).

  ## Parameters

  - `jobs` - List of Job structs with dependencies

  ## Returns

  `{:ok, [[job_id]]}` with levels of parallelizable jobs, or `{:error, reason}`.

  ## Examples

      iex> jobs = [
      ...>   %Job{id: "job-1", dependencies: []},
      ...>   %Job{id: "job-2", dependencies: []},
      ...>   %Job{id: "job-3", dependencies: ["job-1"]},
      ...>   %Job{id: "job-4", dependencies: ["job-1", "job-2"]}
      ...> ]
      iex> {:ok, levels} = DependencyGraph.execution_levels(jobs)
      iex> length(levels)
      2
      iex> Enum.sort(hd(levels))
      ["job-1", "job-2"]
      iex> Enum.sort(Enum.at(levels, 1))
      ["job-3", "job-4"]

  """
  @spec execution_levels([Job.t()]) :: {:ok, [[String.t()]]} | {:error, validation_error()}
  def execution_levels(jobs) when is_list(jobs) do
    with {:ok, graph} <- build(jobs),
         :ok <- validate(graph) do
      calculate_levels(graph.nodes, graph.edges, graph.in_degree)
    end
  end

  @doc """
  Find all jobs that are ready to execute (no pending dependencies).

  ## Parameters

  - `jobs` - List of all jobs
  - `completed_job_ids` - Set of completed job IDs

  ## Returns

  List of job IDs that can execute now.

  ## Examples

      iex> jobs = [
      ...>   %Job{id: "job-1", dependencies: []},
      ...>   %Job{id: "job-2", dependencies: ["job-1"]},
      ...>   %Job{id: "job-3", dependencies: ["job-1"]}
      ...> ]
      iex> ready = DependencyGraph.ready_jobs(jobs, MapSet.new())
      iex> ready
      ["job-1"]
      iex> ready = DependencyGraph.ready_jobs(jobs, MapSet.new(["job-1"]))
      iex> Enum.sort(ready)
      ["job-2", "job-3"]

  """
  @spec ready_jobs([Job.t()], MapSet.t(String.t())) :: [String.t()]
  def ready_jobs(jobs, completed_job_ids) when is_list(jobs) do
    jobs
    |> Enum.filter(fn job ->
      # Job not already completed
      # All dependencies completed
      not MapSet.member?(completed_job_ids, job.id) and
        Enum.all?(job.dependencies, &MapSet.member?(completed_job_ids, &1))
    end)
    |> Enum.map(& &1.id)
  end

  # === Private Functions ===

  @spec validate_edges_exist(%{String.t() => [String.t()]}, MapSet.t(String.t())) ::
          :ok | {:error, {:invalid_dependency, String.t()}}
  defp validate_edges_exist(edges, nodes) do
    edges
    |> Enum.reduce_while(:ok, fn {from, targets}, _acc ->
      # Check if 'from' node exists
      if not MapSet.member?(nodes, from) do
        {:halt, {:error, {:invalid_dependency, from}}}
      else
        # Check if all target nodes exist
        case Enum.find(targets, fn target -> not MapSet.member?(nodes, target) end) do
          nil -> {:cont, :ok}
          missing -> {:halt, {:error, {:invalid_dependency, missing}}}
        end
      end
    end)
  end

  @spec topological_sort_internal(
          MapSet.t(String.t()),
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()}
        ) :: {:ok, [String.t()]} | {:error, :cycle_detected}
  defp topological_sort_internal(_nodes, edges, in_degree) do
    # Kahn's algorithm implementation

    # Step 1: Find all nodes with in-degree 0
    queue =
      in_degree
      |> Enum.filter(fn {_node, degree} -> degree == 0 end)
      |> Enum.map(fn {node, _degree} -> node end)

    # Step 2: Process queue
    do_topological_sort(queue, edges, in_degree, [])
  end

  @spec do_topological_sort(
          [String.t()],
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()},
          [String.t()]
        ) :: {:ok, [String.t()]} | {:error, :cycle_detected}
  defp do_topological_sort([], _edges, _in_degree, result) do
    # Queue empty - done
    {:ok, Enum.reverse(result)}
  end

  defp do_topological_sort([current | rest], edges, in_degree, result) do
    # Add current to result
    new_result = [current | result]

    # Get neighbors (nodes that depend on current)
    neighbors = Map.get(edges, current, [])

    # Decrement in-degree for all neighbors
    {new_in_degree, new_queue} =
      Enum.reduce(neighbors, {in_degree, rest}, fn neighbor, {degree_acc, queue_acc} ->
        new_degree = Map.get(degree_acc, neighbor, 0) - 1
        degree_acc = Map.put(degree_acc, neighbor, new_degree)

        # If in-degree becomes 0, add to queue
        if new_degree == 0 do
          {degree_acc, [neighbor | queue_acc]}
        else
          {degree_acc, queue_acc}
        end
      end)

    # Continue processing
    do_topological_sort(new_queue, edges, new_in_degree, new_result)
  end

  @spec calculate_levels(
          MapSet.t(String.t()),
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()}
        ) :: {:ok, [[String.t()]]} | {:error, :cycle_detected}
  defp calculate_levels(nodes, edges, in_degree) do
    # Similar to topological sort, but group by level

    # Start with level 0 (no dependencies)
    level_0 =
      in_degree
      |> Enum.filter(fn {_node, degree} -> degree == 0 end)
      |> Enum.map(fn {node, _degree} -> node end)

    do_calculate_levels([level_0], edges, in_degree, MapSet.new(level_0), MapSet.size(nodes))
  end

  @spec do_calculate_levels(
          [[String.t()]],
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()},
          MapSet.t(String.t()),
          non_neg_integer()
        ) :: {:ok, [[String.t()]]} | {:error, :cycle_detected}
  defp do_calculate_levels(levels, edges, in_degree, processed, total_nodes) do
    # Check if all nodes processed (use regular comparison, not in guard)
    if MapSet.size(processed) == total_nodes do
      # All nodes processed
      {:ok, Enum.reverse(levels)}
    else
      # Continue processing
      do_calculate_levels_continue(levels, edges, in_degree, processed, total_nodes)
    end
  end

  @spec do_calculate_levels_continue(
          [[String.t()]],
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()},
          MapSet.t(String.t()),
          non_neg_integer()
        ) :: {:ok, [[String.t()]]} | {:error, :cycle_detected}
  defp do_calculate_levels_continue(levels, edges, in_degree, processed, total_nodes) do
    current_level = hd(levels)

    # Process all nodes in current level
    {new_in_degree, next_level_candidates} =
      Enum.reduce(current_level, {in_degree, []}, fn node, {degree_acc, candidates_acc} ->
        # Get neighbors
        neighbors = Map.get(edges, node, [])

        # Decrement in-degree for all neighbors
        Enum.reduce(neighbors, {degree_acc, candidates_acc}, fn neighbor, {d_acc, c_acc} ->
          new_degree = Map.get(d_acc, neighbor, 0) - 1
          d_acc = Map.put(d_acc, neighbor, new_degree)

          # If in-degree becomes 0 and not already processed, add to candidates
          if new_degree == 0 and not MapSet.member?(processed, neighbor) do
            {d_acc, [neighbor | c_acc]}
          else
            {d_acc, c_acc}
          end
        end)
      end)

    next_level = Enum.uniq(next_level_candidates)

    if next_level == [] and MapSet.size(processed) < total_nodes do
      # No more nodes to process but not all nodes processed - cycle detected
      {:error, :cycle_detected}
    else
      new_processed = Enum.reduce(next_level, processed, &MapSet.put(&2, &1))
      do_calculate_levels([next_level | levels], edges, new_in_degree, new_processed, total_nodes)
    end
  end
end
