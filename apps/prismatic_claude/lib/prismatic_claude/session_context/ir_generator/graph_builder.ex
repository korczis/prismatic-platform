defmodule PrismaticClaude.SessionContext.IRGenerator.GraphBuilder do
  @moduledoc """
  Build IR graph (nodes and edges) from parsed session context.

  Converts session context sections into IR.Node and IR.Edge structures,
  creating a directed acyclic graph (DAG) that represents the session's
  execution flow, dependencies, and impacts.

  ## Process

  1. **Parse session data** - Extract structured sections from markdown
  2. **Create nodes** - Map session events to IR nodes
  3. **Create edges** - Infer relationships and dependencies
  4. **Topological ordering** - Order nodes based on dependencies
  5. **Validate graph** - Ensure DAG properties (acyclic, connected)

  ## Node Creation

  Each session event becomes an IR.Node:

  - Session metadata → `session_start` node
  - Objectives → `objective` nodes
  - Actions → `action` nodes
  - Decisions → `decision` nodes
  - File changes → `file_change` nodes
  - Tickets → `ticket_create`/`ticket_complete` nodes
  - Quality checks → `quality_check` nodes
  - Git operations → `git_commit`/`git_push` nodes

  ## Edge Creation

  Edges are inferred from:

  - Temporal order → `:sequence` edges
  - File dependencies → `:dependency` edges
  - Decision impacts → `:impact` edges
  - Validation flows → `:validates` edges

  ## Examples

      # Build graph from session sections
      iex> sections = %{
      ...>   "objective" => "Implement feature X",
      ...>   "actions" => ["Created foo.ex", "Added tests"],
      ...>   "files" => ["apps/foo/lib/foo.ex"],
      ...>   "quality_checks" => ["mix compile", "mix test"]
      ...> }
      iex> {:ok, nodes, edges} = GraphBuilder.build(sections)
      iex> length(nodes)
      6
      iex> length(edges)
      5
  """

  alias PrismaticClaude.SessionContext.IRGenerator.{EdgeTypes, NodeTypes}

  require Logger

  @type session_sections :: %{
          optional(String.t()) => String.t() | [String.t()] | map()
        }

  @type build_result :: {:ok, [IR.Node.t()], [IR.Edge.t()]} | {:error, term()}

  @type node_context :: %{
          id: String.t(),
          type: NodeTypes.session_node_type(),
          timestamp: DateTime.t() | nil,
          data: map()
        }

  @doc """
  Build IR graph from parsed session sections.

  ## Parameters

  - `sections` - Parsed session sections (from Parser.parse/1)
  - `opts` - Build options (currently unused)

  ## Returns

  - `{:ok, nodes, edges}` - Successfully built graph
  - `{:error, reason}` - Build failure

  ## Examples

      iex> sections = %{"objective" => "Test", "actions" => ["Create file"]}
      iex> {:ok, nodes, edges} = GraphBuilder.build(sections)
      iex> nodes != []
      true
  """
  @spec build(session_sections(), keyword()) :: build_result()
  def build(sections, _opts \\ []) when is_map(sections) do
    with {:ok, node_contexts} <- extract_node_contexts(sections),
         {:ok, nodes} <- create_nodes(node_contexts),
         {:ok, edges} <- create_edges(nodes, node_contexts),
         {:ok, ordered_nodes} <- topological_sort(nodes, edges) do
      Logger.debug("Built IR graph: #{length(nodes)} nodes, #{length(edges)} edges")
      {:ok, ordered_nodes, edges}
    else
      {:error, reason} = error ->
        Logger.error("Graph build failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Extract node contexts from session sections.

  Parses session sections and creates node context records for each
  identifiable event or entity.

  ## Examples

      iex> sections = %{"objective" => "Test objective"}
      iex> {:ok, contexts} = GraphBuilder.extract_node_contexts(sections)
      iex> contexts != []
      true
  """
  @spec extract_node_contexts(session_sections()) :: {:ok, [node_context()]} | {:error, term()}
  def extract_node_contexts(sections) do
    contexts =
      []
      |> add_session_start(sections)
      |> add_objectives(sections)
      |> add_actions(sections)
      |> add_decisions(sections)
      |> add_file_changes(sections)
      |> add_tickets(sections)
      |> add_quality_checks(sections)
      |> add_git_operations(sections)
      |> add_squad_deploys(sections)
      |> add_benchmarks(sections)
      |> add_test_runs(sections)
      |> add_session_end(sections)

    {:ok, contexts}
  end

  @doc """
  Create IR.Node structures from node contexts.

  ## Examples

      iex> contexts = [%{id: "n1", type: :session_start, timestamp: nil, data: %{}}]
      iex> {:ok, nodes} = GraphBuilder.create_nodes(contexts)
      iex> length(nodes)
      1
  """
  @spec create_nodes([node_context()]) :: {:ok, [IR.Node.t()]} | {:error, term()}
  def create_nodes(contexts) do
    nodes =
      Enum.map(contexts, fn ctx ->
        IR.Node.new(
          id: ctx.id,
          kind: NodeTypes.to_ir_kind(ctx.type),
          name: generate_node_name(ctx),
          description: generate_node_description(ctx),
          op: NodeTypes.to_operation(ctx.type),
          params: ctx.data,
          inputs: [],
          outputs: generate_outputs(ctx),
          constraints: NodeTypes.default_constraints(ctx.type),
          tags: NodeTypes.default_tags(ctx.type)
        )
      end)

    {:ok, nodes}
  end

  @doc """
  Create IR.Edge structures based on node relationships.

  Infers edges from:
  - Temporal ordering (sequence edges)
  - File dependencies (dependency edges)
  - Decision impacts (impact edges)
  - Validation flows (validates edges)

  ## Examples

      iex> nodes = [%IR.Node{id: "n1"}, %IR.Node{id: "n2"}]
      iex> contexts = [%{id: "n1", type: :action}, %{id: "n2", type: :action}]
      iex> {:ok, edges} = GraphBuilder.create_edges(nodes, contexts)
      iex> is_list(edges)
      true
  """
  @spec create_edges([IR.Node.t()], [node_context()]) ::
          {:ok, [IR.Edge.t()]} | {:error, term()}
  def create_edges(nodes, contexts) do
    edges =
      []
      |> add_sequence_edges(nodes, contexts)
      |> add_dependency_edges(nodes, contexts)
      |> add_impact_edges(nodes, contexts)
      |> add_validation_edges(nodes, contexts)

    {:ok, edges}
  end

  @doc """
  Topological sort of nodes based on edges.

  Returns nodes in dependency order (dependencies before dependents).

  ## Examples

      iex> nodes = [%IR.Node{id: "n1"}, %IR.Node{id: "n2"}]
      iex> edges = [%IR.Edge{from: "n1", to: "n2"}]
      iex> {:ok, sorted} = GraphBuilder.topological_sort(nodes, edges)
      iex> length(sorted) == 2
      true
  """
  @spec topological_sort([IR.Node.t()], [IR.Edge.t()]) ::
          {:ok, [IR.Node.t()]} | {:error, term()}
  def topological_sort(nodes, edges) do
    # Build adjacency map
    graph = build_adjacency_map(edges)

    # Kahn's algorithm for topological sort
    case kahn_sort(nodes, graph) do
      {:ok, sorted} ->
        {:ok, sorted}

      {:error, :cycle_detected} ->
        {:error, :graph_contains_cycle}
    end
  end

  # Private Functions

  @spec add_session_start([node_context()], session_sections()) :: [node_context()]
  defp add_session_start(contexts, sections) do
    session_data = %{
      date: Map.get(sections, "date"),
      mission: Map.get(sections, "mission"),
      agent: Map.get(sections, "agent"),
      classification: Map.get(sections, "classification")
    }

    [
      %{
        id: "session_start",
        type: :session_start,
        timestamp: parse_timestamp(Map.get(sections, "date")),
        data: session_data
      }
      | contexts
    ]
  end

  @spec add_objectives([node_context()], session_sections()) :: [node_context()]
  defp add_objectives(contexts, sections) do
    case Map.get(sections, "objectives") do
      nil ->
        contexts

      objectives when is_list(objectives) ->
        objectives
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {objective, idx}, acc ->
          [
            %{
              id: "objective_#{idx + 1}",
              type: :objective,
              timestamp: nil,
              data: %{description: objective, index: idx + 1}
            }
            | acc
          ]
        end)

      objective when is_binary(objective) ->
        [
          %{
            id: "objective_1",
            type: :objective,
            timestamp: nil,
            data: %{description: objective, index: 1}
          }
          | contexts
        ]
    end
  end

  @spec add_actions([node_context()], session_sections()) :: [node_context()]
  defp add_actions(contexts, sections) do
    case Map.get(sections, "actions") do
      nil ->
        contexts

      actions when is_list(actions) ->
        actions
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {action, idx}, acc ->
          [
            %{
              id: "action_#{idx + 1}",
              type: :action,
              timestamp: extract_timestamp(action),
              data: %{description: action, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_decisions([node_context()], session_sections()) :: [node_context()]
  defp add_decisions(contexts, sections) do
    case Map.get(sections, "decisions") do
      nil ->
        contexts

      decisions when is_list(decisions) ->
        decisions
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {decision, idx}, acc ->
          [
            %{
              id: "decision_#{idx + 1}",
              type: :decision,
              timestamp: nil,
              data: %{description: decision, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_file_changes([node_context()], session_sections()) :: [node_context()]
  defp add_file_changes(contexts, sections) do
    files = Map.get(sections, "files_modified", []) ++ Map.get(sections, "files_created", [])

    files
    |> Enum.with_index()
    |> Enum.reduce(contexts, fn {file, idx}, acc ->
      [
        %{
          id: "file_#{idx + 1}",
          type: :file_change,
          timestamp: nil,
          data: %{path: file, index: idx + 1}
        }
        | acc
      ]
    end)
  end

  @spec add_tickets([node_context()], session_sections()) :: [node_context()]
  defp add_tickets(contexts, sections) do
    created = Map.get(sections, "tickets_created", [])
    completed = Map.get(sections, "tickets_completed", [])

    contexts =
      created
      |> Enum.with_index()
      |> Enum.reduce(contexts, fn {ticket, idx}, acc ->
        [
          %{
            id: "ticket_create_#{idx + 1}",
            type: :ticket_create,
            timestamp: nil,
            data: %{ticket: ticket, index: idx + 1}
          }
          | acc
        ]
      end)

    completed
    |> Enum.with_index()
    |> Enum.reduce(contexts, fn {ticket, idx}, acc ->
      [
        %{
          id: "ticket_complete_#{idx + 1}",
          type: :ticket_complete,
          timestamp: nil,
          data: %{ticket: ticket, index: idx + 1}
        }
        | acc
      ]
    end)
  end

  @spec add_quality_checks([node_context()], session_sections()) :: [node_context()]
  defp add_quality_checks(contexts, sections) do
    case Map.get(sections, "quality_checks") do
      nil ->
        contexts

      checks when is_list(checks) ->
        checks
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {check, idx}, acc ->
          [
            %{
              id: "quality_check_#{idx + 1}",
              type: :quality_check,
              timestamp: nil,
              data: %{command: check, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_git_operations([node_context()], session_sections()) :: [node_context()]
  defp add_git_operations(contexts, sections) do
    contexts =
      case Map.get(sections, "git_commits") do
        nil ->
          contexts

        commits when is_list(commits) ->
          commits
          |> Enum.with_index()
          |> Enum.reduce(contexts, fn {commit, idx}, acc ->
            [
              %{
                id: "git_commit_#{idx + 1}",
                type: :git_commit,
                timestamp: nil,
                data: %{message: commit, index: idx + 1}
              }
              | acc
            ]
          end)
      end

    case Map.get(sections, "git_push") do
      nil ->
        contexts

      true ->
        [
          %{
            id: "git_push_1",
            type: :git_push,
            timestamp: nil,
            data: %{}
          }
          | contexts
        ]

      _ ->
        contexts
    end
  end

  @spec add_squad_deploys([node_context()], session_sections()) :: [node_context()]
  defp add_squad_deploys(contexts, sections) do
    case Map.get(sections, "squad_deployments") do
      nil ->
        contexts

      deploys when is_list(deploys) ->
        deploys
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {deploy, idx}, acc ->
          [
            %{
              id: "squad_deploy_#{idx + 1}",
              type: :squad_deploy,
              timestamp: nil,
              data: %{squad: deploy, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_benchmarks([node_context()], session_sections()) :: [node_context()]
  defp add_benchmarks(contexts, sections) do
    case Map.get(sections, "benchmarks") do
      nil ->
        contexts

      benchmarks when is_list(benchmarks) ->
        benchmarks
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {benchmark, idx}, acc ->
          [
            %{
              id: "benchmark_#{idx + 1}",
              type: :benchmark,
              timestamp: nil,
              data: %{description: benchmark, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_test_runs([node_context()], session_sections()) :: [node_context()]
  defp add_test_runs(contexts, sections) do
    case Map.get(sections, "test_runs") do
      nil ->
        contexts

      tests when is_list(tests) ->
        tests
        |> Enum.with_index()
        |> Enum.reduce(contexts, fn {test, idx}, acc ->
          [
            %{
              id: "test_run_#{idx + 1}",
              type: :test_run,
              timestamp: nil,
              data: %{description: test, index: idx + 1}
            }
            | acc
          ]
        end)
    end
  end

  @spec add_session_end([node_context()], session_sections()) :: [node_context()]
  defp add_session_end(contexts, sections) do
    end_data = %{
      status: Map.get(sections, "status"),
      deliverables: Map.get(sections, "deliverables", []),
      next_steps: Map.get(sections, "next_steps", [])
    }

    [
      %{
        id: "session_end",
        type: :session_end,
        timestamp: nil,
        data: end_data
      }
      | contexts
    ]
  end

  @spec generate_node_name(node_context()) :: String.t()
  defp generate_node_name(%{type: :session_start, data: data}) do
    "Session Start: #{Map.get(data, :mission, "Unknown Mission")}"
  end

  defp generate_node_name(%{type: :session_end}) do
    "Session End"
  end

  defp generate_node_name(%{type: type, data: data}) do
    desc = Map.get(data, :description) || Map.get(data, :path) || Map.get(data, :ticket) || Map.get(data, :squad) || "Unknown"
    "#{type}: #{String.slice(desc, 0..50)}"
  end

  @spec generate_node_description(node_context()) :: String.t() | nil
  defp generate_node_description(%{data: data}) do
    Map.get(data, :description)
  end

  @spec generate_outputs(node_context()) :: [map()]
  defp generate_outputs(%{type: type}) do
    [%{artifact: "#{type}_result", type: :json, schema: nil}]
  end

  @spec add_sequence_edges([IR.Edge.t()], [IR.Node.t()], [node_context()]) :: [IR.Edge.t()]
  defp add_sequence_edges(edges, nodes, _contexts) do
    # Add temporal sequence edges between consecutive nodes
    nodes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.reduce(edges, fn [n1, n2], acc ->
      [
        IR.Edge.new(
          from: n1.id,
          to: n2.id,
          artifacts: [EdgeTypes.default_artifact(:sequence)],
          kind: EdgeTypes.to_ir_kind(:sequence)
        )
        | acc
      ]
    end)
  end

  @spec add_dependency_edges([IR.Edge.t()], [IR.Node.t()], [node_context()]) :: [IR.Edge.t()]
  defp add_dependency_edges(edges, _nodes, _contexts) do
    # Phase 1: Uses sequence edges only (dependency inference planned for future phases)
    edges
  end

  @spec add_impact_edges([IR.Edge.t()], [IR.Node.t()], [node_context()]) :: [IR.Edge.t()]
  defp add_impact_edges(edges, nodes, contexts) do
    # Infer impact edges from decisions to actions
    # Strategy: Find all decision nodes, then connect them to subsequent action nodes
    # within a reasonable temporal window (next 5 actions)

    decision_nodes =
      nodes
      |> Enum.filter(fn n -> String.contains?(n.id, "decision_") end)

    action_nodes =
      nodes
      |> Enum.filter(fn n -> String.contains?(n.id, "action_") end)

    # For each decision, find actions that logically follow
    decision_nodes
    |> Enum.reduce(edges, fn decision_node, acc ->
      # Get decision index from context
      decision_ctx = Enum.find(contexts, fn ctx -> ctx.id == decision_node.id end)
      decision_idx = get_in(decision_ctx, [:data, :index]) || 0

      # Find actions within temporal window (next 5 actions after decision)
      impacted_actions =
        action_nodes
        |> Enum.filter(fn action_node ->
          action_ctx = Enum.find(contexts, fn ctx -> ctx.id == action_node.id end)
          action_idx = get_in(action_ctx, [:data, :index]) || 0
          # Action must come after decision and within window
          action_idx > decision_idx and action_idx <= decision_idx + 5
        end)

      # Create impact edges from decision to each impacted action
      impacted_actions
      |> Enum.reduce(acc, fn action_node, acc2 ->
        [
          IR.Edge.new(
            from: decision_node.id,
            to: action_node.id,
            artifacts: [EdgeTypes.default_artifact(:impact)],
            kind: EdgeTypes.to_ir_kind(:impact)
          )
          | acc2
        ]
      end)
    end)
  end

  @spec add_validation_edges([IR.Edge.t()], [IR.Node.t()], [node_context()]) :: [IR.Edge.t()]
  defp add_validation_edges(edges, nodes, contexts) do
    # Infer validation edges from quality_checks to file_changes
    # Strategy: Quality checks validate file changes, so connect quality_check nodes
    # to all preceding file_change nodes within a reasonable window

    quality_check_nodes =
      nodes
      |> Enum.filter(fn n -> String.contains?(n.id, "quality_check_") end)

    file_change_nodes =
      nodes
      |> Enum.filter(fn n -> String.contains?(n.id, "file_") end)

    # For each quality check, connect to file changes it validates
    quality_check_nodes
    |> Enum.reduce(edges, fn check_node, acc ->
      # Get check index from context
      check_ctx = Enum.find(contexts, fn ctx -> ctx.id == check_node.id end)
      check_idx = get_in(check_ctx, [:data, :index]) || 0

      # Find file changes that precede this quality check (validated files)
      # Look back up to 10 file changes before this check
      validated_files =
        file_change_nodes
        |> Enum.filter(fn file_node ->
          file_ctx = Enum.find(contexts, fn ctx -> ctx.id == file_node.id end)
          file_idx = get_in(file_ctx, [:data, :index]) || 0
          # File must come before check and within lookback window
          file_idx < check_idx and file_idx >= check_idx - 10
        end)

      # Create validation edges from each file to this quality check
      validated_files
      |> Enum.reduce(acc, fn file_node, acc2 ->
        [
          IR.Edge.new(
            from: file_node.id,
            to: check_node.id,
            artifacts: [EdgeTypes.default_artifact(:validates)],
            kind: EdgeTypes.to_ir_kind(:validates)
          )
          | acc2
        ]
      end)
    end)
  end

  @spec build_adjacency_map([IR.Edge.t()]) :: %{String.t() => [String.t()]}
  defp build_adjacency_map(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn tos -> [edge.to | tos] end)
    end)
  end

  @spec kahn_sort([IR.Node.t()], %{String.t() => [String.t()]}) ::
          {:ok, [IR.Node.t()]} | {:error, :cycle_detected}
  defp kahn_sort(nodes, graph) do
    # Calculate in-degrees
    in_degrees = calculate_in_degrees(nodes, graph)

    # Find source nodes (in-degree = 0)
    sources = Enum.filter(nodes, fn n -> Map.get(in_degrees, n.id, 0) == 0 end)

    # Sort
    do_kahn_sort(sources, graph, in_degrees, [], nodes)
  end

  @spec do_kahn_sort(
          [IR.Node.t()],
          %{String.t() => [String.t()]},
          %{String.t() => non_neg_integer()},
          [IR.Node.t()],
          [IR.Node.t()]
        ) :: {:ok, [IR.Node.t()]} | {:error, :cycle_detected}
  defp do_kahn_sort([], _graph, _in_degrees, sorted, original_nodes) do
    if length(sorted) == length(original_nodes) do
      {:ok, Enum.reverse(sorted)}
    else
      {:error, :cycle_detected}
    end
  end

  defp do_kahn_sort([node | rest], graph, in_degrees, sorted, original_nodes) do
    # Process node's neighbors
    neighbors = Map.get(graph, node.id, [])

    # Decrement in-degrees
    updated_in_degrees =
      Enum.reduce(neighbors, in_degrees, fn neighbor_id, acc ->
        Map.update(acc, neighbor_id, 0, &(&1 - 1))
      end)

    # Find new sources
    new_sources =
      neighbors
      |> Enum.filter(fn id -> Map.get(updated_in_degrees, id, 0) == 0 end)
      |> Enum.map(fn id -> Enum.find(original_nodes, &(&1.id == id)) end)
      |> Enum.filter(&(&1 != nil))

    do_kahn_sort(
      rest ++ new_sources,
      graph,
      updated_in_degrees,
      [node | sorted],
      original_nodes
    )
  end

  @spec calculate_in_degrees([IR.Node.t()], %{String.t() => [String.t()]}) ::
          %{String.t() => non_neg_integer()}
  defp calculate_in_degrees(nodes, graph) do
    initial = Map.new(nodes, fn n -> {n.id, 0} end)

    Enum.reduce(graph, initial, fn {_from, tos}, acc ->
      Enum.reduce(tos, acc, fn to, acc2 ->
        Map.update(acc2, to, 1, &(&1 + 1))
      end)
    end)
  end

  @spec parse_timestamp(String.t() | nil) :: DateTime.t() | nil
  defp parse_timestamp(nil), do: nil

  defp parse_timestamp(date_str) when is_binary(date_str) do
    # Try to parse ISO8601 date
    case DateTime.from_iso8601(date_str <> "T00:00:00Z") do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  @spec extract_timestamp(String.t()) :: DateTime.t() | nil
  defp extract_timestamp(action_str) when is_binary(action_str) do
    # Extract timestamp from action description if present
    # Common formats:
    # - "[2025-12-16 14:30:45] Action description"
    # - "(2025-12-16T14:30:45Z) Action description"
    # - "Action description [14:30:45]"
    # - "Action description (2025-12-16)"

    cond do
      # ISO8601 with brackets: [2025-12-16T14:30:45Z]
      match = Regex.run(~r/\[(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z?)\]/, action_str) ->
        parse_iso8601_timestamp(Enum.at(match, 1))

      # ISO8601 with parentheses: (2025-12-16T14:30:45Z)
      match = Regex.run(~r/\((\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?Z?)\)/, action_str) ->
        parse_iso8601_timestamp(Enum.at(match, 1))

      # Date and time with brackets: [2025-12-16 14:30:45]
      match = Regex.run(~r/\[(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2})\]/, action_str) ->
        parse_datetime_timestamp(Enum.at(match, 1))

      # Date and time with parentheses: (2025-12-16 14:30:45)
      match = Regex.run(~r/\((\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2})\)/, action_str) ->
        parse_datetime_timestamp(Enum.at(match, 1))

      # Date only with brackets: [2025-12-16]
      match = Regex.run(~r/\[(\d{4}-\d{2}-\d{2})\]/, action_str) ->
        parse_date_timestamp(Enum.at(match, 1))

      # Date only with parentheses: (2025-12-16)
      match = Regex.run(~r/\((\d{4}-\d{2}-\d{2})\)/, action_str) ->
        parse_date_timestamp(Enum.at(match, 1))

      # Time only with brackets: [14:30:45]
      match = Regex.run(~r/\[(\d{2}:\d{2}:\d{2})\]/, action_str) ->
        parse_time_only_timestamp(Enum.at(match, 1))

      # No recognizable timestamp format
      true ->
        nil
    end
  end

  defp extract_timestamp(_), do: nil

  @spec parse_iso8601_timestamp(String.t()) :: DateTime.t() | nil
  defp parse_iso8601_timestamp(timestamp_str) do
    # Add 'Z' suffix if not present
    timestamp_str = if String.ends_with?(timestamp_str, "Z"), do: timestamp_str, else: timestamp_str <> "Z"

    case DateTime.from_iso8601(timestamp_str) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  @spec parse_datetime_timestamp(String.t()) :: DateTime.t() | nil
  defp parse_datetime_timestamp(timestamp_str) do
    # Convert "YYYY-MM-DD HH:MM:SS" to ISO8601
    iso_str = String.replace(timestamp_str, " ", "T") <> "Z"
    parse_iso8601_timestamp(iso_str)
  end

  @spec parse_date_timestamp(String.t()) :: DateTime.t() | nil
  defp parse_date_timestamp(date_str) do
    # Convert "YYYY-MM-DD" to DateTime at midnight UTC
    case DateTime.from_iso8601(date_str <> "T00:00:00Z") do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  @spec parse_time_only_timestamp(String.t()) :: DateTime.t() | nil
  defp parse_time_only_timestamp(time_str) do
    # Time-only timestamp: use today's date
    today = Date.utc_today() |> Date.to_iso8601()

    case DateTime.from_iso8601("#{today}T#{time_str}Z") do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end
end
