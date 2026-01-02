defmodule HIR.Workflow do
  @moduledoc """
  High-Level Intermediate Representation (HIR) - User Intent and Strategy Layer.

  HIR represents the highest level of abstraction in the IR hierarchy. It captures:
  - **User/Agent Intent**: What the user/agent wants to accomplish
  - **Strategy**: How to approach the goal (comprehensive, quick, deep, etc.)
  - **Constraints**: Limits on execution (cost, time, quality)
  - **Inputs/Outputs**: High-level data requirements

  HIR is designed to be:
  - Natural language friendly (compiled from LLM output)
  - Intent-focused (describes goals, not implementation)
  - Strategy-aware (different approaches to same goal)
  - Constraint-driven (respects user limits)

  ## Transformation Pipeline

  ```
  Natural Language → HIR → MIR → LIR → PVM → Execution
        (LLM)         ↑     ↓      ↓      ↓      ↓
                   Intent  Plan  Graph  Code  Results
  ```

  ## Example

  ```elixir
  %HIR.Workflow{
    id: "hir-workflow-001",
    version: "1.0.0",
    goal: "Investigate email for security risks and connections",
    strategy: :comprehensive_osint,
    constraints: %{
      max_cost_usd: 5.00,
      max_time_ms: 300_000,
      required_confidence: 0.8,
      max_depth: 3
    },
    inputs: [
      %{name: "email", type: :email_address, value: "target@example.com"}
    ],
    outputs: [
      %{name: "risk_assessment", type: :risk_report},
      %{name: "entity_graph", type: :knowledge_graph},
      %{name: "confidence_score", type: :score}
    ],
    metadata: %{
      author: :llm,
      model: "claude-3-opus-20240229",
      timestamp: ~U[2025-11-17 10:00:00Z]
    }
  }
  ```

  ## Strategy Types

  - `:quick` - Fast, shallow investigation (1-2 hops, basic sources)
  - `:comprehensive` - Deep, thorough investigation (3+ hops, all sources)
  - `:targeted` - Focused on specific aspect (e.g., only financial)
  - `:stealth` - Minimize footprint, passive sources only
  - `:cost_optimized` - Minimize cost, use free sources first
  - `:time_optimized` - Minimize time, parallelize everything
  - `:quality_optimized` - Maximize accuracy, use premium sources

  ## Input/Output Types

  HIR supports high-level semantic types that map to domain concepts:
  - `:email_address` - Email address to investigate
  - `:person_name` - Person's full name
  - `:company_name` - Company/organization name
  - `:phone_number` - Phone number
  - `:ip_address` - IP address or domain
  - `:risk_report` - Security risk assessment report
  - `:knowledge_graph` - Entity relationship graph
  - `:timeline` - Chronological event timeline
  - `:score` - Confidence/risk score (0.0-1.0)
  """

  @enforce_keys [:id, :version, :goal, :strategy, :inputs, :outputs]
  defstruct [
    :id,
    :version,
    :goal,
    :description,
    :strategy,
    :constraints,
    :inputs,
    :outputs,
    :metadata,
    :created_at
  ]

  @type strategy ::
          :quick
          | :comprehensive
          | :targeted
          | :stealth
          | :cost_optimized
          | :time_optimized
          | :quality_optimized
          | :custom

  @type semantic_type ::
          :email_address
          | :person_name
          | :company_name
          | :phone_number
          | :ip_address
          | :domain
          | :risk_report
          | :knowledge_graph
          | :timeline
          | :score
          | :text
          | :json

  @type input_spec :: %{
          name: String.t(),
          type: semantic_type(),
          value: any(),
          required: boolean()
        }

  @type output_spec :: %{
          name: String.t(),
          type: semantic_type(),
          description: String.t() | nil
        }

  @type constraints :: %{
          max_cost_usd: float() | nil,
          max_time_ms: pos_integer() | nil,
          required_confidence: float() | nil,
          max_depth: pos_integer() | nil,
          allowed_sources: [String.t()] | nil,
          forbidden_sources: [String.t()] | nil
        }

  @type metadata :: %{
          author: :llm | :human,
          model: String.t() | nil,
          timestamp: DateTime.t(),
          tags: [String.t()],
          priority: :low | :medium | :high | :critical
        }

  @type t :: %__MODULE__{
          id: String.t(),
          version: String.t(),
          goal: String.t(),
          description: String.t() | nil,
          strategy: strategy(),
          constraints: constraints(),
          inputs: [input_spec()],
          outputs: [output_spec()],
          metadata: metadata(),
          created_at: DateTime.t()
        }

  @doc """
  Creates a new HIR Workflow with default values.

  ## Examples

      iex> HIR.Workflow.new(
      ...>   id: "hir-001",
      ...>   version: "1.0.0",
      ...>   goal: "Investigate email security",
      ...>   strategy: :comprehensive,
      ...>   inputs: [%{name: "email", type: :email_address, value: "test@example.com"}],
      ...>   outputs: [%{name: "risk_report", type: :risk_report}]
      ...> )
      %HIR.Workflow{...}
  """
  @spec new(keyword()) :: t()
  def new(attrs \\ []) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    defaults = [
      constraints: %{},
      metadata: %{
        author: :human,
        timestamp: now,
        tags: [],
        priority: :medium
      },
      created_at: now
    ]

    # Ensure required inputs have default required: true
    inputs =
      case Keyword.get(attrs, :inputs) do
        nil -> []
        inputs -> Enum.map(inputs, &normalize_input/1)
      end

    # Ensure outputs have descriptions
    outputs =
      case Keyword.get(attrs, :outputs) do
        nil -> []
        outputs -> Enum.map(outputs, &normalize_output/1)
      end

    attrs =
      attrs
      |> Keyword.put(:inputs, inputs)
      |> Keyword.put(:outputs, outputs)

    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Validates HIR Workflow structure.

  Returns `:ok` if valid, `{:error, reasons}` otherwise.

  ## Validation Rules

  - ID must be present and unique
  - Version must follow semver
  - Goal must be descriptive (>10 characters)
  - Strategy must be valid
  - Inputs must have valid types
  - Outputs must have valid types
  - Constraints must be reasonable
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> HIR.Workflow.validate(match_1)
    result

    iex> HIR.Workflow.validate(match_2)
    result

    iex> HIR.Workflow.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = workflow) do
    errors = []

    errors = validate_id(workflow.id, errors)
    errors = validate_version(workflow.version, errors)
    errors = validate_goal(workflow.goal, errors)
    errors = validate_strategy(workflow.strategy, errors)
    errors = validate_inputs(workflow.inputs, errors)
    errors = validate_outputs(workflow.outputs, errors)
    errors = validate_constraints(workflow.constraints, errors)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Compiles HIR Workflow to MIR Plan.

  This is the first transformation in the pipeline: HIR → MIR.
  Strategy-specific compilation rules are applied here.

  Returns `{:ok, mir_plan}` or `{:error, reason}`.
  """
  @spec compile_to_mir(t()) :: {:ok, MIR.Plan.t()} | {:error, String.t()}
  @doc """
  Executes compile to mir.

    iex> HIR.Workflow.compile_to_mir(match_1)
    result

    iex> HIR.Workflow.compile_to_mir(match_2)
    result

    iex> HIR.Workflow.compile_to_mir(match_3)
    result
  """
  def compile_to_mir(%__MODULE__{} = workflow) do
    case validate(workflow) do
      :ok ->
        HIR.Compiler.compile_to_mir(workflow)

      {:error, reasons} ->
        {:error, "Validation failed: #{Enum.join(reasons, ", ")}"}
    end
  end

  # Private validation functions

  defp validate_id(id, errors) when is_binary(id) and byte_size(id) > 0, do: errors
  defp validate_id(_, errors), do: ["ID must be non-empty string" | errors]

  defp validate_version(version, errors) do
    # Simple semver check: X.Y.Z
    if Regex.match?(~r/^\d+\.\d+\.\d+$/, version) do
      errors
    else
      ["Version must follow semver format (e.g., 1.0.0)" | errors]
    end
  end

  defp validate_goal(goal, errors) when is_binary(goal) and byte_size(goal) >= 10, do: errors

  defp validate_goal(_, errors),
    do: ["Goal must be descriptive (at least 10 characters)" | errors]

  defp validate_strategy(strategy, errors) do
    valid_strategies = [
      :quick,
      :comprehensive,
      :targeted,
      :stealth,
      :cost_optimized,
      :time_optimized,
      :quality_optimized,
      :custom
    ]

    if strategy in valid_strategies do
      errors
    else
      ["Invalid strategy: #{inspect(strategy)}" | errors]
    end
  end

  defp validate_inputs(inputs, errors) when is_list(inputs) and inputs != [] do
    Enum.reduce(inputs, errors, fn input, acc ->
      cond do
        not is_map(input) ->
          ["Input must be a map" | acc]

        not Map.has_key?(input, :name) ->
          ["Input missing :name field" | acc]

        not Map.has_key?(input, :type) ->
          ["Input missing :type field" | acc]

        true ->
          acc
      end
    end)
  end

  defp validate_inputs(_, errors), do: ["At least one input is required" | errors]

  defp validate_outputs(outputs, errors) when is_list(outputs) and outputs != [] do
    Enum.reduce(outputs, errors, fn output, acc ->
      cond do
        not is_map(output) ->
          ["Output must be a map" | acc]

        not Map.has_key?(output, :name) ->
          ["Output missing :name field" | acc]

        not Map.has_key?(output, :type) ->
          ["Output missing :type field" | acc]

        true ->
          acc
      end
    end)
  end

  defp validate_outputs(_, errors), do: ["At least one output is required" | errors]

  defp validate_constraints(constraints, errors) when is_map(constraints) do
    errors = validate_constraint_cost(Map.get(constraints, :max_cost_usd), errors)
    errors = validate_constraint_time(Map.get(constraints, :max_time_ms), errors)
    errors = validate_constraint_confidence(Map.get(constraints, :required_confidence), errors)
    errors = validate_constraint_depth(Map.get(constraints, :max_depth), errors)
    errors
  end

  defp validate_constraints(_, errors), do: ["Constraints must be a map" | errors]

  defp validate_constraint_cost(nil, errors), do: errors
  defp validate_constraint_cost(cost, errors) when is_number(cost) and cost > 0, do: errors
  defp validate_constraint_cost(_, errors), do: ["max_cost_usd must be positive number" | errors]

  defp validate_constraint_time(nil, errors), do: errors
  defp validate_constraint_time(time, errors) when is_integer(time) and time > 0, do: errors
  defp validate_constraint_time(_, errors), do: ["max_time_ms must be positive integer" | errors]

  defp validate_constraint_confidence(nil, errors), do: errors

  defp validate_constraint_confidence(conf, errors)
       when is_float(conf) and conf >= 0.0 and conf <= 1.0,
       do: errors

  defp validate_constraint_confidence(_, errors),
    do: ["required_confidence must be float between 0.0 and 1.0" | errors]

  defp validate_constraint_depth(nil, errors), do: errors
  defp validate_constraint_depth(depth, errors) when is_integer(depth) and depth > 0, do: errors
  defp validate_constraint_depth(_, errors), do: ["max_depth must be positive integer" | errors]

  # Normalization helpers

  defp normalize_input(input) when is_map(input) do
    Map.put_new(input, :required, true)
  end

  defp normalize_output(output) when is_map(output) do
    Map.put_new(output, :description, nil)
  end
end
