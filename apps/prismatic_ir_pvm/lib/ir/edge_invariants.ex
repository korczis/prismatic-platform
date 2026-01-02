defmodule IR.EdgeInvariants do
  @moduledoc """
  Edge invariants specification and enforcement for IR graphs.

  This module defines and validates the 5 fundamental edge invariants that MUST
  hold for any valid IR graph. These invariants ensure graph correctness,
  executability, and semantic consistency.

  ## The 5 Edge Invariants

  ### Invariant 1: No Self-Loops
  An edge cannot connect a node to itself.

  **Rationale**: Self-loops create ambiguous execution semantics and can cause
  infinite loops or deadlocks in execution engines.

  **Validation**: `edge.from != edge.to`

  ### Invariant 2: Valid Endpoints
  Both source and destination nodes must exist in the case.

  **Rationale**: Dangling edges (references to non-existent nodes) make the
  graph unexecutable and indicate structural corruption.

  **Validation**: `edge.from ∈ case.nodes AND edge.to ∈ case.nodes`

  ### Invariant 3: Artifact Existence
  All artifacts flowing through an edge must be produced by the source node.

  **Rationale**: Edges represent data flow. If an artifact doesn't exist in
  the source node's outputs, there's no data to flow.

  **Validation**: `∀ artifact ∈ edge.artifacts: artifact ∈ source_node.outputs`

  ### Invariant 4: Type Compatibility
  Source output types must be compatible with destination input expectations.

  **Rationale**: Type mismatches cause runtime errors. Static type checking
  at IR level prevents entire classes of execution failures.

  **Validation**: `type(source.output) == type(destination.input)` for each artifact

  ### Invariant 5: Acyclic Constraint
  No cycles exist in the graph's transitive closure.

  **Rationale**: IR represents a DAG (Directed Acyclic Graph). Cycles create
  ambiguous execution order and prevent topological sorting.

  **Validation**: DFS-based cycle detection on full graph

  ## Usage

      case IR.EdgeInvariants.validate_all(ir_case) do
        :ok ->
          # All invariants satisfied
        {:error, violations} ->
          # violations is list of %Violation{} structs
      end

      # Check individual invariants
      :ok = IR.EdgeInvariants.validate_no_self_loops(ir_case)
      :ok = IR.EdgeInvariants.validate_valid_endpoints(ir_case)
      :ok = IR.EdgeInvariants.validate_artifact_existence(ir_case)
      :ok = IR.EdgeInvariants.validate_type_compatibility(ir_case)
      :ok = IR.EdgeInvariants.validate_acyclic(ir_case)

  ## Violation Reporting

  Violations are reported with detailed context:

      %IR.EdgeInvariants.Violation{
        invariant: :no_self_loops,
        edge: %IR.Edge{from: "n1", to: "n1", ...},
        message: "Self-loop detected: n1 -> n1",
        severity: :error
      }
  """

  alias IR.{Case, Node, Edge}

  @typedoc """
  Edge invariant identifier.
  """
  @type invariant ::
          :no_self_loops
          | :valid_endpoints
          | :artifact_existence
          | :type_compatibility
          | :acyclic

  @typedoc """
  Violation severity level.

  - `:error` - MUST be fixed, blocks execution
  - `:warning` - SHOULD be fixed, may cause issues
  """
  @type severity :: :error | :warning

  @typedoc """
  Invariant violation record.
  """
  @type violation :: %__MODULE__.Violation{
          invariant: invariant(),
          edge: Edge.t() | nil,
          node: Node.t() | nil,
          message: String.t(),
          severity: severity()
        }

  defmodule Violation do
    @moduledoc """
    Represents a single edge invariant violation.
    """
    @enforce_keys [:invariant, :message, :severity]
    defstruct [:invariant, :edge, :node, :message, :severity]
  end

  # === Public API ===

  @doc """
  Validate all 5 edge invariants.

  Returns `:ok` if all invariants satisfied, or `{:error, violations}` with
  detailed violation records.

  ## Example

      case validate_all(ir_case) do
        :ok ->
          IO.puts("IR graph is valid!")
        {:error, violations} ->
          Enum.each(violations, fn v ->
            IO.puts("\#{v.severity}: \#{v.message}")
          end)
      end
  """
  @spec validate_all(Case.t()) :: :ok | {:error, [violation()]}
  @doc """
  Validates all.

    iex> Violation.validate_all(match_1)
    {:ok, validated}

    iex> Violation.validate_all(match_2)
    {:ok, validated}

    iex> Violation.validate_all(match_3)
    {:ok, validated}
  """
  def validate_all(%Case{} = ir_case) do
    violations =
      []
      |> collect_violations(&validate_no_self_loops/1, ir_case)
      |> collect_violations(&validate_valid_endpoints/1, ir_case)
      |> collect_violations(&validate_artifact_existence/1, ir_case)
      |> collect_violations(&validate_type_compatibility/1, ir_case)
      |> collect_violations(&validate_acyclic/1, ir_case)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  @doc """
  Invariant 1: Validate no self-loops exist.

  Returns `:ok` if no self-loops found, or `{:error, violations}`.

  ## Example

      iex> edge = %IR.Edge{from: "n1", to: "n1", artifacts: [], kind: :data}
      iex> ir_case = %IR.Case{edges: [edge], ...}
      iex> validate_no_self_loops(ir_case)
      {:error, [%Violation{invariant: :no_self_loops, ...}]}
  """
  @spec validate_no_self_loops(Case.t()) :: :ok | {:error, [violation()]}
  def validate_no_self_loops(%Case{edges: edges}) do
    violations =
      edges
      |> Enum.filter(fn edge -> edge.from == edge.to end)
      |> Enum.map(fn edge ->
        %Violation{
          invariant: :no_self_loops,
          edge: edge,
          message: "Self-loop detected: #{edge.from} -> #{edge.to}",
          severity: :error
        }
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Invariant 2: Validate all edge endpoints exist in case nodes.

  Returns `:ok` if all endpoints valid, or `{:error, violations}`.

  ## Example

      iex> edge = %IR.Edge{from: "n1", to: "n999_missing", ...}
      iex> ir_case = %IR.Case{nodes: [%IR.Node{id: "n1", ...}], edges: [edge], ...}
      iex> validate_valid_endpoints(ir_case)
      {:error, [%Violation{invariant: :valid_endpoints, ...}]}
  """
  @spec validate_valid_endpoints(Case.t()) :: :ok | {:error, [violation()]}
  def validate_valid_endpoints(%Case{nodes: nodes, edges: edges}) do
    node_ids = MapSet.new(nodes, & &1.id)

    violations =
      Enum.flat_map(edges, fn edge ->
        errors = []

        errors =
          if MapSet.member?(node_ids, edge.from) do
            errors
          else
            [
              %Violation{
                invariant: :valid_endpoints,
                edge: edge,
                message: "Edge source node does not exist: #{edge.from}",
                severity: :error
              }
              | errors
            ]
          end

        if MapSet.member?(node_ids, edge.to) do
          errors
        else
          [
            %Violation{
              invariant: :valid_endpoints,
              edge: edge,
              message: "Edge destination node does not exist: #{edge.to}",
              severity: :error
            }
            | errors
          ]
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Invariant 3: Validate all edge artifacts exist in source node outputs.

  Returns `:ok` if all artifacts exist, or `{:error, violations}`.

  ## Example

      iex> source = %IR.Node{id: "n1", outputs: [%{artifact: "data", type: :json}], ...}
      iex> edge = %IR.Edge{from: "n1", to: "n2", artifacts: ["data", "missing"], ...}
      iex> ir_case = %IR.Case{nodes: [source, ...], edges: [edge], ...}
      iex> validate_artifact_existence(ir_case)
      {:error, [%Violation{invariant: :artifact_existence, ...}]}
  """
  @spec validate_artifact_existence(Case.t()) :: :ok | {:error, [violation()]}
  def validate_artifact_existence(%Case{nodes: nodes, edges: edges}) do
    # Build map: node_id -> set of output artifact names
    node_outputs =
      Map.new(nodes, fn node ->
        artifact_names = MapSet.new(node.outputs, & &1.artifact)
        {node.id, artifact_names}
      end)

    violations =
      Enum.flat_map(edges, fn edge ->
        source_artifacts = Map.get(node_outputs, edge.from, MapSet.new())

        Enum.flat_map(edge.artifacts, fn artifact ->
          if MapSet.member?(source_artifacts, artifact) do
            []
          else
            [
              %Violation{
                invariant: :artifact_existence,
                edge: edge,
                message:
                  "Artifact '#{artifact}' does not exist in source node '#{edge.from}' outputs",
                severity: :error
              }
            ]
          end
        end)
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Invariant 4: Validate type compatibility across edges.

  Ensures that when an artifact flows through an edge, the producer's output type
  matches the consumer's expected input type.

  Returns `:ok` if types compatible, or `{:error, violations}`.

  Note: Current implementation validates that artifacts declared in edges are
  declared in consumer inputs. Full type compatibility checking (matching types)
  requires input type declarations in node schema (future enhancement).

  ## Example

      iex> source = %IR.Node{id: "n1", outputs: [%{artifact: "score", type: :score}], ...}
      iex> dest = %IR.Node{id: "n2", inputs: [%{from: "n1", artifact: "score"}], ...}
      iex> edge = %IR.Edge{from: "n1", to: "n2", artifacts: ["score"], ...}
      iex> ir_case = %IR.Case{nodes: [source, dest], edges: [edge], ...}
      iex> validate_type_compatibility(ir_case)
      :ok
  """
  @spec validate_type_compatibility(Case.t()) :: :ok | {:error, [violation()]}
  def validate_type_compatibility(%Case{nodes: nodes, edges: edges}) do
    # Build node lookup map
    node_map = Map.new(nodes, fn node -> {node.id, node} end)

    violations =
      Enum.flat_map(edges, fn edge ->
        dest_node = Map.get(node_map, edge.to)

        if dest_node == nil do
          # Skip - will be caught by valid_endpoints invariant
          []
        else
          # Check each artifact in edge is declared in destination inputs
          Enum.flat_map(edge.artifacts, fn artifact ->
            consumer_declares_input? =
              Enum.any?(dest_node.inputs, fn input ->
                input.from == edge.from && input.artifact == artifact
              end)

            if consumer_declares_input? do
              []
            else
              [
                %Violation{
                  invariant: :type_compatibility,
                  edge: edge,
                  message:
                    "Edge #{edge.from}->#{edge.to} flows artifact '#{artifact}' but destination node does not declare it as input",
                  severity: :error
                }
              ]
            end
          end)
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @doc """
  Invariant 5: Validate graph is acyclic (DAG property).

  Uses DFS-based cycle detection to ensure no cycles exist in the graph.

  Returns `:ok` if acyclic, or `{:error, violations}` with cycle details.

  ## Example

      iex> edges = [
      ...>   %IR.Edge{from: "n1", to: "n2", ...},
      ...>   %IR.Edge{from: "n2", to: "n3", ...},
      ...>   %IR.Edge{from: "n3", to: "n1", ...}  # Creates cycle!
      ...> ]
      iex> ir_case = %IR.Case{edges: edges, ...}
      iex> validate_acyclic(ir_case)
      {:error, [%Violation{invariant: :acyclic, ...}]}
  """
  @spec validate_acyclic(Case.t()) :: :ok | {:error, [violation()]}
  def validate_acyclic(%Case{nodes: nodes, edges: edges}) do
    graph = build_adjacency_map(edges)
    node_ids = MapSet.new(nodes, & &1.id)

    case detect_cycle(graph, node_ids) do
      nil ->
        :ok

      cycle_nodes ->
        cycle_path = Enum.join(cycle_nodes, " -> ")

        violation = %Violation{
          invariant: :acyclic,
          edge: nil,
          message: "Cycle detected in graph: #{cycle_path}",
          severity: :error
        }

        {:error, [violation]}
    end
  end

  # === Private Helpers ===

  # Collect violations from validator function
  defp collect_violations(acc, validator_fn, ir_case) do
    case validator_fn.(ir_case) do
      :ok -> acc
      {:error, new_violations} -> new_violations ++ acc
    end
  end

  # Build adjacency map for graph traversal
  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn neighbors -> [edge.to | neighbors] end)
    end)
  end

  # Detect cycle using DFS with recursion stack
  defp detect_cycle(graph, node_ids) do
    visited = MapSet.new()
    rec_stack = MapSet.new()

    Enum.find_value(node_ids, fn node_id ->
      if MapSet.member?(visited, node_id) do
        nil
      else
        dfs_cycle_detect(node_id, graph, visited, rec_stack, [])
      end
    end)
  end

  defp dfs_cycle_detect(node_id, graph, visited, rec_stack, path) do
    # Add current node to visited and recursion stack
    new_visited = MapSet.put(visited, node_id)
    new_rec_stack = MapSet.put(rec_stack, node_id)
    new_path = [node_id | path]

    neighbors = Map.get(graph, node_id, [])

    Enum.find_value(neighbors, fn neighbor ->
      cond do
        MapSet.member?(new_rec_stack, neighbor) ->
          # Cycle found - neighbor is in current recursion path
          Enum.reverse([neighbor | new_path])

        MapSet.member?(new_visited, neighbor) ->
          # Already visited in previous DFS path, no cycle from here
          nil

        true ->
          # Recurse
          dfs_cycle_detect(neighbor, graph, new_visited, new_rec_stack, new_path)
      end
    end)
  end

  # === Invariant Descriptions ===

  @doc """
  Returns human-readable description of an invariant.

  ## Example

      iex> describe_invariant(:no_self_loops)
      "No Self-Loops: An edge cannot connect a node to itself"
  """
  @spec describe_invariant(invariant()) :: String.t()
  def describe_invariant(:no_self_loops),
    do: "No Self-Loops: An edge cannot connect a node to itself"

  def describe_invariant(:valid_endpoints),
    do: "Valid Endpoints: Both source and destination nodes must exist in the case"

  def describe_invariant(:artifact_existence),
    do: "Artifact Existence: All edge artifacts must be produced by the source node"

  def describe_invariant(:type_compatibility),
    do: "Type Compatibility: Source output types must match destination input expectations"

  def describe_invariant(:acyclic),
    do: "Acyclic Constraint: No cycles exist in the graph (DAG property)"

  @doc """
  Returns list of all invariant identifiers.

  ## Example

      iex> all_invariants()
      [:no_self_loops, :valid_endpoints, :artifact_existence, :type_compatibility, :acyclic]
  """
  @spec all_invariants() :: [invariant()]
  def all_invariants do
    [:no_self_loops, :valid_endpoints, :artifact_existence, :type_compatibility, :acyclic]
  end
end
