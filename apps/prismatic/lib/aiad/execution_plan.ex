defmodule AIAD.ExecutionPlan do
  @moduledoc """
  AIAD Execution Plan structure and validation.

  Defines the comprehensive execution plan format for conversation-driven
  code generation, including JSON encoding/decoding and validation.

  Based on the formal JSON schema specification for reproducible,
  safe, and structured code modifications.
  """

  alias AIAD.ExecutionPlan.{
    AcceptanceCriteria,
    Context,
    ExecutionHints,
    Intent,
    Meta,
    RiskFlag,
    Test
  }

  @derive {Jason.Encoder,
           only: [
             :meta,
             :context,
             :intents,
             :tests,
             :acceptance_criteria,
             :risk_flags,
             :execution_hints
           ]}

  defstruct [
    :meta,
    :context,
    :intents,
    :tests,
    :acceptance_criteria,
    :risk_flags,
    :execution_hints
  ]

  @type t :: %__MODULE__{
          meta: Meta.t(),
          context: Context.t(),
          intents: [Intent.t()],
          tests: [Test.t()],
          acceptance_criteria: [AcceptanceCriteria.t()],
          risk_flags: [RiskFlag.t()],
          execution_hints: ExecutionHints.t()
        }

  @doc """
  Create a new execution plan from a map.

  ## Examples

      iex> AIAD.ExecutionPlan.new(%{
      ...>   meta: %{plan_id: "plan-123", source: "conversation"},
      ...>   context: %{project: "prismatic"},
      ...>   intents: [],
      ...>   tests: [],
      ...>   acceptance_criteria: [],
      ...>   risk_flags: [],
      ...>   execution_hints: %{}
      ...> })
      {:ok, %AIAD.ExecutionPlan{}}

  """
  def new(attrs) when is_map(attrs) do
    # Support both string keys (from JSON) and atom keys
    meta_data = attrs["meta"] || Map.get(attrs, :meta, %{})
    context_data = attrs["context"] || Map.get(attrs, :context, %{})
    intents_data = attrs["intents"] || Map.get(attrs, :intents, [])
    tests_data = attrs["tests"] || Map.get(attrs, :tests, [])

    acceptance_criteria_data =
      attrs["acceptance_criteria"] || Map.get(attrs, :acceptance_criteria, [])

    risk_flags_data = attrs["risk_flags"] || Map.get(attrs, :risk_flags, [])
    execution_hints_data = attrs["execution_hints"] || Map.get(attrs, :execution_hints, %{})

    with {:ok, meta} <- Meta.new(meta_data),
         {:ok, context} <- Context.new(context_data),
         {:ok, intents} <- build_intents(intents_data),
         {:ok, tests} <- build_tests(tests_data),
         {:ok, acceptance_criteria} <- build_acceptance_criteria(acceptance_criteria_data),
         {:ok, risk_flags} <- build_risk_flags(risk_flags_data),
         {:ok, execution_hints} <- ExecutionHints.new(execution_hints_data) do
      plan = %__MODULE__{
        meta: meta,
        context: context,
        intents: intents,
        tests: tests,
        acceptance_criteria: acceptance_criteria,
        risk_flags: risk_flags,
        execution_hints: execution_hints
      }

      {:ok, plan}
    end
  end

  @doc """
  Validate an execution plan structure.

  Ensures all required fields are present and valid.
  """
  def validate(%__MODULE__{} = plan) do
    with :ok <- Meta.validate(plan.meta),
         :ok <- Context.validate(plan.context),
         :ok <- validate_intents(plan.intents),
         :ok <- validate_tests(plan.tests),
         :ok <- validate_acceptance_criteria(plan.acceptance_criteria),
         :ok <- validate_risk_flags(plan.risk_flags),
         :ok <- ExecutionHints.validate(plan.execution_hints) do
      :ok
    end
  end

  @doc """
  Encode execution plan to JSON string.
  """
  def to_json(%__MODULE__{} = plan) do
    Jason.encode(plan)
  end

  @doc """
  Decode JSON string to execution plan.
  """
  def from_json(json_string) when is_binary(json_string) do
    with {:ok, data} <- Jason.decode(json_string),
         {:ok, plan} <- new(data) do
      {:ok, plan}
    end
  end

  # Private functions

  defp build_intents(intents) when is_list(intents) do
    intents
    |> Enum.reduce_while({:ok, []}, fn intent_attrs, {:ok, acc} ->
      case Intent.new(intent_attrs) do
        {:ok, intent} -> {:cont, {:ok, [intent | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, intents} -> {:ok, Enum.reverse(intents)}
      error -> error
    end
  end

  defp build_tests(tests) when is_list(tests) do
    tests
    |> Enum.reduce_while({:ok, []}, fn test_attrs, {:ok, acc} ->
      case Test.new(test_attrs) do
        {:ok, test} -> {:cont, {:ok, [test | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, tests} -> {:ok, Enum.reverse(tests)}
      error -> error
    end
  end

  defp build_acceptance_criteria(criteria) when is_list(criteria) do
    criteria
    |> Enum.reduce_while({:ok, []}, fn criteria_attrs, {:ok, acc} ->
      case AcceptanceCriteria.new(criteria_attrs) do
        {:ok, criterion} -> {:cont, {:ok, [criterion | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, criteria} -> {:ok, Enum.reverse(criteria)}
      error -> error
    end
  end

  defp build_risk_flags(flags) when is_list(flags) do
    flags
    |> Enum.reduce_while({:ok, []}, fn flag_attrs, {:ok, acc} ->
      case RiskFlag.new(flag_attrs) do
        {:ok, flag} -> {:cont, {:ok, [flag | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, flags} -> {:ok, Enum.reverse(flags)}
      error -> error
    end
  end

  defp validate_intents(intents) when is_list(intents) do
    Enum.reduce_while(intents, :ok, fn intent, :ok ->
      case Intent.validate(intent) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp validate_tests(tests) when is_list(tests) do
    Enum.reduce_while(tests, :ok, fn test, :ok ->
      case Test.validate(test) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp validate_acceptance_criteria(criteria) when is_list(criteria) do
    Enum.reduce_while(criteria, :ok, fn criterion, :ok ->
      case AcceptanceCriteria.validate(criterion) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp validate_risk_flags(flags) when is_list(flags) do
    Enum.reduce_while(flags, :ok, fn flag, :ok ->
      case RiskFlag.validate(flag) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
end
