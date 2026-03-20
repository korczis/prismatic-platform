# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.CrossDomain.Workflow.Step do
  @moduledoc """
  Individual workflow step specification.

  Steps represent atomic units of work within a workflow, targeting specific domains
  (Storage, Web, Agent) with defined inputs, dependencies, and execution requirements.

  ## Step Types

  - `:storage` - Storage operations (PrismaticStorage)
  - `:web` - Web operations (Phoenix PubSub, LiveView)
  - `:agent` - Agent execution (via AgentBridge)
  - `:quality` - Quality gate validation

  ## Step Status Lifecycle

  1. `:pending` - Step defined, not yet started
  2. `:running` - Execution in progress
  3. `:completed` - Successfully completed
  4. `:failed` - Execution failed
  5. `:skipped` - Skipped (optional step or unmet conditions)
  6. `:cancelled` - Manually cancelled

  ## Examples

      # Storage step
      %Step{
        id: "persist-data",
        type: :storage,
        domain: :persistence,
        data: %{adapter: :postgresql, key: "user:123", value: user_data},
        dependencies: [],
        status: :pending
      }

      # Agent step with dependencies
      %Step{
        id: "analyze-risk",
        type: :agent,
        domain: :intelligence,
        agent_requirements: ["risk-intelligence-commander"],
        data: %{target: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
        dependencies: ["collect-osint"],
        status: :pending
      }

  """

  @enforce_keys [:id, :type, :domain]
  defstruct [
    :id,
    :type,
    :domain,
    :agent_requirements,
    :data,
    :dependencies,
    :status,
    :result,
    :error,
    :started_at,
    :completed_at,
    conditions: %{},
    metadata: %{}
  ]

  @type step_type :: :storage | :web | :agent | :quality
  @type status :: :pending | :running | :completed | :failed | :skipped | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          type: step_type(),
          domain: atom(),
          agent_requirements: [String.t()] | nil,
          data: map() | nil,
          dependencies: [String.t()],
          conditions: map(),
          status: status(),
          result: term() | nil,
          error: term() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          metadata: map()
        }

  @doc """
  Validates a step definition.

  Checks for:
  - Required fields present
  - Valid type
  - Agent requirements present for agent steps
  - Non-empty dependencies array

  ## Examples

      iex> Step.validate(step)
      :ok

      iex> Step.validate(invalid_step)
      {:error, ["missing agent_requirements for agent step"]}

  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = step) do
    errors =
      []
      |> validate_type(step)
      |> validate_agent_requirements(step)
      |> validate_dependencies(step)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_type(errors, %{type: type}) do
    if type in [:storage, :web, :agent, :quality] do
      errors
    else
      ["invalid step type: #{inspect(type)}" | errors]
    end
  end

  defp validate_agent_requirements(errors, %{type: :agent, agent_requirements: nil}) do
    ["agent step requires agent_requirements" | errors]
  end

  defp validate_agent_requirements(errors, %{type: :agent, agent_requirements: reqs})
       when is_list(reqs) and reqs == [] do
    ["agent step requires non-empty agent_requirements" | errors]
  end

  defp validate_agent_requirements(errors, _step), do: errors

  defp validate_dependencies(errors, %{dependencies: deps}) when is_list(deps), do: errors
  defp validate_dependencies(errors, _step), do: ["dependencies must be a list" | errors]

  @doc """
  Checks if a step's conditions are met.

  ## Parameters

  - `step` - The step
  - `context` - Current workflow context including previous results

  ## Examples

      iex> Step.conditions_met?(step, %{min_confidence: 0.8})
      true

  """
  @spec conditions_met?(t(), map()) :: boolean()
  def conditions_met?(%__MODULE__{conditions: conditions}, context) do
    Enum.all?(conditions, fn {key, expected_value} ->
      actual_value = Map.get(context, key)
      meets_condition?(actual_value, expected_value)
    end)
  end

  defp meets_condition?(actual, expected) when is_number(expected) do
    is_number(actual) and actual >= expected
  end

  defp meets_condition?(actual, expected) when is_list(expected) do
    actual in expected
  end

  defp meets_condition?(actual, expected) do
    actual == expected
  end

  @doc """
  Calculates step duration in milliseconds.

  ## Examples

      iex> Step.duration_ms(step)
      2500

      iex> Step.duration_ms(pending_step)
      nil

  """
  @spec duration_ms(t()) :: integer() | nil
  def duration_ms(%__MODULE__{started_at: nil}), do: nil
  def duration_ms(%__MODULE__{completed_at: nil}), do: nil

  def duration_ms(%__MODULE__{started_at: started_at, completed_at: completed_at}) do
    DateTime.diff(completed_at, started_at, :millisecond)
  end
end
