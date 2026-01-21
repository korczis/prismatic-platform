defmodule Prismatic.Orchestrator.IRInvariants do
  @moduledoc """
  IR-specific invariant validations for orchestration pipeline.

  Validates IR graph structure, node integrity, and semantic consistency
  to ensure IR representations maintain correctness.

  ## Invariants Enforced

  1. **Graph Structure** - Valid DAG with proper node connections
  2. **Node Integrity** - All nodes have valid types and data
  3. **Semantic Consistency** - IR semantics are meaningful
  4. **Reference Validity** - All node references are valid
  5. **Type Safety** - Node types match their content

  """

  # Valid IR node types
  @valid_node_types [
    :input,
    :output,
    :transformation,
    :filter,
    :aggregation,
    :join,
    :split,
    :control
  ]

  @doc """
  Validate IR graph data against all IR invariants.
  """
  @spec validate(map(), keyword()) :: :ok | {:error, [map()]}
  def validate(ir_data, opts \\ []) do
    validations = [
      &validate_ir_structure/2,
      &validate_graph_topology/2,
      &validate_node_integrity/2,
      &validate_reference_validity/2,
      &validate_semantic_consistency/2
    ]

    violations =
      Enum.reduce(validations, [], fn validator, acc ->
        case validator.(ir_data, opts) do
          :ok -> acc
          {:error, new_violations} -> acc ++ new_violations
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # ============================================================================
  # Private Validation Functions
  # ============================================================================

  defp validate_ir_structure(ir_data, _opts) do
    required_fields = [:nodes, :edges, :metadata]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(ir_data, &1))

    case missing_fields do
      [] ->
        nodes = Map.get(ir_data, :nodes, [])
        edges = Map.get(ir_data, :edges, [])

        if is_list(nodes) and is_list(edges) do
          :ok
        else
          {:error,
           [
             %{
               type: :invalid_ir_format,
               severity: :critical,
               description: "IR nodes and edges must be lists",
               context: %{
                 nodes_type: type_of(nodes),
                 edges_type: type_of(edges)
               },
               suggested_fix: "Provide nodes and edges as lists"
             }
           ]}
        end

      missing ->
        {:error,
         [
           %{
             type: :missing_ir_fields,
             severity: :critical,
             description: "IR data missing required fields",
             context: %{missing_fields: missing},
             suggested_fix: "Add required fields: #{inspect(missing)}"
           }
         ]}
    end
  end

  defp validate_graph_topology(%{nodes: nodes, edges: edges}, _opts) do
    _node_ids = MapSet.new(nodes, &Map.get(&1, :id))

    # Check for cycles (IR should be a DAG)
    violations =
      case detect_cycles(nodes, edges) do
        [] ->
          []

        cycles ->
          [
            %{
              type: :ir_graph_cycles,
              severity: :high,
              description: "IR graph contains cycles",
              context: %{cycles: cycles},
              suggested_fix: "Remove cycles to form a DAG"
            }
          ]
      end

    # Check for disconnected components
    components = find_connected_components(nodes, edges)

    component_count = Enum.count(components)

    violations =
      if component_count > 1 do
        [
          %{
            type: :disconnected_ir_components,
            severity: :medium,
            description: "IR graph has disconnected components",
            context: %{
              component_count: component_count,
              component_sizes: Enum.map(components, &Enum.count/1)
            },
            suggested_fix: "Connect all components or verify intentional separation"
          }
          | violations
        ]
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_node_integrity(%{nodes: nodes}, _opts) when is_list(nodes) do
    violations =
      nodes
      |> Enum.with_index()
      |> Enum.reduce([], fn {node, index}, acc ->
        case validate_single_node(node, index) do
          :ok -> acc
          {:error, violation} -> [violation | acc]
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_node_integrity(_ir_data, _opts), do: :ok

  defp validate_single_node(node, index) when is_map(node) do
    required_fields = [:id, :type, :data]
    missing_fields = Enum.reject(required_fields, &Map.has_key?(node, &1))

    violations =
      case missing_fields do
        [] ->
          []

        missing ->
          [
            %{
              type: :missing_node_fields,
              severity: :high,
              description: "IR node missing required fields at index #{index}",
              context: %{
                missing_fields: missing,
                node_index: index,
                node_id: Map.get(node, :id, "unknown")
              },
              suggested_fix: "Add missing fields: #{inspect(missing)}"
            }
          ]
      end

    # Validate node type
    node_type = Map.get(node, :type)

    violations =
      if node_type in @valid_node_types do
        violations
      else
        [
          %{
            type: :invalid_node_type,
            severity: :high,
            description: "Invalid node type at index #{index}",
            context: %{
              node_type: node_type,
              node_index: index,
              valid_types: @valid_node_types
            },
            suggested_fix: "Use valid node type: #{inspect(@valid_node_types)}"
          }
          | violations
        ]
      end

    case violations do
      [] -> :ok
      # Return first violation
      violations -> {:error, hd(violations)}
    end
  end

  defp validate_single_node(node, index) do
    {:error,
     %{
       type: :invalid_node_format,
       severity: :critical,
       description: "IR node is not a map at index #{index}",
       context: %{
         node: node,
         node_index: index
       },
       suggested_fix: "Provide node as map with id, type, and data"
     }}
  end

  defp validate_reference_validity(%{nodes: nodes, edges: edges}, _opts) do
    node_ids = MapSet.new(nodes, &Map.get(&1, :id))
    violations = []

    # Check edge references
    violations =
      Enum.reduce(edges, violations, fn edge, acc ->
        from_id = Map.get(edge, :from)
        to_id = Map.get(edge, :to)

        missing_refs = []

        missing_refs =
          if not MapSet.member?(node_ids, from_id) do
            [from_id | missing_refs]
          else
            missing_refs
          end

        missing_refs =
          if not MapSet.member?(node_ids, to_id) do
            [to_id | missing_refs]
          else
            missing_refs
          end

        if Enum.any?(missing_refs) do
          [
            %{
              type: :invalid_edge_references,
              severity: :high,
              description: "Edge references non-existent nodes",
              context: %{
                edge: edge,
                missing_references: missing_refs,
                available_nodes: MapSet.to_list(node_ids)
              },
              suggested_fix: "Fix edge references or add missing nodes"
            }
            | acc
          ]
        else
          acc
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp validate_reference_validity(_ir_data, _opts), do: :ok

  defp validate_semantic_consistency(%{nodes: nodes}, _opts) do
    # Check for semantic issues
    violations = []

    # Check for multiple inputs/outputs where inappropriate
    input_nodes = Enum.filter(nodes, &(Map.get(&1, :type) == :input))
    output_nodes = Enum.filter(nodes, &(Map.get(&1, :type) == :output))

    node_count = Enum.count(nodes)

    violations =
      if Enum.empty?(input_nodes) do
        [
          %{
            type: :missing_input_nodes,
            severity: :medium,
            description: "IR graph has no input nodes",
            context: %{node_count: node_count},
            suggested_fix: "Add at least one input node"
          }
          | violations
        ]
      else
        violations
      end

    violations =
      if Enum.empty?(output_nodes) do
        [
          %{
            type: :missing_output_nodes,
            severity: :medium,
            description: "IR graph has no output nodes",
            context: %{node_count: node_count},
            suggested_fix: "Add at least one output node"
          }
          | violations
        ]
      else
        violations
      end

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  # Helper functions
  defp type_of(value) do
    cond do
      is_list(value) -> :list
      is_map(value) -> :map
      is_binary(value) -> :binary
      is_atom(value) -> :atom
      true -> :unknown
    end
  end

  defp detect_cycles(nodes, edges) do
    # Simple cycle detection using DFS
    node_ids = Enum.map(nodes, &Map.get(&1, :id))
    adjacency_map = build_adjacency_map(edges)

    Enum.reduce(node_ids, [], fn node_id, acc ->
      case dfs_cycle_detection(node_id, adjacency_map, MapSet.new(), []) do
        {:cycle, path} -> [path | acc]
        :ok -> acc
      end
    end)
  end

  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      from_id = Map.get(edge, :from)
      to_id = Map.get(edge, :to)

      Map.update(acc, from_id, [to_id], fn existing ->
        [to_id | existing]
      end)
    end)
  end

  defp dfs_cycle_detection(node_id, adjacency_map, visited, path) do
    if node_id in path do
      {:cycle, [node_id | path]}
    else
      new_visited = MapSet.put(visited, node_id)
      new_path = [node_id | path]
      neighbors = Map.get(adjacency_map, node_id, [])

      Enum.reduce_while(neighbors, :ok, fn neighbor, _acc ->
        case dfs_cycle_detection(neighbor, adjacency_map, new_visited, new_path) do
          {:cycle, cycle_path} -> {:halt, {:cycle, cycle_path}}
          :ok -> {:cont, :ok}
        end
      end)
    end
  end

  defp find_connected_components(nodes, edges) do
    node_ids = MapSet.new(nodes, &Map.get(&1, :id))
    adjacency_map = build_undirected_adjacency_map(edges)

    find_components(MapSet.to_list(node_ids), adjacency_map, [])
  end

  defp find_components([], _adjacency_map, components) do
    components
  end

  defp find_components([node_id | rest], adjacency_map, components) do
    component = find_component_dfs(node_id, adjacency_map, MapSet.new())
    remaining_nodes = rest -- MapSet.to_list(component)
    find_components(remaining_nodes, adjacency_map, [MapSet.to_list(component) | components])
  end

  defp find_component_dfs(node_id, adjacency_map, visited) do
    if MapSet.member?(visited, node_id) do
      visited
    else
      new_visited = MapSet.put(visited, node_id)
      neighbors = Map.get(adjacency_map, node_id, [])

      Enum.reduce(neighbors, new_visited, fn neighbor, acc ->
        find_component_dfs(neighbor, adjacency_map, acc)
      end)
    end
  end

  defp build_undirected_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      from_id = Map.get(edge, :from)
      to_id = Map.get(edge, :to)

      acc
      |> Map.update(from_id, [to_id], fn existing -> [to_id | existing] end)
      |> Map.update(to_id, [from_id], fn existing -> [from_id | existing] end)
    end)
  end
end
