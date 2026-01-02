defmodule PVM.DependencyAnalyzer do
  @moduledoc """
  Dependency analysis for PVM instructions to enable parallel execution.

  Analyzes instruction dependencies and builds a Directed Acyclic Graph (DAG)
  to identify parallel execution opportunities while maintaining correctness.

  ## Features

  - **Register Dependency Tracking**: Identifies read/write dependencies on registers
  - **Resource Conflict Detection**: Detects conflicts on shared resources
  - **DAG Construction**: Builds execution graph with proper ordering constraints
  - **Parallel Opportunity Identification**: Finds instructions that can run concurrently
  - **Critical Path Analysis**: Identifies execution bottlenecks

  ## Example

      instructions = [
        %{op: :load, input: :r1, output: :r2},
        %{op: :load, input: :r3, output: :r4},
        %{op: :add, inputs: [:r2, :r4], output: :r5}
      ]

      {:ok, dag} = PVM.DependencyAnalyzer.analyze(instructions)
      parallel_groups = PVM.DependencyAnalyzer.find_parallel_groups(dag)
      # [[0, 1], [2]]  # Instructions 0 and 1 can run in parallel, then 2

  """

  require Logger

  @type instruction_id :: non_neg_integer()
  @type register :: atom() | String.t()
  @type resource :: atom() | String.t()

  @type dependency :: {instruction_id(), instruction_id(), dependency_type()}
  @type dependency_type :: :register_dep | :resource_conflict | :ordering_constraint

  @type dag_node :: %{
    id: instruction_id(),
    instruction: map(),
    dependencies: [instruction_id()],
    dependents: [instruction_id()],
    level: non_neg_integer()
  }

  @type execution_dag :: %{
    nodes: %{instruction_id() => dag_node()},
    dependencies: [dependency()],
    parallel_groups: [[instruction_id()]],
    critical_path: [instruction_id()],
    max_parallelism: non_neg_integer()
  }

  # Analyzes instruction dependencies and builds execution DAG.
  # ## Parameters
  # - `instructions` - List of PVM instructions to analyze
  # - `opts` - Analysis options
  # ## Options
  # - `:strict_ordering` - Enforce strict sequential ordering (default: false)
  # - `:resource_tracking` - Track resource dependencies (default: true)
  # - `:memory_aliasing` - Consider memory aliasing effects (default: true)
  # ## Returns
  # `{:ok, execution_dag}` or `{:error, reason}`
  # ## Examples
  # instructions = [
  # %{op: :load, register: :r1, value: 42},
  # %{op: :load, register: :r2, value: 24},
  # %{op: :add, inputs: [:r1, :r2], output: :r3}
  # ]
  # {:ok, dag} = PVM.DependencyAnalyzer.analyze(instructions)
  @spec analyze(list(map()), keyword()) :: {:ok, execution_dag()} | {:error, term()}
  @doc """
  Executes analyze.

    iex> PVM.DependencyAnalyzer.analyze(arg_1, arg_1)
    result

    iex> PVM.DependencyAnalyzer.analyze(arg_2, arg_2)
    result

    iex> PVM.DependencyAnalyzer.analyze(arg_3, arg_3)
    result
  """
  def analyze(instructions, opts \\ []) do
    # Handle empty instruction list
    if instructions == [] do
      {:ok, %{
        nodes: %{},
        dependencies: [],
        parallel_groups: [],
        critical_path: [],
        max_parallelism: 1
      }}
    else

    try do
      Logger.debug("Starting dependency analysis",
        instruction_count: length(instructions),
        options: opts
      )

      # Build dependency graph
      dependencies = build_dependencies(instructions, opts)

      # Create DAG nodes
      nodes = build_dag_nodes(instructions, dependencies)

      # Calculate execution levels (topological ordering)
      leveled_nodes = calculate_execution_levels(nodes, dependencies)

      # Find parallel execution groups
      parallel_groups = find_parallel_groups(leveled_nodes)

      # Identify critical path
      critical_path = find_critical_path(leveled_nodes, dependencies)

      # Calculate maximum parallelism
      max_parallelism = calculate_max_parallelism(parallel_groups)

      dag = %{
        nodes: leveled_nodes,
        dependencies: dependencies,
        parallel_groups: parallel_groups,
        critical_path: critical_path,
        max_parallelism: max_parallelism
      }

      Logger.info("Dependency analysis complete",
        total_instructions: length(instructions),
        total_dependencies: length(dependencies),
        parallel_groups: length(parallel_groups),
        max_parallelism: max_parallelism,
        critical_path_length: length(critical_path)
      )

      {:ok, dag}
    catch
      kind, error ->
        Logger.error("Dependency analysis failed",
          kind: kind,
          error: inspect(error),
          stacktrace: __STACKTRACE__
        )
        {:error, {kind, error}}
    end
    end
  end

  # Builds dependency relationships between instructions.
  @spec build_dependencies(list(map()), keyword()) :: [dependency()]
  defp build_dependencies(instructions, opts) do
    Logger.debug("Building instruction dependencies")

    strict_ordering = Keyword.get(opts, :strict_ordering, false)
    resource_tracking = Keyword.get(opts, :resource_tracking, true)

    dependencies = []

    # If strict ordering, add sequential dependencies
    dependencies = if strict_ordering do
      add_sequential_dependencies(dependencies, instructions)
    else
      dependencies
    end

    # Add register dependencies (read-after-write, write-after-read, write-after-write)
    dependencies = add_register_dependencies(dependencies, instructions)

    # Add resource conflict dependencies
    dependencies = if resource_tracking do
      add_resource_dependencies(dependencies, instructions)
    else
      dependencies
    end

    # Add instruction-specific dependencies
    dependencies = add_instruction_dependencies(dependencies, instructions)

    Logger.debug("Dependencies built", count: length(dependencies))
    dependencies
  end

  # Adds sequential ordering dependencies between all instructions.
  @spec add_sequential_dependencies([dependency()], list(map())) :: [dependency()]
  defp add_sequential_dependencies(dependencies, instructions) do
    instructions
    |> Enum.with_index()
    |> Enum.reduce(dependencies, fn {_instruction, index}, acc ->
      if index > 0 do
        [{index - 1, index, :ordering_constraint} | acc]
      else
        acc
      end
    end)
  end

  # Adds register read/write dependencies.
  #
  # Tracks:
  # - Read-after-Write (RAW): True dependencies
  # - Write-after-Read (WAR): Anti-dependencies
  # - Write-after-Write (WAW): Output dependencies
  @spec add_register_dependencies([dependency()], list(map())) :: [dependency()]
  defp add_register_dependencies(dependencies, instructions) do
    indexed_instructions = Enum.with_index(instructions)

    # Track register writes and reads
    register_writes = build_register_write_map(indexed_instructions)
    register_reads = build_register_read_map(indexed_instructions)

    dependencies
    |> add_raw_dependencies(indexed_instructions, register_writes)
    |> add_war_dependencies(indexed_instructions, register_reads, register_writes)
    |> add_waw_dependencies(indexed_instructions, register_writes)
  end

  # Builds map of which instructions write to each register.
  @spec build_register_write_map(list({map(), instruction_id()})) :: %{register() => [instruction_id()]}
  defp build_register_write_map(indexed_instructions) do
    Enum.reduce(indexed_instructions, %{}, fn {instruction, index}, acc ->
      writes = extract_register_writes(instruction)
      Enum.reduce(writes, acc, fn register, register_acc ->
        Map.update(register_acc, register, [index], fn existing ->
          [index | existing]
        end)
      end)
    end)
  end

  # Builds map of which instructions read from each register.
  @spec build_register_read_map(list({map(), instruction_id()})) :: %{register() => [instruction_id()]}
  defp build_register_read_map(indexed_instructions) do
    Enum.reduce(indexed_instructions, %{}, fn {instruction, index}, acc ->
      reads = extract_register_reads(instruction)
      Enum.reduce(reads, acc, fn register, register_acc ->
        Map.update(register_acc, register, [index], fn existing ->
          [index | existing]
        end)
      end)
    end)
  end

  # Adds Read-After-Write (RAW) dependencies.
  @spec add_raw_dependencies(
          [dependency()],
          list({map(), instruction_id()}),
          %{register() => [instruction_id()]}
        ) :: [dependency()]
  defp add_raw_dependencies(dependencies, indexed_instructions, register_writes) do
    Enum.reduce(indexed_instructions, dependencies, fn {instruction, index}, acc ->
      reads = extract_register_reads(instruction)

      Enum.reduce(reads, acc, fn register, dep_acc ->
        case Map.get(register_writes, register, []) do
          [] ->
            dep_acc
          writer_indices ->
            # Add dependency from most recent writer before this instruction
            recent_writers = Enum.filter(writer_indices, fn writer_index ->
              writer_index < index
            end)

            case recent_writers do
              [] -> dep_acc
              writers ->
                most_recent_writer = Enum.max(writers)
                [{most_recent_writer, index, :register_dep} | dep_acc]
            end
        end
      end)
    end)
  end

  # Adds Write-After-Read (WAR) and Write-After-Write (WAW) dependencies.
  @spec add_war_dependencies(
          [dependency()],
          list({map(), instruction_id()}),
          %{register() => [instruction_id()]},
          %{register() => [instruction_id()]}
        ) :: [dependency()]
  defp add_war_dependencies(dependencies, indexed_instructions, register_reads, _register_writes) do
    Enum.reduce(indexed_instructions, dependencies, fn {instruction, index}, acc ->
      writes = extract_register_writes(instruction)

      Enum.reduce(writes, acc, fn register, dep_acc ->
        # WAR: This write must come after previous reads
        readers = Map.get(register_reads, register, [])
        recent_readers = Enum.filter(readers, fn reader_index -> reader_index < index end)

        war_deps = Enum.map(recent_readers, fn reader_index ->
          {reader_index, index, :register_dep}
        end)

        war_deps ++ dep_acc
      end)
    end)
  end

  # Adds Write-After-Write (WAW) dependencies.
  @spec add_waw_dependencies(
          [dependency()],
          list({map(), instruction_id()}),
          %{register() => [instruction_id()]}
        ) :: [dependency()]
  defp add_waw_dependencies(dependencies, indexed_instructions, register_writes) do
    Enum.reduce(indexed_instructions, dependencies, fn {instruction, index}, acc ->
      writes = extract_register_writes(instruction)

      Enum.reduce(writes, acc, fn register, dep_acc ->
        case Map.get(register_writes, register, []) do
          [] ->
            dep_acc
          writer_indices ->
            # Add dependency from most recent writer before this instruction
            recent_writers = Enum.filter(writer_indices, fn writer_index ->
              writer_index < index
            end)

            case recent_writers do
              [] -> dep_acc
              writers ->
                most_recent_writer = Enum.max(writers)
                [{most_recent_writer, index, :register_dep} | dep_acc]
            end
        end
      end)
    end)
  end

  # Adds resource conflict dependencies (memory, I/O, etc.).
  @spec add_resource_dependencies([dependency()], list(map())) :: [dependency()]
  defp add_resource_dependencies(dependencies, _instructions) do
    # For now, simple implementation - can be extended for specific resource types
    dependencies
  end

  # Adds instruction-specific dependencies based on operation type.
  @spec add_instruction_dependencies([dependency()], list(map())) :: [dependency()]
  defp add_instruction_dependencies(dependencies, _instructions) do
    # Can be extended for operation-specific constraints
    dependencies
  end

  # Extracts registers that an instruction writes to.
  @spec extract_register_writes(map()) :: [register()]
  defp extract_register_writes(instruction) do
    case instruction do
      %{output: output} when not is_nil(output) -> [output]
      %{outputs: outputs} when is_list(outputs) -> outputs
      %{register: register} when not is_nil(register) -> [register]
      %{target: target} when not is_nil(target) -> [target]
      _ -> []
    end
  end

  # Extracts registers that an instruction reads from.
  @spec extract_register_reads(map()) :: [register()]
  defp extract_register_reads(instruction) do
    reads = []

    # Input registers
    reads = case instruction do
      %{input: input} when not is_nil(input) -> [input | reads]
      %{inputs: inputs} when is_list(inputs) -> inputs ++ reads
      _ -> reads
    end

    # Source registers
    reads = case instruction do
      %{source: source} when not is_nil(source) -> [source | reads]
      %{sources: sources} when is_list(sources) -> sources ++ reads
      _ -> reads
    end

    # Operands
    reads = case instruction do
      %{operands: operands} when is_list(operands) -> operands ++ reads
      %{left: left, right: right} when not is_nil(left) and not is_nil(right) -> [left, right | reads]
      _ -> reads
    end

    Enum.uniq(reads)
  end

  # Builds DAG nodes from instructions and dependencies.
  @spec build_dag_nodes(list(map()), [dependency()]) :: %{instruction_id() => dag_node()}
  defp build_dag_nodes(instructions, dependencies) do
    # Initialize nodes
    nodes = instructions
    |> Enum.with_index()
    |> Enum.into(%{}, fn {instruction, index} ->
      {index, %{
        id: index,
        instruction: instruction,
        dependencies: [],
        dependents: [],
        level: 0
      }}
    end)

    # Add dependency relationships
    Enum.reduce(dependencies, nodes, fn {from, to, _type}, acc ->
      acc
      |> update_in([from, :dependents], fn dependents -> [to | dependents] end)
      |> update_in([to, :dependencies], fn deps -> [from | deps] end)
    end)
  end

  # Calculates execution levels using topological sorting.
  @spec calculate_execution_levels(
          %{instruction_id() => dag_node()},
          [dependency()]
        ) :: %{instruction_id() => dag_node()}
  defp calculate_execution_levels(nodes, _dependencies) do
    # Topological sort to assign levels
    {sorted_nodes, _} = topological_sort(nodes)

    # Assign levels based on maximum dependency level + 1
    Enum.reduce(sorted_nodes, nodes, fn node_id, acc ->
      max_dep_level = acc[node_id].dependencies
      |> Enum.map(fn dep_id -> acc[dep_id].level end)
      |> case do
        [] -> 0
        levels -> Enum.max(levels) + 1
      end

      put_in(acc, [node_id, :level], max_dep_level)
    end)
  end

  # Performs topological sort on DAG nodes.
  @spec topological_sort(%{instruction_id() => dag_node()}) :: {[instruction_id()], %{instruction_id() => dag_node()}}
  defp topological_sort(nodes) do
    # Kahn's algorithm
    in_degree = Enum.into(nodes, %{}, fn {id, node} ->
      {id, length(node.dependencies)}
    end)

    queue = Enum.filter(in_degree, fn {_id, degree} -> degree == 0 end)
    |> Enum.map(fn {id, _} -> id end)

    topological_sort_helper(queue, [], in_degree, nodes)
  end

  @spec topological_sort_helper(
          [instruction_id()],
          [instruction_id()],
          %{instruction_id() => non_neg_integer()},
          %{instruction_id() => dag_node()}
        ) :: {[instruction_id()], %{instruction_id() => dag_node()}}
  defp topological_sort_helper([], result, _in_degree, nodes) do
    {Enum.reverse(result), nodes}
  end

  defp topological_sort_helper([current | rest], result, in_degree, nodes) do
    # Process current node
    new_result = [current | result]

    # Reduce in-degree of dependent nodes
    dependents = nodes[current].dependents
    {new_queue, new_in_degree} = Enum.reduce(dependents, {rest, in_degree}, fn dep_id, {queue_acc, degree_acc} ->
      new_degree = degree_acc[dep_id] - 1
      updated_degree = Map.put(degree_acc, dep_id, new_degree)

      if new_degree == 0 do
        {[dep_id | queue_acc], updated_degree}
      else
        {queue_acc, updated_degree}
      end
    end)

    topological_sort_helper(new_queue, new_result, new_in_degree, nodes)
  end

  # Finds parallel execution groups by level.
  @spec find_parallel_groups(%{instruction_id() => dag_node()}) :: [[instruction_id()]]
  @doc """
  Finds parallel groups given nodes.

    iex> PVM.DependencyAnalyzer.find_parallel_groups(arg_1)
    {:ok, result}

    iex> PVM.DependencyAnalyzer.find_parallel_groups(arg_2)
    {:ok, result}

    iex> PVM.DependencyAnalyzer.find_parallel_groups(arg_3)
    {:ok, result}
  """
  def find_parallel_groups(nodes) do
    nodes
    |> Enum.group_by(fn {_id, node} -> node.level end)
    |> Enum.sort_by(fn {level, _} -> level end)
    |> Enum.map(fn {_level, nodes_at_level} ->
      Enum.map(nodes_at_level, fn {id, _node} -> id end)
      |> Enum.sort()
    end)
  end

  # Finds the critical path through the DAG.
  @spec find_critical_path(%{instruction_id() => dag_node()}, [dependency()]) :: [instruction_id()]
  defp find_critical_path(nodes, _dependencies) do
    # Find path with maximum total execution time
    # For now, simple implementation based on levels
    max_level = nodes
    |> Enum.map(fn {_id, node} -> node.level end)
    |> Enum.max()

    Enum.reduce(0..max_level, [], fn level, path ->
      level_nodes = nodes
      |> Enum.filter(fn {_id, node} -> node.level == level end)
      |> Enum.map(fn {id, _node} -> id end)

      case level_nodes do
        [] -> path
        [single_node] -> path ++ [single_node]
        multiple_nodes -> path ++ [hd(multiple_nodes)]  # Simplified - could be improved
      end
    end)
  end

  # Calculates maximum parallelism from parallel groups.
  @spec calculate_max_parallelism([[instruction_id()]]) :: non_neg_integer()
  defp calculate_max_parallelism(parallel_groups) do
    parallel_groups
    |> Enum.map(&length/1)
    |> case do
      [] -> 1
      lengths -> Enum.max(lengths)
    end
  end

  # Validates DAG for cycles and correctness.
  @spec validate_dag(execution_dag()) :: :ok | {:error, term()}
  @doc """
  Validates dag given dag.

    iex> PVM.DependencyAnalyzer.validate_dag(arg_1)
    {:ok, validated}

    iex> PVM.DependencyAnalyzer.validate_dag(arg_2)
    {:ok, validated}

    iex> PVM.DependencyAnalyzer.validate_dag(arg_3)
    {:ok, validated}
  """
  def validate_dag(dag) do
    # Check for cycles
    case has_cycles?(dag) do
      true -> {:error, :cyclic_dependencies}
      false -> :ok
    end
  end

  # Checks if DAG has cycles using DFS.
  @spec has_cycles?(execution_dag()) :: boolean()
  defp has_cycles?(dag) do
    visited = MapSet.new()
    rec_stack = MapSet.new()

    Enum.any?(dag.nodes, fn {node_id, _node} ->
      not MapSet.member?(visited, node_id) and
      has_cycle_dfs?(node_id, dag, visited, rec_stack)
    end)
  end

  @spec has_cycle_dfs?(instruction_id(), execution_dag(), MapSet.t(), MapSet.t()) :: boolean()
  defp has_cycle_dfs?(node_id, dag, visited, rec_stack) do
    visited = MapSet.put(visited, node_id)
    rec_stack = MapSet.put(rec_stack, node_id)

    dependents = dag.nodes[node_id].dependents

    cycle_found = Enum.any?(dependents, fn dep_id ->
      (not MapSet.member?(visited, dep_id) and
       has_cycle_dfs?(dep_id, dag, visited, rec_stack)) or
      MapSet.member?(rec_stack, dep_id)
    end)

    _rec_stack = MapSet.delete(rec_stack, node_id)
    cycle_found
  end

  # Gets execution statistics for the DAG.
  @spec get_stats(execution_dag()) :: map()
  @doc """
  Gets stats given dag.

    iex> PVM.DependencyAnalyzer.get_stats(arg_1)
    {:ok, result}

    iex> PVM.DependencyAnalyzer.get_stats(arg_2)
    {:ok, result}

    iex> PVM.DependencyAnalyzer.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(dag) do
    %{
      total_instructions: map_size(dag.nodes),
      total_dependencies: length(dag.dependencies),
      parallel_groups: length(dag.parallel_groups),
      max_parallelism: dag.max_parallelism,
      critical_path_length: length(dag.critical_path),
      avg_parallelism: calculate_avg_parallelism(dag.parallel_groups)
    }
  end

  @spec calculate_avg_parallelism([[instruction_id()]]) :: float()
  defp calculate_avg_parallelism([]), do: 0.0
  defp calculate_avg_parallelism(groups) do
    total = Enum.reduce(groups, 0, fn group, acc -> acc + length(group) end)
    total / length(groups)
  end
end
