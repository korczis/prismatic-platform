defmodule AIAD.ExecutionPlan.Test do
  @moduledoc """
  Execution Plan test structure.

  Defines testing requirements and specifications.
  """

  @derive {Jason.Encoder,
           only: [:type, :description, :test_file, :test_cases, :coverage_requirements]}

  defstruct [
    :type,
    :description,
    :test_file,
    :test_cases,
    :coverage_requirements
  ]

  @type test_type :: :unit | :integration | :property | :e2e

  @type t :: %__MODULE__{
          type: test_type(),
          description: String.t(),
          test_file: String.t(),
          test_cases: [String.t()],
          coverage_requirements: map()
        }

  @valid_types [:unit, :integration, :property, :e2e]

  @doc """
  Create a new test structure from attributes.
  """
  def new(attrs) when is_map(attrs) do
    test = %__MODULE__{
      type: parse_type(attrs["type"]),
      description: attrs["description"] || "",
      test_file: attrs["test_file"] || "",
      test_cases: normalize_test_cases(attrs["test_cases"] || []),
      coverage_requirements: attrs["coverage_requirements"] || %{}
    }

    {:ok, test}
  end

  @doc """
  Validate test structure.
  """
  def validate(%__MODULE__{} = test) do
    with :ok <- validate_type(test.type),
         :ok <- validate_description(test.description),
         :ok <- validate_test_file(test.test_file),
         :ok <- validate_test_cases(test.test_cases),
         :ok <- validate_coverage_requirements(test.coverage_requirements) do
      :ok
    end
  end

  # Private functions

  defp parse_type(type) when is_binary(type) do
    case type do
      "unit" -> :unit
      "integration" -> :integration
      "property" -> :property
      "e2e" -> :e2e
      _ -> :unknown
    end
  end

  defp parse_type(type) when is_atom(type), do: type
  defp parse_type(_), do: :unknown

  defp normalize_test_cases(cases) when is_list(cases), do: Enum.map(cases, &to_string/1)
  defp normalize_test_cases(_), do: []

  defp validate_type(type) when type in @valid_types, do: :ok
  defp validate_type(_), do: {:error, "type must be one of: #{inspect(@valid_types)}"}

  defp validate_description(description) when is_binary(description), do: :ok
  defp validate_description(_), do: {:error, "description must be a string"}

  defp validate_test_file(test_file) when is_binary(test_file), do: :ok
  defp validate_test_file(_), do: {:error, "test_file must be a string"}

  defp validate_test_cases(cases) when is_list(cases) do
    if Enum.all?(cases, &is_binary/1) do
      :ok
    else
      {:error, "test_cases must be a list of strings"}
    end
  end

  defp validate_test_cases(_), do: {:error, "test_cases must be a list"}

  defp validate_coverage_requirements(requirements) when is_map(requirements), do: :ok
  defp validate_coverage_requirements(_), do: {:error, "coverage_requirements must be a map"}
end
