defmodule PrismaticWeb.Ops.PsychologicalOps.ParameterValidation do
  @moduledoc """
  Parameter validation for Psychological Operations.
  
  Ensures all operation parameters meet strict validation requirements
  before execution to prevent misuse and ensure data integrity.
  """

  @doc """
  Validate parameters against operation specification.
  """
  @spec validate([map()], map()) :: :ok | {:error, [String.t()]}
  def validate(param_specs, provided_params) do
    errors =
      param_specs
      |> Enum.reduce([], fn spec, acc ->
        case validate_parameter(spec, provided_params) do
          :ok -> acc
          {:error, error} -> [error | acc]
        end
      end)
      |> Enum.reverse()

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  # Private validation functions

  defp validate_parameter(spec, params) do
    param_name = spec.name
    param_value = Map.get(params, param_name)

    cond do
      spec.required and is_nil(param_value) ->
        {:error, "Required parameter missing: #{param_name}"}

      is_nil(param_value) ->
        :ok

      true ->
        validate_type_and_constraints(param_name, param_value, spec)
    end
  end

  defp validate_type_and_constraints(name, value, spec) do
    with :ok <- validate_type(name, value, spec.type),
         :ok <- validate_constraints(name, value, spec.validation) do
      :ok
    end
  end

  defp validate_type(_name, value, :string) when is_binary(value), do: :ok
  defp validate_type(_name, value, :integer) when is_integer(value), do: :ok
  defp validate_type(_name, value, :float) when is_float(value), do: :ok
  defp validate_type(_name, value, :boolean) when is_boolean(value), do: :ok
  defp validate_type(_name, value, :list) when is_list(value), do: :ok
  defp validate_type(_name, value, :map) when is_map(value), do: :ok
  defp validate_type(_name, value, :atom) when is_atom(value), do: :ok

  defp validate_type(name, _value, type) do
    {:error, "Invalid type for #{name}: expected #{type}"}
  end

  defp validate_constraints(_name, _value, []), do: :ok

  defp validate_constraints(name, value, [{:min, min} | rest]) when is_number(value) do
    if value >= min do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must be >= #{min}"}
    end
  end

  defp validate_constraints(name, value, [{:max, max} | rest]) when is_number(value) do
    if value <= max do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must be <= #{max}"}
    end
  end

  defp validate_constraints(name, value, [{:min_length, min} | rest])
       when is_binary(value) do
    if String.length(value) >= min do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must have length >= #{min}"}
    end
  end

  defp validate_constraints(name, value, [{:max_length, max} | rest])
       when is_binary(value) do
    if String.length(value) <= max do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must have length <= #{max}"}
    end
  end

  defp validate_constraints(name, value, [{:min_items, min} | rest]) when is_list(value) do
    if length(value) >= min do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must have at least #{min} items"}
    end
  end

  defp validate_constraints(name, value, [{:max_items, max} | rest]) when is_list(value) do
    if length(value) <= max do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must have at most #{max} items"}
    end
  end

  defp validate_constraints(name, value, [{:enum, allowed} | rest]) when is_atom(value) do
    if value in allowed do
      validate_constraints(name, value, rest)
    else
      {:error, "#{name} must be one of: #{inspect(allowed)}"}
    end
  end

  defp validate_constraints(name, value, [_constraint | rest]) do
    validate_constraints(name, value, rest)
  end
end
