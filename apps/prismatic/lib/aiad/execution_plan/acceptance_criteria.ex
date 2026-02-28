defmodule AIAD.ExecutionPlan.AcceptanceCriteria do
  @moduledoc """
  Execution Plan acceptance criteria structure.

  Defines the requirements that must be met for successful completion.
  """

  @derive {Jason.Encoder,
           only: [:priority, :description, :verification_method, :success_criteria]}

  defstruct [
    :priority,
    :description,
    :verification_method,
    :success_criteria
  ]

  @type priority :: :must | :should | :could

  @type t :: %__MODULE__{
          priority: priority(),
          description: String.t(),
          verification_method: String.t(),
          success_criteria: map()
        }

  @valid_priorities [:must, :should, :could]

  @doc """
  Create a new acceptance criteria structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    criteria = %__MODULE__{
      priority: parse_priority(attrs["priority"]),
      description: attrs["description"] || "",
      verification_method: attrs["verification_method"] || "manual",
      success_criteria: attrs["success_criteria"] || %{}
    }

    {:ok, criteria}
  end

  @doc """
  Validate acceptance criteria structure.
  """
  def validate(%__MODULE__{} = criteria) do
    with :ok <- validate_priority(criteria.priority),
         :ok <- validate_description(criteria.description),
         :ok <- validate_verification_method(criteria.verification_method),
         :ok <- validate_success_criteria(criteria.success_criteria) do
      :ok
    end
  end

  # Private functions

  defp parse_priority(priority) when is_binary(priority) do
    case priority do
      "must" -> :must
      "should" -> :should
      "could" -> :could
      _ -> :unknown
    end
  end

  defp parse_priority(priority) when is_atom(priority), do: priority
  defp parse_priority(_), do: :unknown

  defp validate_priority(priority) when priority in @valid_priorities, do: :ok

  defp validate_priority(_),
    do: {:error, "priority must be one of: #{inspect(@valid_priorities)}"}

  defp validate_description(description)
       when is_binary(description) and byte_size(description) > 0, do: :ok

  defp validate_description(_), do: {:error, "description must be a non-empty string"}

  defp validate_verification_method(method) when is_binary(method), do: :ok
  defp validate_verification_method(_), do: {:error, "verification_method must be a string"}

  defp validate_success_criteria(criteria) when is_map(criteria), do: :ok
  defp validate_success_criteria(_), do: {:error, "success_criteria must be a map"}
end
