# =============================================================================
# PrismaticIrPvmWeb Benchee Benchmark Suite
# =============================================================================
#
# Comprehensive benchmark suite for prismatic_ir_pvm_web (IR/PVM web interface)
# following 3NL approach:
# - L1 (Logic): Prolog-inspired constraint validation and IR verification
# - L2 (Neural): Pattern recognition in IR graphs and execution optimization
# - L3 (Linguistic): Natural language reporting and human-readable visualizations
#
# Run with: mix run bench/ir_pvm_web_bench.exs
#
# Alternative standalone execution (without mix):
#   elixir -r bench/ir_pvm_web_bench.exs
#   (requires Mix.install below to be uncommented)
#
# =============================================================================

# Uncomment for standalone execution without mix:
# Mix.install([{:benchee, "~> 1.3"}, {:jason, "~> 1.4"}])

# =============================================================================
# Mock Modules and Helpers
# =============================================================================

defmodule IrPvmBenchHelper do
  @moduledoc """
  Helper functions for IR/PVM benchmark setup and testing.
  """

  @doc "Generate random string of given length"
  def random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode64()
    |> binary_part(0, min(length, 64))
  end

  @doc "Generate random node ID"
  def random_node_id(prefix \\ "node") do
    "#{prefix}_#{:erlang.unique_integer([:positive])}"
  end

  @doc "Generate sample IR node"
  def sample_ir_node(opts \\ []) do
    kind = Keyword.get(opts, :kind, Enum.random([:input, :transform, :side_effect, :decision, :aggregate, :mcp_call]))
    %{
      "id" => Keyword.get(opts, :id, random_node_id()),
      "kind" => Atom.to_string(kind),
      "op" => Keyword.get(opts, :op, sample_op_for_kind(kind)),
      "inputs" => Keyword.get(opts, :inputs, []),
      "outputs" => Keyword.get(opts, :outputs, [random_node_id("output")]),
      "metadata" => %{
        "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "version" => "1.0"
      }
    }
  end

  @doc "Generate sample IR edge"
  def sample_ir_edge(source, target, opts \\ []) do
    %{
      "source" => source,
      "target" => target,
      "type" => Keyword.get(opts, :type, "data"),
      "label" => Keyword.get(opts, :label, ""),
      "metadata" => %{}
    }
  end

  @doc "Generate sample IR program with N nodes"
  def sample_ir_program(node_count \\ 10) do
    nodes = Enum.map(1..node_count, fn i ->
      kind = case rem(i, 5) do
        0 -> :input
        1 -> :transform
        2 -> :side_effect
        3 -> :decision
        4 -> :aggregate
      end
      sample_ir_node(id: "node_#{i}", kind: kind)
    end)

    # Create linear edges
    edges = Enum.chunk_every(nodes, 2, 1, :discard)
    |> Enum.map(fn [n1, n2] ->
      sample_ir_edge(n1["id"], n2["id"])
    end)

    %{
      "id" => "program_#{:erlang.unique_integer([:positive])}",
      "name" => "Sample Program",
      "version" => "1.0.0",
      "nodes" => nodes,
      "edges" => edges,
      "entry_point" => List.first(nodes)["id"],
      "metadata" => %{
        "author" => "benchmark",
        "created_at" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  end

  @doc "Generate sample workflow"
  def sample_workflow(node_count \\ 5) do
    program = sample_ir_program(node_count)
    %{
      id: :erlang.unique_integer([:positive]),
      name: "Workflow #{:erlang.unique_integer([:positive])}",
      description: "Sample workflow for benchmarking",
      nodes: program["nodes"],
      edges: program["edges"],
      status: Enum.random([:draft, :active, :paused, :completed]),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc "Generate sample execution state"
  def sample_execution_state(program) do
    %{
      id: :erlang.unique_integer([:positive]),
      program_id: program["id"],
      status: Enum.random([:pending, :running, :completed, :failed, :paused]),
      current_node: Enum.random(program["nodes"])["id"],
      executed_nodes: [],
      pending_nodes: Enum.map(program["nodes"], & &1["id"]),
      stack: [],
      registers: %{},
      memory: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        node_count: length(program["nodes"]),
        edge_count: length(program["edges"]),
        execution_time_ms: 0
      }
    }
  end

  defp sample_op_for_kind(:input), do: Enum.random(["http_get", "db_query", "file_read", "api_call"])
  defp sample_op_for_kind(:transform), do: Enum.random(["map", "filter", "reduce", "transform", "parse"])
  defp sample_op_for_kind(:side_effect), do: Enum.random(["log", "notify", "persist", "emit"])
  defp sample_op_for_kind(:decision), do: Enum.random(["branch", "switch", "gate", "condition"])
  defp sample_op_for_kind(:aggregate), do: Enum.random(["merge", "join", "collect", "accumulate"])
  defp sample_op_for_kind(:mcp_call), do: Enum.random(["invoke", "execute", "call", "dispatch"])

  @doc "Measure memory usage"
  def memory_usage do
    :erlang.memory(:total)
  end

  @doc "Get process count"
  def process_count do
    length(Process.list())
  end
end

# -----------------------------------------------------------------------------
# Mock IR Parser and Validator
# -----------------------------------------------------------------------------

defmodule MockIRParser do
  @moduledoc """
  Mock IR parser for benchmarking parsing and validation operations.
  """

  @valid_node_kinds ~w(input transform side_effect decision aggregate mcp_call output)
  @valid_edge_types ~w(data control dependency)

  @doc "Parse IR from JSON string"
  def parse(json_string) when is_binary(json_string) do
    case Jason.decode(json_string) do
      {:ok, data} -> validate_structure(data)
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  end

  @doc "Parse and validate IR program"
  def parse_program(program_data) when is_map(program_data) do
    with :ok <- validate_program_structure(program_data),
         :ok <- validate_nodes(program_data["nodes"]),
         :ok <- validate_edges(program_data["edges"], program_data["nodes"]),
         :ok <- validate_connectivity(program_data) do
      {:ok, program_data}
    end
  end

  @doc "Validate a single node"
  def validate_node(node) when is_map(node) do
    cond do
      !Map.has_key?(node, "id") -> {:error, :missing_id}
      !Map.has_key?(node, "kind") -> {:error, :missing_kind}
      node["kind"] not in @valid_node_kinds -> {:error, {:invalid_kind, node["kind"]}}
      true -> :ok
    end
  end

  @doc "Validate a single edge"
  def validate_edge(edge, node_ids) when is_map(edge) do
    cond do
      !Map.has_key?(edge, "source") -> {:error, :missing_source}
      !Map.has_key?(edge, "target") -> {:error, :missing_target}
      edge["source"] not in node_ids -> {:error, {:invalid_source, edge["source"]}}
      edge["target"] not in node_ids -> {:error, {:invalid_target, edge["target"]}}
      edge["type"] && edge["type"] not in @valid_edge_types -> {:error, {:invalid_type, edge["type"]}}
      true -> :ok
    end
  end

  @doc "Check for cycles in the graph"
  def detect_cycles(nodes, edges) do
    graph = build_adjacency_list(edges)
    node_ids = Enum.map(nodes, & &1["id"])

    # Simple cycle detection using DFS
    Enum.reduce_while(node_ids, {:ok, false}, fn node_id, _acc ->
      case dfs_cycle_check(node_id, graph, MapSet.new(), MapSet.new()) do
        {:cycle, path} -> {:halt, {:error, {:cycle_detected, path}}}
        :no_cycle -> {:cont, {:ok, false}}
      end
    end)
  end

  @doc "Compute topological order"
  def topological_sort(nodes, edges) do
    graph = build_adjacency_list(edges)
    in_degree = compute_in_degrees(nodes, edges)
    node_ids = Enum.map(nodes, & &1["id"])

    # Kahn's algorithm
    queue = Enum.filter(node_ids, &(Map.get(in_degree, &1, 0) == 0))
    topo_sort(queue, graph, in_degree, [])
  end

  defp validate_structure(data) when is_map(data) do
    if Map.has_key?(data, "nodes") and Map.has_key?(data, "edges") do
      {:ok, data}
    else
      {:error, :invalid_structure}
    end
  end
  defp validate_structure(_), do: {:error, :invalid_structure}

  defp validate_program_structure(program) do
    required = ["id", "nodes", "edges"]
    missing = Enum.filter(required, &(!Map.has_key?(program, &1)))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_fields, missing}}
    end
  end

  defp validate_nodes(nodes) when is_list(nodes) do
    Enum.reduce_while(nodes, :ok, fn node, _acc ->
      case validate_node(node) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
  defp validate_nodes(_), do: {:error, :nodes_not_list}

  defp validate_edges(edges, nodes) when is_list(edges) and is_list(nodes) do
    node_ids = Enum.map(nodes, & &1["id"])
    Enum.reduce_while(edges, :ok, fn edge, _acc ->
      case validate_edge(edge, node_ids) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
  defp validate_edges(_, _), do: {:error, :invalid_edges}

  defp validate_connectivity(program) do
    nodes = program["nodes"]
    edges = program["edges"]
    entry = program["entry_point"]

    if entry do
      reachable = compute_reachable(entry, edges)
      all_ids = MapSet.new(Enum.map(nodes, & &1["id"]))

      if MapSet.subset?(all_ids, reachable) do
        :ok
      else
        unreachable = MapSet.difference(all_ids, reachable)
        {:error, {:unreachable_nodes, MapSet.to_list(unreachable)}}
      end
    else
      :ok
    end
  end

  defp build_adjacency_list(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge["source"], [edge["target"]], &[edge["target"] | &1])
    end)
  end

  defp compute_in_degrees(nodes, edges) do
    node_ids = Enum.map(nodes, & &1["id"])
    initial = Map.new(node_ids, fn id -> {id, 0} end)

    Enum.reduce(edges, initial, fn edge, acc ->
      Map.update(acc, edge["target"], 1, &(&1 + 1))
    end)
  end

  defp compute_reachable(start, edges) do
    graph = build_adjacency_list(edges)
    bfs([start], graph, MapSet.new([start]))
  end

  defp bfs([], _graph, visited), do: visited
  defp bfs([node | rest], graph, visited) do
    neighbors = Map.get(graph, node, [])
    new_neighbors = Enum.filter(neighbors, &(!MapSet.member?(visited, &1)))
    new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
    bfs(rest ++ new_neighbors, graph, new_visited)
  end

  defp dfs_cycle_check(node, graph, visiting, visited) do
    cond do
      MapSet.member?(visiting, node) -> {:cycle, [node]}
      MapSet.member?(visited, node) -> :no_cycle
      true ->
        visiting = MapSet.put(visiting, node)
        neighbors = Map.get(graph, node, [])

        result = Enum.reduce_while(neighbors, :no_cycle, fn neighbor, _acc ->
          case dfs_cycle_check(neighbor, graph, visiting, visited) do
            {:cycle, path} -> {:halt, {:cycle, [node | path]}}
            :no_cycle -> {:cont, :no_cycle}
          end
        end)

        case result do
          {:cycle, _} = cycle -> cycle
          :no_cycle -> :no_cycle
        end
    end
  end

  defp topo_sort([], _graph, _in_degree, result), do: {:ok, Enum.reverse(result)}
  defp topo_sort([node | rest], graph, in_degree, result) do
    neighbors = Map.get(graph, node, [])

    new_in_degree = Enum.reduce(neighbors, in_degree, fn neighbor, acc ->
      Map.update(acc, neighbor, 0, &max(0, &1 - 1))
    end)

    new_zero_degree = Enum.filter(neighbors, &(Map.get(new_in_degree, &1, 0) == 0))
    new_queue = rest ++ new_zero_degree

    topo_sort(new_queue, graph, new_in_degree, [node | result])
  end
end

# -----------------------------------------------------------------------------
# Mock PVM Executor
# -----------------------------------------------------------------------------

defmodule MockPVMExecutor do
  @moduledoc """
  Mock PVM executor for benchmarking execution simulation.
  """

  @doc "Create new execution context"
  def new_context(program) do
    %{
      program: program,
      current_node: nil,
      stack: [],
      registers: %{},
      memory: %{},
      executed: [],
      pending: Enum.map(program["nodes"], & &1["id"]),
      status: :ready,
      step_count: 0,
      start_time: System.monotonic_time(:microsecond)
    }
  end

  @doc "Initialize execution"
  def init(context) do
    entry = context.program["entry_point"] || List.first(context.pending)
    %{context |
      current_node: entry,
      status: :running
    }
  end

  @doc "Execute single step"
  def step(context) do
    if context.status != :running do
      {:error, :not_running}
    else
      node = find_node(context.program, context.current_node)

      if node do
        # Simulate node execution
        result = execute_node(node, context)

        new_context = %{context |
          executed: [context.current_node | context.executed],
          pending: List.delete(context.pending, context.current_node),
          step_count: context.step_count + 1,
          registers: Map.merge(context.registers, result.registers || %{}),
          memory: Map.merge(context.memory, result.memory || %{})
        }

        # Determine next node
        next_node = get_next_node(context.program, context.current_node)

        if next_node do
          {:ok, %{new_context | current_node: next_node}}
        else
          {:done, %{new_context | status: :completed, current_node: nil}}
        end
      else
        {:error, :node_not_found}
      end
    end
  end

  @doc "Execute until completion or max steps"
  def run(context, max_steps \\ 1000) do
    context = init(context)
    run_loop(context, max_steps)
  end

  @doc "Pause execution"
  def pause(context) do
    %{context | status: :paused}
  end

  @doc "Resume execution"
  def resume(context) do
    if context.status == :paused do
      %{context | status: :running}
    else
      context
    end
  end

  @doc "Get execution metrics"
  def get_metrics(context) do
    elapsed = System.monotonic_time(:microsecond) - context.start_time
    %{
      status: context.status,
      step_count: context.step_count,
      executed_nodes: length(context.executed),
      pending_nodes: length(context.pending),
      elapsed_us: elapsed,
      avg_step_us: if(context.step_count > 0, do: elapsed / context.step_count, else: 0)
    }
  end

  @doc "Create checkpoint"
  def checkpoint(context) do
    %{
      context: context,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      checksum: :erlang.phash2(context)
    }
  end

  @doc "Restore from checkpoint"
  def restore(checkpoint) do
    checkpoint.context
  end

  defp run_loop(context, 0), do: {:max_steps, context}
  defp run_loop(context, remaining) do
    case step(context) do
      {:ok, new_context} -> run_loop(new_context, remaining - 1)
      {:done, final_context} -> {:ok, final_context}
      {:error, reason} -> {:error, reason, context}
    end
  end

  defp find_node(program, node_id) do
    Enum.find(program["nodes"], &(&1["id"] == node_id))
  end

  defp get_next_node(program, current_id) do
    edge = Enum.find(program["edges"], &(&1["source"] == current_id))
    if edge, do: edge["target"], else: nil
  end

  defp execute_node(node, _context) do
    # Simulate different execution times based on node type
    delay = case node["kind"] do
      "input" -> 10
      "transform" -> 5
      "side_effect" -> 20
      "decision" -> 3
      "aggregate" -> 8
      "mcp_call" -> 50
      _ -> 5
    end

    # Simulate work
    :timer.sleep(div(delay, 10))

    %{
      registers: %{"result_#{node["id"]}" => "executed"},
      memory: %{}
    }
  end
end

# -----------------------------------------------------------------------------
# Mock Graph Visualization
# -----------------------------------------------------------------------------

defmodule MockGraphVisualization do
  @moduledoc """
  Mock graph visualization for benchmarking visualization data generation.
  """

  @node_colors %{
    "input" => "#3B82F6",
    "transform" => "#8B5CF6",
    "side_effect" => "#EF4444",
    "decision" => "#F59E0B",
    "aggregate" => "#10B981",
    "mcp_call" => "#06B6D4",
    "output" => "#6366F1"
  }

  @doc "Generate visualization data for a workflow"
  def generate_viz_data(workflow) do
    nodes = Enum.map(workflow.nodes, fn node ->
      %{
        id: node["id"],
        label: node["op"] || node["kind"],
        color: Map.get(@node_colors, node["kind"], "#9CA3AF"),
        kind: node["kind"],
        x: :rand.uniform(800),
        y: :rand.uniform(600),
        metadata: node["metadata"]
      }
    end)

    edges = Enum.map(workflow.edges, fn edge ->
      %{
        source: edge["source"],
        target: edge["target"],
        type: edge["type"] || "data",
        label: edge["label"],
        animated: edge["type"] == "control"
      }
    end)

    %{
      nodes: nodes,
      edges: edges,
      layout: "dagre",
      direction: "TB",
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc "Generate force-directed layout positions"
  def compute_layout(nodes, edges, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 100)
    width = Keyword.get(opts, :width, 800)
    height = Keyword.get(opts, :height, 600)

    # Initialize random positions
    positions = Enum.reduce(nodes, %{}, fn node, acc ->
      Map.put(acc, node["id"], {:rand.uniform(width), :rand.uniform(height)})
    end)

    # Build edge lookup
    edge_map = Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge["source"], [edge["target"]], &[edge["target"] | &1])
    end)

    # Simulate force-directed layout (simplified)
    final_positions = Enum.reduce(1..iterations, positions, fn _i, pos ->
      simulate_forces(pos, edge_map, width, height)
    end)

    Enum.map(nodes, fn node ->
      {x, y} = Map.get(final_positions, node["id"], {0, 0})
      Map.merge(node, %{"x" => x, "y" => y})
    end)
  end

  @doc "Generate hierarchical layout"
  def compute_hierarchical_layout(nodes, edges, _opts \\ []) do
    # Compute levels using topological order
    {:ok, order} = MockIRParser.topological_sort(nodes, edges)

    levels = Enum.with_index(order)
    |> Enum.reduce(%{}, fn {node_id, idx}, acc ->
      Map.put(acc, node_id, idx)
    end)

    # Assign positions based on levels
    Enum.map(nodes, fn node ->
      level = Map.get(levels, node["id"], 0)
      x = 100 + level * 150
      y = 100 + rem(:erlang.phash2(node["id"]), 5) * 80
      Map.merge(node, %{"x" => x, "y" => y})
    end)
  end

  @doc "Generate execution trace visualization"
  def generate_trace_viz(execution_context) do
    executed = execution_context.executed
    current = execution_context.current_node

    %{
      executed_nodes: Enum.map(executed, fn id ->
        %{id: id, status: "completed", color: "#10B981"}
      end),
      current_node: if(current, do: %{id: current, status: "running", color: "#F59E0B"}, else: nil),
      pending_nodes: Enum.map(execution_context.pending, fn id ->
        %{id: id, status: "pending", color: "#9CA3AF"}
      end),
      stack_depth: length(execution_context.stack),
      register_count: map_size(execution_context.registers)
    }
  end

  @doc "Generate minimap data"
  def generate_minimap(nodes, width \\ 150, height \\ 100) do
    node_positions = Enum.map(nodes, fn node ->
      x = (node["x"] || 0) / 800 * width
      y = (node["y"] || 0) / 600 * height
      %{id: node["id"], x: x, y: y}
    end)

    %{
      width: width,
      height: height,
      nodes: node_positions,
      viewport: %{x: 0, y: 0, width: 50, height: 40}
    }
  end

  defp simulate_forces(positions, edge_map, width, height) do
    # Simplified force simulation
    Enum.reduce(positions, positions, fn {node_id, {x, y}}, acc ->
      # Repulsion from other nodes
      repulsion = Enum.reduce(positions, {0, 0}, fn {other_id, {ox, oy}}, {dx, dy} ->
        if node_id != other_id do
          dist = max(1, :math.sqrt(:math.pow(x - ox, 2) + :math.pow(y - oy, 2)))
          force = min(50, 100 / dist)
          {dx + (x - ox) / dist * force, dy + (y - oy) / dist * force}
        else
          {dx, dy}
        end
      end)

      # Attraction to connected nodes
      neighbors = Map.get(edge_map, node_id, [])
      attraction = Enum.reduce(neighbors, {0, 0}, fn neighbor_id, {dx, dy} ->
        case Map.get(positions, neighbor_id) do
          {nx, ny} ->
            {dx + (nx - x) * 0.01, dy + (ny - y) * 0.01}
          nil ->
            {dx, dy}
        end
      end)

      # Apply forces with damping
      {rx, ry} = repulsion
      {ax, ay} = attraction
      new_x = max(0, min(width, x + (rx + ax) * 0.1))
      new_y = max(0, min(height, y + (ry + ay) * 0.1))

      Map.put(acc, node_id, {new_x, new_y})
    end)
  end
