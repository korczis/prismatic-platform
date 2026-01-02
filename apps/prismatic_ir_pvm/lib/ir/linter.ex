defmodule IR.Linter do
  @moduledoc """
  IR style and pattern linter with quality gate integration.

  Provides comprehensive linting for IR.Case structures to enforce:
  - Naming conventions and style
  - Structural best practices
  - Performance constraints
  - Maintainability standards
  - Security guidelines

  ## Features

  - **7+ Linting Rules**: Comprehensive coverage across 5 categories
  - **Fast**: <100ms for 100-node cases
  - **Configurable**: Enable/disable individual rules
  - **Detailed**: Clear error messages with suggestions
  - **Integrated**: Works with quality gates

  ## Usage

      # Lint an IR.Case
      {:ok, issues} = IR.Linter.lint(ir_case)

      # Lint with specific rules
      {:ok, issues} = IR.Linter.lint(ir_case, [:naming, :structure])

      # Lint from JSON file
      {:ok, issues} = IR.Linter.lint_file("priv/cases/example.json")

  ## Rules

  ### Naming Rules (3 rules)
  - Node IDs follow convention: `n<number>_<name>`
  - Artifact names are valid: `[a-z][a-z0-9_]*`
  - Operation names are non-empty

  ### Structure Rules (3 rules)
  - No dead nodes (unused nodes)
  - No unreachable outputs
  - No redundant edges

  ### Performance Rules (3 rules)
  - Max node count: 1000
  - Max edge count: 5000
  - Max DAG depth: 100

  ### Maintainability Rules (2 rules)
  - Descriptive node names (>5 characters)
  - Required fields present

  ### Security Rules (1 rule)
  - No suspicious patterns in params

  ## Integration with Quality Gates

  The linter integrates with `mix quality.gates` and is automatically run
  during CI/CD pipelines.
  """

  alias IR.{Case, FlowAnalysis, TypeGuards, Serializer}

  # === Type Specifications ===

  @typedoc """
  Linting rule category.

  - `:naming` - Naming conventions (node IDs, artifacts, operations)
  - `:structure` - Structural best practices (dead nodes, redundancy)
  - `:performance` - Performance constraints (size limits, depth)
  - `:maintainability` - Maintainability standards (descriptiveness)
  - `:security` - Security guidelines (suspicious patterns)
  """
  @type rule :: :naming | :structure | :performance | :maintainability | :security

  @typedoc """
  Issue severity level.

  - `:error` - Must be fixed (blocks production deployment)
  - `:warning` - Should be fixed (degrades quality)
  - `:info` - Nice to fix (minor improvement)
  """
  @type severity :: :error | :warning | :info

  @typedoc """
  Linting issue with context.

  Fields:
  - `rule` - Rule category that triggered this issue
  - `severity` - How critical this issue is
  - `message` - Human-readable description
  - `location` - Where the issue occurs (node ID, edge, etc.)
  - `suggestion` - Optional fix suggestion
  """
  @type issue :: %{
          rule: rule(),
          severity: severity(),
          message: String.t(),
          location: String.t(),
          suggestion: String.t() | nil
        }

  # === Public API ===

  @doc """
  Lint an IR.Case with all enabled rules.

  Returns `{:ok, [issue()]}` with list of issues found (empty if perfect).

  ## Examples

      {:ok, issues} = IR.Linter.lint(ir_case)
      length(issues)
      # => 0  # No issues found

      {:ok, issues} = IR.Linter.lint(bad_case)
      length(issues)
      # => 3  # 3 issues found

  ## Performance

  - Target: <100ms for 100-node case
  - Memory: O(n) where n = nodes + edges
  """
  @spec lint(Case.t()) :: {:ok, [issue()]}
  @doc """
  Executes lint.

    iex> IR.Linter.lint(match_1)
    result

    iex> IR.Linter.lint(match_2)
    result

    iex> IR.Linter.lint(match_3)
    result
  """
  def lint(%Case{} = ir_case) do
    lint(ir_case, default_rules())
  end

  @doc """
  Lint an IR.Case with specific rules.

  ## Examples

      {:ok, issues} = IR.Linter.lint(ir_case, [:naming, :structure])
      Enum.all?(issues, fn issue -> issue.rule in [:naming, :structure] end)
      # => true

  ## Returns

  `{:ok, [issue()]}` - List of issues found (empty if no issues)
  """
  @spec lint(Case.t(), [rule()]) :: {:ok, [issue()]}
  def lint(%Case{} = ir_case, rules) when is_list(rules) do
    issues =
      []
      |> maybe_check_naming(ir_case, rules)
      |> maybe_check_structure(ir_case, rules)
      |> maybe_check_performance(ir_case, rules)
      |> maybe_check_maintainability(ir_case, rules)
      |> maybe_check_security(ir_case, rules)
      |> Enum.reverse()

    {:ok, issues}
  end

  @doc """
  Lint an IR.Case from JSON file.

  ## Examples

      {:ok, issues} = IR.Linter.lint_file("priv/cases/example.json")
      # Returns list of issues found

  ## Returns

  - `{:ok, [issue()]}` - List of issues found
  - `{:error, message}` - File read or parse error
  """
  @spec lint_file(Path.t()) :: {:ok, [issue()]} | {:error, String.t()}
  @doc """
  Executes lint file.

    iex> IR.Linter.lint_file("/path/to/file_1")
    result

    iex> IR.Linter.lint_file("/path/to/file_2")
    result

    iex> IR.Linter.lint_file("/path/to/file_3")
    result
  """
  def lint_file(path) do
    case File.read(path) do
      {:ok, json} ->
        case Serializer.from_json(json) do
          {:ok, ir_case} ->
            lint(ir_case)

          {:error, message} ->
            {:error, "Failed to parse IR.Case: #{message}"}
        end

      {:error, reason} ->
        {:error, "Failed to read file: #{inspect(reason)}"}
    end
  end

  @doc """
  Returns list of all available linting rules.

  ## Example

      iex> IR.Linter.available_rules()
      [:naming, :structure, :performance, :maintainability, :security]
  """
  @spec available_rules() :: [rule()]
  def available_rules do
    [:naming, :structure, :performance, :maintainability, :security]
  end

  @doc """
  Returns human-readable description of a linting rule.

  ## Example

      iex> IR.Linter.rule_description(:naming)
      "Naming conventions (node IDs, artifacts, operations)"
  """
  @spec rule_description(rule()) :: String.t()
  def rule_description(:naming), do: "Naming conventions (node IDs, artifacts, operations)"
  def rule_description(:structure), do: "Structural best practices (dead nodes, redundancy)"
  def rule_description(:performance), do: "Performance constraints (size limits, depth)"
  def rule_description(:maintainability), do: "Maintainability standards (descriptiveness)"
  def rule_description(:security), do: "Security guidelines (suspicious patterns)"

  @doc """
  Returns default set of linting rules (all rules enabled).

  ## Example

      iex> IR.Linter.default_rules()
      [:naming, :structure, :performance, :maintainability, :security]
  """
  @spec default_rules() :: [rule()]
  def default_rules do
    available_rules()
  end

  # === Private Helpers - Rule Execution ===

  # Check naming rules if enabled
  defp maybe_check_naming(acc, ir_case, rules) do
    if :naming in rules do
      check_naming_rules(acc, ir_case)
    else
      acc
    end
  end

  # Check structure rules if enabled
  defp maybe_check_structure(acc, ir_case, rules) do
    if :structure in rules do
      check_structure_rules(acc, ir_case)
    else
      acc
    end
  end

  # Check performance rules if enabled
  defp maybe_check_performance(acc, ir_case, rules) do
    if :performance in rules do
      check_performance_rules(acc, ir_case)
    else
      acc
    end
  end

  # Check maintainability rules if enabled
  defp maybe_check_maintainability(acc, ir_case, rules) do
    if :maintainability in rules do
      check_maintainability_rules(acc, ir_case)
    else
      acc
    end
  end

  # Check security rules if enabled
  defp maybe_check_security(acc, ir_case, rules) do
    if :security in rules do
      check_security_rules(acc, ir_case)
    else
      acc
    end
  end

  # === Naming Rules (3 rules) ===

  defp check_naming_rules(acc, %Case{nodes: nodes} = _ir_case) do
    acc
    |> check_node_id_convention(nodes)
    |> check_artifact_naming(nodes)
    |> check_operation_naming(nodes)
  end

  # Rule 1: Node IDs must follow convention: n<number>_<name>
  defp check_node_id_convention(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      if TypeGuards.valid_node_id?(node.id) do
        acc
      else
        issue = %{
          rule: :naming,
          severity: :error,
          message: "Invalid node ID format (expected: n<number>_<name>)",
          location: "node: #{node.id}",
          suggestion: "Use format like 'n1_fetch_data' or 'n42_transform_results'"
        }

        [issue | acc]
      end
    end)
  end

  # Rule 2: Artifact names must be valid: [a-z][a-z0-9_]*
  defp check_artifact_naming(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      Enum.reduce(node.outputs, acc, fn output, acc ->
        if Regex.match?(~r/^[a-z][a-z0-9_]*$/, output.artifact) do
          acc
        else
          issue = %{
            rule: :naming,
            severity: :warning,
            message: "Artifact name should be snake_case",
            location: "node: #{node.id}, artifact: #{output.artifact}",
            suggestion: "Use lowercase letters, numbers, and underscores (e.g., 'user_data', 'email_list')"
          }

          [issue | acc]
        end
      end)
    end)
  end

  # Rule 3: Operation names must be non-empty
  defp check_operation_naming(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      if TypeGuards.valid_operation?(node.op) do
        acc
      else
        issue = %{
          rule: :naming,
          severity: :error,
          message: "Operation name must be non-empty",
          location: "node: #{node.id}",
          suggestion: "Provide a valid operation name (e.g., 'fetch_user_data', 'transform_json')"
        }

        [issue | acc]
      end
    end)
  end

  # === Structure Rules (3 rules) ===

  defp check_structure_rules(acc, ir_case) do
    acc
    |> check_dead_nodes(ir_case)
    |> check_unreachable_outputs(ir_case)
    |> check_redundant_edges(ir_case)
  end

  # Rule 4: No dead nodes (nodes that don't contribute to outputs)
  defp check_dead_nodes(acc, ir_case) do
    dead_nodes = FlowAnalysis.find_dead_nodes(ir_case)

    if dead_nodes == [] do
      acc
    else
      Enum.reduce(dead_nodes, acc, fn node_id, acc ->
        issue = %{
          rule: :structure,
          severity: :warning,
          message: "Dead node detected (does not contribute to case outputs)",
          location: "node: #{node_id}",
          suggestion: "Remove this node or connect it to case outputs"
        }

        [issue | acc]
      end)
    end
  end

  # Rule 5: No unreachable outputs (case outputs that don't exist)
  defp check_unreachable_outputs(acc, %Case{outputs: case_outputs, nodes: nodes}) do
    # Build map of node_id -> artifacts
    node_artifacts =
      Map.new(nodes, fn node ->
        {node.id, Enum.map(node.outputs, & &1.artifact)}
      end)

    Enum.reduce(case_outputs, acc, fn output, acc ->
      case Map.get(node_artifacts, output.from) do
        nil ->
          issue = %{
            rule: :structure,
            severity: :error,
            message: "Case output references non-existent node",
            location: "output: #{output.as} (from: #{output.from})",
            suggestion: "Verify that node '#{output.from}' exists"
          }

          [issue | acc]

        artifacts ->
          if output.artifact in artifacts do
            acc
          else
            issue = %{
              rule: :structure,
              severity: :error,
              message: "Case output references non-existent artifact",
              location: "output: #{output.as} (artifact: #{output.artifact})",
              suggestion: "Verify that node '#{output.from}' produces artifact '#{output.artifact}'"
            }

            [issue | acc]
          end
      end
    end)
  end

  # Rule 6: No redundant edges (duplicate edges)
  defp check_redundant_edges(acc, %Case{edges: edges}) do
    # Group edges by (from, to) pair
    edge_groups =
      Enum.group_by(edges, fn edge ->
        {edge.from, edge.to}
      end)

    # Find duplicates
    Enum.reduce(edge_groups, acc, fn {{from, to}, edge_list}, acc ->
      if length(edge_list) > 1 do
        issue = %{
          rule: :structure,
          severity: :warning,
          message: "Redundant edges detected (#{length(edge_list)} edges between same nodes)",
          location: "edges: #{from} -> #{to}",
          suggestion: "Merge duplicate edges into a single edge with all artifacts"
        }

        [issue | acc]
      else
        acc
      end
    end)
  end

  # === Performance Rules (3 rules) ===

  defp check_performance_rules(acc, %Case{nodes: nodes, edges: edges} = ir_case) do
    acc
    |> check_node_count(nodes)
    |> check_edge_count(edges)
    |> check_dag_depth(ir_case)
  end

  # Rule 7: Max node count: 1000
  defp check_node_count(acc, nodes) do
    max_nodes = 1000
    node_count = length(nodes)

    if node_count > max_nodes do
      issue = %{
        rule: :performance,
        severity: :error,
        message: "Node count exceeds maximum (#{node_count} > #{max_nodes})",
        location: "case",
        suggestion: "Reduce graph complexity or split into multiple cases"
      }

      [issue | acc]
    else
      acc
    end
  end

  # Rule 8: Max edge count: 5000
  defp check_edge_count(acc, edges) do
    max_edges = 5000
    edge_count = length(edges)

    if edge_count > max_edges do
      issue = %{
        rule: :performance,
        severity: :error,
        message: "Edge count exceeds maximum (#{edge_count} > #{max_edges})",
        location: "case",
        suggestion: "Reduce graph complexity or split into multiple cases"
      }

      [issue | acc]
    else
      acc
    end
  end

  # Rule 9: Max DAG depth: 100
  defp check_dag_depth(acc, ir_case) do
    max_depth = 100

    case FlowAnalysis.analyze(ir_case) do
      {:ok, analysis} ->
        # Get maximum depth from node_depths
        max_node_depth =
          analysis.node_depths
          |> Map.values()
          |> Enum.max(fn -> 0 end)

        if max_node_depth > max_depth do
          issue = %{
            rule: :performance,
            severity: :warning,
            message: "DAG depth exceeds recommended maximum (#{max_node_depth} > #{max_depth})",
            location: "case",
            suggestion: "Reduce sequential dependencies or parallelize operations"
          }

          [issue | acc]
        else
          acc
        end

      {:error, _} ->
        # If flow analysis fails, skip this check
        acc
    end
  end

  # === Maintainability Rules (2 rules) ===

  defp check_maintainability_rules(acc, %Case{nodes: nodes}) do
    acc
    |> check_descriptive_names(nodes)
    |> check_required_fields(nodes)
  end

  # Rule 10: Node names must be descriptive (>5 characters)
  defp check_descriptive_names(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      if String.length(node.name) > 5 do
        acc
      else
        issue = %{
          rule: :maintainability,
          severity: :info,
          message: "Node name should be more descriptive (>5 characters)",
          location: "node: #{node.id}, name: '#{node.name}'",
          suggestion: "Use a clear, descriptive name explaining what this node does"
        }

        [issue | acc]
      end
    end)
  end

  # Rule 11: All required fields must be present
  defp check_required_fields(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      if TypeGuards.valid_node?(node) do
        acc
      else
        issue = %{
          rule: :maintainability,
          severity: :error,
          message: "Node missing required fields or has invalid structure",
          location: "node: #{node.id}",
          suggestion: "Ensure all required fields are present: id, kind, name, op, inputs, outputs, constraints"
        }

        [issue | acc]
      end
    end)
  end

  # === Security Rules (1 rule) ===

  defp check_security_rules(acc, %Case{nodes: nodes}) do
    acc
    |> check_suspicious_patterns(nodes)
  end

  # Rule 12: No suspicious patterns in params
  defp check_suspicious_patterns(acc, nodes) do
    Enum.reduce(nodes, acc, fn node, acc ->
      case node.params do
        nil ->
          acc

        params when is_map(params) ->
          # Check for suspicious patterns (eval, exec, system calls)
          # Memory Safety: Pre-defined suspicious key atoms (bounded set)
          suspicious_keys_str = ["eval", "exec", "system", "command", "__code__", "__eval__"]
          suspicious_keys_atom = [:eval, :exec, :system, :command, :__code__, :__eval__]

          found_suspicious =
            Enum.any?(suspicious_keys_str, fn key -> Map.has_key?(params, key) end) or
            Enum.any?(suspicious_keys_atom, fn key -> Map.has_key?(params, key) end)

          if found_suspicious do
            issue = %{
              rule: :security,
              severity: :warning,
              message: "Potentially suspicious parameter keys detected",
              location: "node: #{node.id}",
              suggestion: "Review params for security implications (eval, exec, system, command)"
            }

            [issue | acc]
          else
            acc
          end

        _ ->
          acc
      end
    end)
  end
end