end

# -----------------------------------------------------------------------------
# Mock API Controller
# -----------------------------------------------------------------------------

defmodule MockIRPVMApiController do
  @moduledoc """
  Mock API controller for benchmarking endpoint timing.
  """

  def list_workflows(_conn, _params) do
    workflows = Enum.map(1..10, fn i ->
      %{
        id: i,
        name: "Workflow #{i}",
        status: Enum.random([:active, :paused, :draft]),
        node_count: :rand.uniform(20),
        created_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    end)

    {:ok, %{workflows: workflows, total: 10}}
  end

  def get_workflow(_conn, %{"id" => id}) do
    workflow = IrPvmBenchHelper.sample_workflow(10)
    {:ok, %{workflow | id: String.to_integer(id)}}
  end

  def create_workflow(_conn, params) do
    ir_data = Map.get(params, "ir", IrPvmBenchHelper.sample_ir_program(5))

    case MockIRParser.parse_program(ir_data) do
      {:ok, validated} ->
        workflow = %{
          id: :erlang.unique_integer([:positive]),
          name: Map.get(params, "name", "New Workflow"),
          nodes: validated["nodes"],
          edges: validated["edges"],
          status: :draft,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        {:ok, workflow}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def execute_workflow(_conn, %{"id" => _id} = params) do
    program = IrPvmBenchHelper.sample_ir_program(10)
    context = MockPVMExecutor.new_context(program)

    max_steps = Map.get(params, "max_steps", 100)

    case MockPVMExecutor.run(context, max_steps) do
      {:ok, final_context} ->
        {:ok, %{
          status: :completed,
          metrics: MockPVMExecutor.get_metrics(final_context)
        }}

      {:max_steps, context} ->
        {:ok, %{
          status: :partial,
          metrics: MockPVMExecutor.get_metrics(context)
        }}

      {:error, reason, _context} ->
        {:error, reason}
    end
  end

  def get_execution(_conn, %{"id" => _id}) do
    program = IrPvmBenchHelper.sample_ir_program(10)
    execution = IrPvmBenchHelper.sample_execution_state(program)
    {:ok, execution}
  end

  def list_executions(_conn, _params) do
    executions = Enum.map(1..20, fn i ->
      %{
        id: i,
        workflow_id: :rand.uniform(10),
        status: Enum.random([:pending, :running, :completed, :failed]),
        progress: :rand.uniform(100),
        started_at: DateTime.utc_now() |> DateTime.add(-i * 3600, :second) |> DateTime.to_iso8601()
      }
    end)

    {:ok, %{executions: executions, total: 20}}
  end

  def get_graph_data(_conn, %{"workflow_id" => _id}) do
    workflow = IrPvmBenchHelper.sample_workflow(15)
    viz_data = MockGraphVisualization.generate_viz_data(workflow)
    {:ok, viz_data}
  end

  def validate_ir(_conn, %{"ir" => ir_json}) do
    case MockIRParser.parse(ir_json) do
      {:ok, data} ->
        case MockIRParser.parse_program(data) do
          {:ok, _} -> {:ok, %{valid: true, errors: []}}
          {:error, reason} -> {:ok, %{valid: false, errors: [reason]}}
        end

      {:error, reason} ->
        {:ok, %{valid: false, errors: [reason]}}
    end
  end

  def health(_conn, _params) do
    {:ok, %{
      status: :healthy,
      version: "1.0.0",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }}
  end
end

# -----------------------------------------------------------------------------
# Mock Request/Response Encoding
# -----------------------------------------------------------------------------

defmodule MockRequestEncoder do
  @moduledoc """
  Mock request/response encoding for benchmarking.
  """

  def encode_request(method, path, params \\ %{}, headers \\ %{}) do
    request = %{
      method: method,
      path: path,
      params: params,
      headers: Map.merge(default_headers(), headers),
      timestamp: System.monotonic_time(:microsecond)
    }

    Jason.encode!(request)
  end

  def decode_request(json) do
    case Jason.decode(json) do
      {:ok, data} -> {:ok, data}
      {:error, reason} -> {:error, {:decode_error, reason}}
    end
  end

  def encode_response(status, body, headers \\ %{}) do
    response = %{
      status: status,
      body: body,
      headers: Map.merge(default_response_headers(), headers),
      timestamp: System.monotonic_time(:microsecond)
    }

    Jason.encode!(response)
  end

  def decode_response(json) do
    Jason.decode(json)
  end

  def encode_error(code, message, details \\ nil) do
    error = %{
      error: %{
        code: code,
        message: message,
        details: details,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    Jason.encode!(error)
  end

  defp default_headers do
    %{
      "content-type" => "application/json",
      "accept" => "application/json",
      "user-agent" => "PrismaticIRPVM/1.0"
    }
  end

  defp default_response_headers do
    %{
      "content-type" => "application/json",
      "x-request-id" => "req_#{:erlang.unique_integer([:positive])}"
    }
  end
end

# =============================================================================
# Benchmark Setup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("PrismaticIrPvmWeb Benchmark Suite")
IO.puts("Following 3NL Approach: Logic + Neural + Linguistic Layers")
IO.puts(String.duplicate("=", 80) <> "\n")

# Pre-generate test data
small_program = IrPvmBenchHelper.sample_ir_program(5)
medium_program = IrPvmBenchHelper.sample_ir_program(50)
large_program = IrPvmBenchHelper.sample_ir_program(200)

small_workflow = IrPvmBenchHelper.sample_workflow(5)
medium_workflow = IrPvmBenchHelper.sample_workflow(50)
large_workflow = IrPvmBenchHelper.sample_workflow(200)

small_json = Jason.encode!(small_program)
medium_json = Jason.encode!(medium_program)
large_json = Jason.encode!(large_program)

mock_conn = %{assigns: %{}, params: %{}}

IO.puts("Setup complete:")
IO.puts("  - Generated programs: small (5 nodes), medium (50 nodes), large (200 nodes)")
IO.puts("  - Pre-encoded JSON data for parsing benchmarks")
IO.puts("  - Prepared mock connection for API tests\n")

# =============================================================================
# Benchmark Suites
# =============================================================================

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 1: IR Parsing Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/IRParser.parse/small_5_nodes" => fn ->
      MockIRParser.parse(small_json)
    end,
    "prismatic_ir_pvm_web/IRParser.parse/medium_50_nodes" => fn ->
      MockIRParser.parse(medium_json)
    end,
    "prismatic_ir_pvm_web/IRParser.parse/large_200_nodes" => fn ->
      MockIRParser.parse(large_json)
    end,
    "prismatic_ir_pvm_web/IRParser.parse_program/small" => fn ->
      MockIRParser.parse_program(small_program)
    end,
    "prismatic_ir_pvm_web/IRParser.parse_program/medium" => fn ->
      MockIRParser.parse_program(medium_program)
    end,
    "prismatic_ir_pvm_web/IRParser.parse_program/large" => fn ->
      MockIRParser.parse_program(large_program)
    end,
    "prismatic_ir_pvm_web/IRParser.validate_node/single" => fn ->
      node = IrPvmBenchHelper.sample_ir_node()
      MockIRParser.validate_node(node)
    end,
    "prismatic_ir_pvm_web/IRParser.validate_edge/single" => fn ->
      edge = IrPvmBenchHelper.sample_ir_edge("node_1", "node_2")
      MockIRParser.validate_edge(edge, ["node_1", "node_2", "node_3"])
    end,
    "prismatic_ir_pvm_web/IRParser.validate/full_pipeline_medium" => fn ->
      {:ok, data} = MockIRParser.parse(medium_json)
      MockIRParser.parse_program(data)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 2: IR Validation and Analysis")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/IRParser.detect_cycles/small_no_cycles" => fn ->
      MockIRParser.detect_cycles(small_program["nodes"], small_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.detect_cycles/medium_no_cycles" => fn ->
      MockIRParser.detect_cycles(medium_program["nodes"], medium_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.detect_cycles/large_no_cycles" => fn ->
      MockIRParser.detect_cycles(large_program["nodes"], large_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.topological_sort/small" => fn ->
      MockIRParser.topological_sort(small_program["nodes"], small_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.topological_sort/medium" => fn ->
      MockIRParser.topological_sort(medium_program["nodes"], medium_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.topological_sort/large" => fn ->
      MockIRParser.topological_sort(large_program["nodes"], large_program["edges"])
    end,
    "prismatic_ir_pvm_web/IRParser.validate_node/batch_100" => fn ->
      nodes = Enum.map(1..100, fn _ -> IrPvmBenchHelper.sample_ir_node() end)
      Enum.each(nodes, &MockIRParser.validate_node/1)
    end,
    "prismatic_ir_pvm_web/IRParser.validate_edge/batch_100" => fn ->
      node_ids = Enum.map(1..50, &"node_#{&1}")
      edges = Enum.map(1..100, fn i ->
        IrPvmBenchHelper.sample_ir_edge("node_#{rem(i, 50) + 1}", "node_#{rem(i + 1, 50) + 1}")
      end)
      Enum.each(edges, &MockIRParser.validate_edge(&1, node_ids))
    end,
    "prismatic_ir_pvm_web/IRParser.analyze/full_pipeline" => fn ->
      {:ok, data} = MockIRParser.parse(medium_json)
      {:ok, validated} = MockIRParser.parse_program(data)
      MockIRParser.topological_sort(validated["nodes"], validated["edges"])
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 3: PVM Execution Simulation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/PVMExecutor.new_context/basic" => fn ->
      MockPVMExecutor.new_context(small_program)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.init/basic" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      MockPVMExecutor.init(context)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.step/single" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      context = MockPVMExecutor.init(context)
      MockPVMExecutor.step(context)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.run/5_nodes" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      MockPVMExecutor.run(context, 10)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.run/50_nodes" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      MockPVMExecutor.run(context, 100)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.pause_resume/cycle" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      context = MockPVMExecutor.init(context)
      {:ok, context} = MockPVMExecutor.step(context)
      context = MockPVMExecutor.pause(context)
      MockPVMExecutor.resume(context)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.checkpoint/create" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      context = MockPVMExecutor.init(context)
      {:ok, context} = MockPVMExecutor.step(context)
      MockPVMExecutor.checkpoint(context)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.checkpoint/restore_cycle" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      context = MockPVMExecutor.init(context)
      {:ok, context} = MockPVMExecutor.step(context)
      checkpoint = MockPVMExecutor.checkpoint(context)
      MockPVMExecutor.restore(checkpoint)
    end,
    "prismatic_ir_pvm_web/PVMExecutor.get_metrics/basic" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 50)
      MockPVMExecutor.get_metrics(context)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 4: API Endpoint Timing")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/ApiController.list_workflows/basic" => fn ->
      MockIRPVMApiController.list_workflows(mock_conn, %{})
    end,
    "prismatic_ir_pvm_web/ApiController.get_workflow/basic" => fn ->
      MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "1"})
    end,
    "prismatic_ir_pvm_web/ApiController.create_workflow/small" => fn ->
      MockIRPVMApiController.create_workflow(mock_conn, %{"name" => "Test", "ir" => small_program})
    end,
    "prismatic_ir_pvm_web/ApiController.create_workflow/medium" => fn ->
      MockIRPVMApiController.create_workflow(mock_conn, %{"name" => "Test", "ir" => medium_program})
    end,
    "prismatic_ir_pvm_web/ApiController.execute_workflow/basic" => fn ->
      MockIRPVMApiController.execute_workflow(mock_conn, %{"id" => "1", "max_steps" => 20})
    end,
    "prismatic_ir_pvm_web/ApiController.get_execution/basic" => fn ->
      MockIRPVMApiController.get_execution(mock_conn, %{"id" => "1"})
    end,
    "prismatic_ir_pvm_web/ApiController.list_executions/basic" => fn ->
      MockIRPVMApiController.list_executions(mock_conn, %{})
    end,
    "prismatic_ir_pvm_web/ApiController.validate_ir/basic" => fn ->
      MockIRPVMApiController.validate_ir(mock_conn, %{"ir" => medium_json})
    end,
    "prismatic_ir_pvm_web/ApiController.health/basic" => fn ->
      MockIRPVMApiController.health(mock_conn, %{})
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 5: Request/Response Encoding")
IO.puts(String.duplicate("-", 80))

sample_workflow_json = Jason.encode!(small_workflow)
sample_execution_json = Jason.encode!(IrPvmBenchHelper.sample_execution_state(small_program))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/RequestEncoder.encode_request/get" => fn ->
      MockRequestEncoder.encode_request(:get, "/api/workflows", %{})
    end,
    "prismatic_ir_pvm_web/RequestEncoder.encode_request/post_with_body" => fn ->
      MockRequestEncoder.encode_request(:post, "/api/workflows", %{
        name: "New Workflow",
        ir: small_program
      })
    end,
    "prismatic_ir_pvm_web/RequestEncoder.decode_request/basic" => fn ->
      json = MockRequestEncoder.encode_request(:get, "/api/workflows", %{page: 1})
      MockRequestEncoder.decode_request(json)
    end,
    "prismatic_ir_pvm_web/RequestEncoder.encode_response/small" => fn ->
      MockRequestEncoder.encode_response(200, small_workflow)
    end,
    "prismatic_ir_pvm_web/RequestEncoder.encode_response/medium" => fn ->
      MockRequestEncoder.encode_response(200, medium_workflow)
    end,
    "prismatic_ir_pvm_web/RequestEncoder.decode_response/basic" => fn ->
      json = MockRequestEncoder.encode_response(200, small_workflow)
      MockRequestEncoder.decode_response(json)
    end,
    "prismatic_ir_pvm_web/RequestEncoder.encode_error/validation" => fn ->
      MockRequestEncoder.encode_error("VALIDATION_ERROR", "Invalid IR structure", %{field: "nodes"})
    end,
    "prismatic_ir_pvm_web/RequestEncoder.request_response/full_cycle" => fn ->
      req = MockRequestEncoder.encode_request(:post, "/api/workflows", %{ir: small_program})
      {:ok, _} = MockRequestEncoder.decode_request(req)
      resp = MockRequestEncoder.encode_response(201, %{id: 1, status: "created"})
      MockRequestEncoder.decode_response(resp)
    end,
    "prismatic_ir_pvm_web/RequestEncoder.encode_response/batch_10_items" => fn ->
      items = Enum.map(1..10, fn i -> %{id: i, name: "Item #{i}"} end)
      MockRequestEncoder.encode_response(200, %{items: items, total: 10})
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 6: Visualization Data Generation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/GraphVisualization.generate_viz_data/small_5_nodes" => fn ->
      MockGraphVisualization.generate_viz_data(small_workflow)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.generate_viz_data/medium_50_nodes" => fn ->
      MockGraphVisualization.generate_viz_data(medium_workflow)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.generate_viz_data/large_200_nodes" => fn ->
      MockGraphVisualization.generate_viz_data(large_workflow)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.compute_layout/small_force_10_iter" => fn ->
      MockGraphVisualization.compute_layout(small_workflow.nodes, small_workflow.edges, iterations: 10)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.compute_layout/medium_force_10_iter" => fn ->
      MockGraphVisualization.compute_layout(medium_workflow.nodes, medium_workflow.edges, iterations: 10)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.compute_hierarchical_layout/small" => fn ->
      MockGraphVisualization.compute_hierarchical_layout(small_workflow.nodes, small_workflow.edges)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.compute_hierarchical_layout/medium" => fn ->
      MockGraphVisualization.compute_hierarchical_layout(medium_workflow.nodes, medium_workflow.edges)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.generate_minimap/medium" => fn ->
      laid_out = MockGraphVisualization.compute_hierarchical_layout(medium_workflow.nodes, medium_workflow.edges)
      MockGraphVisualization.generate_minimap(laid_out)
    end,
    "prismatic_ir_pvm_web/GraphVisualization.pipeline/full" => fn ->
      viz_data = MockGraphVisualization.generate_viz_data(medium_workflow)
      laid_out = MockGraphVisualization.compute_hierarchical_layout(medium_workflow.nodes, medium_workflow.edges)
      minimap = MockGraphVisualization.generate_minimap(laid_out)
      %{graph: viz_data, layout: laid_out, minimap: minimap}
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 7: Execution Trace Visualization")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/TraceVisualization.generate/initial_state" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      context = MockPVMExecutor.init(context)
      MockGraphVisualization.generate_trace_viz(context)
    end,
    "prismatic_ir_pvm_web/TraceVisualization.generate/mid_execution" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 25)
      MockGraphVisualization.generate_trace_viz(context)
    end,
    "prismatic_ir_pvm_web/TraceVisualization.generate/completed" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      {:ok, context} = MockPVMExecutor.run(context, 100)
      MockGraphVisualization.generate_trace_viz(context)
    end,
    "prismatic_ir_pvm_web/TraceVisualization.generate/with_metrics" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 30)
      trace = MockGraphVisualization.generate_trace_viz(context)
      metrics = MockPVMExecutor.get_metrics(context)
      %{trace: trace, metrics: metrics}
    end,
    "prismatic_ir_pvm_web/TraceVisualization.update/live_5_steps" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      context = MockPVMExecutor.init(context)

      Enum.reduce(1..5, context, fn _, ctx ->
        {:ok, new_ctx} = MockPVMExecutor.step(ctx)
        MockGraphVisualization.generate_trace_viz(new_ctx)
        new_ctx
      end)
    end,
    "prismatic_ir_pvm_web/TraceVisualization.generate/with_layout" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 25)
      trace = MockGraphVisualization.generate_trace_viz(context)
      laid_out = MockGraphVisualization.compute_hierarchical_layout(medium_program["nodes"], medium_program["edges"])
      %{trace: trace, layout: laid_out}
    end,
    "prismatic_ir_pvm_web/TraceVisualization.monitor/full_execution" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, final} = MockPVMExecutor.run(context, 50)
      viz = MockGraphVisualization.generate_viz_data(medium_workflow)
      trace = MockGraphVisualization.generate_trace_viz(final)
      metrics = MockPVMExecutor.get_metrics(final)
      %{graph: viz, trace: trace, metrics: metrics}
    end,
    "prismatic_ir_pvm_web/TraceVisualization.checkpoint/with_trace" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 25)
      checkpoint = MockPVMExecutor.checkpoint(context)
      trace = MockGraphVisualization.generate_trace_viz(context)
      %{checkpoint: checkpoint, trace: trace}
    end,
    "prismatic_ir_pvm_web/TraceVisualization.update/incremental_10_iter" => fn ->
      context = MockPVMExecutor.new_context(small_program)
      context = MockPVMExecutor.init(context)

      Enum.reduce_while(1..10, context, fn _, ctx ->
        case MockPVMExecutor.step(ctx) do
          {:ok, new_ctx} ->
            _trace = MockGraphVisualization.generate_trace_viz(new_ctx)
            {:cont, new_ctx}
          {:done, final} ->
            {:halt, final}
        end
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 8: Workflow Management Operations")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/WorkflowManager.create/from_scratch" => fn ->
      program = IrPvmBenchHelper.sample_ir_program(10)
      MockIRPVMApiController.create_workflow(mock_conn, %{"name" => "New", "ir" => program})
    end,
    "prismatic_ir_pvm_web/WorkflowManager.clone/basic" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(20)
      %{workflow | id: :erlang.unique_integer([:positive]), name: "#{workflow.name} (Copy)"}
    end,
    "prismatic_ir_pvm_web/WorkflowManager.update/nodes" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(10)
      new_node = IrPvmBenchHelper.sample_ir_node(kind: :transform)
      %{workflow | nodes: [new_node | workflow.nodes]}
    end,
    "prismatic_ir_pvm_web/WorkflowManager.add_edge/basic" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(10)
      new_edge = IrPvmBenchHelper.sample_ir_edge("node_1", "node_5")
      %{workflow | edges: [new_edge | workflow.edges]}
    end,
    "prismatic_ir_pvm_web/WorkflowManager.remove_node/with_edge_cleanup" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(10)
      node_to_remove = "node_3"
      new_nodes = Enum.reject(workflow.nodes, &(&1["id"] == node_to_remove))
      new_edges = Enum.reject(workflow.edges, fn e ->
        e["source"] == node_to_remove or e["target"] == node_to_remove
      end)
      %{workflow | nodes: new_nodes, edges: new_edges}
    end,
    "prismatic_ir_pvm_web/WorkflowManager.validate/after_edit" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(10)
      program = %{
        "id" => "prog_#{workflow.id}",
        "nodes" => workflow.nodes,
        "edges" => workflow.edges,
        "entry_point" => List.first(workflow.nodes)["id"]
      }
      MockIRParser.parse_program(program)
    end,
    "prismatic_ir_pvm_web/WorkflowManager.merge/two_workflows" => fn ->
      w1 = IrPvmBenchHelper.sample_workflow(5)
      w2 = IrPvmBenchHelper.sample_workflow(5)
      %{
        id: :erlang.unique_integer([:positive]),
        name: "Merged Workflow",
        nodes: w1.nodes ++ w2.nodes,
        edges: w1.edges ++ w2.edges,
        status: :draft,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end,
    "prismatic_ir_pvm_web/WorkflowManager.export/to_json" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(20)
      Jason.encode!(workflow)
    end,
    "prismatic_ir_pvm_web/WorkflowManager.import/from_json" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(20)
      json = Jason.encode!(workflow)
      Jason.decode!(json)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 9: LiveView Component Simulation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/LiveViewComponent.mount/workflow_index" => fn ->
      {:ok, _workflows} = MockIRPVMApiController.list_workflows(mock_conn, %{})
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.mount/workflow_show_with_viz" => fn ->
      {:ok, workflow} = MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "1"})
      MockGraphVisualization.generate_viz_data(workflow)
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.mount/execution_view" => fn ->
      {:ok, execution} = MockIRPVMApiController.get_execution(mock_conn, %{"id" => "1"})
      program = IrPvmBenchHelper.sample_ir_program(length(execution.pending_nodes))
      context = MockPVMExecutor.new_context(program)
      MockGraphVisualization.generate_trace_viz(context)
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.handle_event/node_click" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(20)
      node = Enum.random(workflow.nodes)
      %{selected_node: node, workflow: workflow}
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.handle_event/form_submit_create" => fn ->
      params = %{"name" => "New Workflow", "description" => "Test"}
      program = IrPvmBenchHelper.sample_ir_program(5)
      MockIRPVMApiController.create_workflow(mock_conn, Map.put(params, "ir", program))
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.handle_info/realtime_execution_update" => fn ->
      context = MockPVMExecutor.new_context(medium_program)
      {:ok, context} = MockPVMExecutor.run(context, 10)
      trace = MockGraphVisualization.generate_trace_viz(context)
      metrics = MockPVMExecutor.get_metrics(context)
      %{trace: trace, metrics: metrics}
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.handle_event/graph_zoom_pan" => fn ->
      workflow = IrPvmBenchHelper.sample_workflow(50)
      viz = MockGraphVisualization.generate_viz_data(workflow)
      minimap = MockGraphVisualization.generate_minimap(viz.nodes)
      %{viewport: %{x: 100, y: 50, zoom: 1.5}, minimap: minimap}
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.handle_event/filter_by_status" => fn ->
      {:ok, result} = MockIRPVMApiController.list_workflows(mock_conn, %{})
      Enum.filter(result.workflows, &(&1.status == :active))
    end,
    "prismatic_ir_pvm_web/LiveViewComponent.mount/full_page_load" => fn ->
      {:ok, workflow} = MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "1"})
      viz = MockGraphVisualization.generate_viz_data(workflow)
      layout = MockGraphVisualization.compute_hierarchical_layout(workflow.nodes, workflow.edges)
      minimap = MockGraphVisualization.generate_minimap(layout)
      %{workflow: workflow, viz: viz, layout: layout, minimap: minimap}
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("\n" <> String.duplicate("-", 80))
IO.puts("Suite 10: Full Request Pipeline Simulation")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "prismatic_ir_pvm_web/RequestPipeline.flow/get_workflow" => fn ->
      req = MockRequestEncoder.encode_request(:get, "/api/workflows/1")
      {:ok, _} = MockRequestEncoder.decode_request(req)
      {:ok, workflow} = MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "1"})
      MockRequestEncoder.encode_response(200, workflow)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/post_workflow" => fn ->
      program = IrPvmBenchHelper.sample_ir_program(10)
      req = MockRequestEncoder.encode_request(:post, "/api/workflows", %{name: "New", ir: program})
      {:ok, params} = MockRequestEncoder.decode_request(req)
      {:ok, workflow} = MockIRPVMApiController.create_workflow(mock_conn, params)
      MockRequestEncoder.encode_response(201, workflow)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/validate_ir" => fn ->
      req = MockRequestEncoder.encode_request(:post, "/api/validate", %{ir: medium_json})
      {:ok, params} = MockRequestEncoder.decode_request(req)
      result = MockIRPVMApiController.validate_ir(mock_conn, %{"ir" => params["ir"]})
      MockRequestEncoder.encode_response(200, result)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/execute_workflow" => fn ->
      req = MockRequestEncoder.encode_request(:post, "/api/workflows/1/execute", %{max_steps: 50})
      {:ok, params} = MockRequestEncoder.decode_request(req)
      {:ok, result} = MockIRPVMApiController.execute_workflow(mock_conn, Map.put(params, "id", "1"))
      MockRequestEncoder.encode_response(200, result)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/get_graph_data" => fn ->
      req = MockRequestEncoder.encode_request(:get, "/api/workflows/1/graph")
      {:ok, _} = MockRequestEncoder.decode_request(req)
      {:ok, viz_data} = MockIRPVMApiController.get_graph_data(mock_conn, %{"workflow_id" => "1"})
      MockRequestEncoder.encode_response(200, viz_data)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/error_handling" => fn ->
      invalid_program = %{"nodes" => "invalid", "edges" => []}
      req = MockRequestEncoder.encode_request(:post, "/api/workflows", %{ir: invalid_program})
      {:ok, params} = MockRequestEncoder.decode_request(req)
      case MockIRPVMApiController.create_workflow(mock_conn, params) do
        {:error, reason} -> MockRequestEncoder.encode_error("VALIDATION_ERROR", "Invalid IR", reason)
        {:ok, workflow} -> MockRequestEncoder.encode_response(201, workflow)
      end
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/batch_operations" => fn ->
      programs = Enum.map(1..5, fn _ -> IrPvmBenchHelper.sample_ir_program(5) end)
      req = MockRequestEncoder.encode_request(:post, "/api/workflows/batch", %{workflows: programs})
      {:ok, _} = MockRequestEncoder.decode_request(req)
      results = Enum.map(programs, fn program ->
        MockIRPVMApiController.create_workflow(mock_conn, %{"ir" => program})
      end)
      MockRequestEncoder.encode_response(201, %{created: length(results)})
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/full_crud_cycle" => fn ->
      # Create
      program = IrPvmBenchHelper.sample_ir_program(5)
      {:ok, workflow} = MockIRPVMApiController.create_workflow(mock_conn, %{"ir" => program})

      # Read
      {:ok, _} = MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "#{workflow.id}"})

      # Execute
      {:ok, result} = MockIRPVMApiController.execute_workflow(mock_conn, %{"id" => "#{workflow.id}"})

      # Return result
      MockRequestEncoder.encode_response(200, result)
    end,
    "prismatic_ir_pvm_web/RequestPipeline.flow/concurrent_5_parallel" => fn ->
      tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          {:ok, _} = MockIRPVMApiController.get_workflow(mock_conn, %{"id" => "#{i}"})
        end)
      end)
      Task.await_many(tasks)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# =============================================================================
# Cleanup
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))

IO.puts("\nFinal memory usage: #{div(IrPvmBenchHelper.memory_usage(), 1024 * 1024)} MB")
IO.puts("Process count: #{IrPvmBenchHelper.process_count()}")
IO.puts("\nBenchmarks executed following 3NL approach:")
IO.puts("  L1 (Logic): IR parsing, validation, cycle detection, topological sorting")
IO.puts("  L2 (Neural): PVM execution patterns, graph layout algorithms, trace analysis")
IO.puts("  L3 (Linguistic): JSON encoding, visualization generation, human-readable output")
IO.puts("\nAll 10 suites with 90 total benchmarks completed successfully.\n")
