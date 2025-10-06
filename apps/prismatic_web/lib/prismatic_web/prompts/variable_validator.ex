defmodule PrismaticWeb.Prompts.VariableValidator do
  @moduledoc """
  Variable validation and type coercion for the Prompt Hub system.

  This module validates and coerces variable values according to their type
  specifications, applies default values, and provides comprehensive error
  messages for form display.

  ## Supported Types

  - `string` - Text string
  - `text` - Multi-line text (same as string for validation)
  - `int` - Integer number
  - `float` - Floating point number
  - `bool` - Boolean (true/false)
  - `date` - Date in ISO format (YYYY-MM-DD)
  - `datetime` - DateTime in ISO format
  - `enum(A,B,C)` - Enumeration with specific values
  - `list[string]` - List of strings
  - `list[int]` - List of integers
  - `json` - JSON object/array

  ## Validation Process

  1. **Required Field Check**: Verify all required variables are provided
  2. **Type Coercion**: Convert string inputs to appropriate types
  3. **Value Validation**: Validate values against type constraints
  4. **Default Application**: Apply default values for missing optional fields
  5. **Error Collection**: Collect all validation errors for display

  ## Examples

      # Valid integer coercion
      iex> spec = %{"type" => "int", "required" => true}
      iex> VariableValidator.validate_value("42", spec)
      {:ok, 42}

      # Invalid integer
      iex> spec = %{"type" => "int", "required" => true}
      iex> VariableValidator.validate_value("not_a_number", spec)
      {:error, "must be a valid integer"}

      # Enum validation
      iex> spec = %{"type" => "enum", "enum_values" => ["red", "green", "blue"]}
      iex> VariableValidator.validate_value("red", spec)
      {:ok, "red"}

  """

  @type variable_spec :: map()
  @type validation_result :: {:ok, map()} | {:error, map()}
  @type value_result :: {:ok, any()} | {:error, String.t()}

  @doc """
  Validates a complete set of variables against their specifications.

  Takes a map of variable specifications (from VariableParser) and a map of
  provided values, then validates each value according to its specification.

  ## Examples

      iex> specs = %{
      ...>   "NAME" => %{"type" => "string", "required" => true},
      ...>   "AGE" => %{"type" => "int", "required" => false, "default" => 25}
      ...> }
      iex> values = %{"NAME" => "John"}
      iex> VariableValidator.validate_variables(specs, values)
      {:ok, %{"NAME" => "John", "AGE" => 25}}

      iex> specs = %{"NAME" => %{"type" => "string", "required" => true}}
      iex> values = %{}
      iex> VariableValidator.validate_variables(specs, values)
      {:error, %{"NAME" => "is required"}}

  """
  @spec validate_variables(map(), map()) :: validation_result()
  def validate_variables(variable_specs, provided_values) when is_map(variable_specs) and is_map(provided_values) do
    # Normalize keys to strings
    normalized_values = normalize_keys(provided_values)

    # Validate each variable
    {validated_values, errors} =
      variable_specs
      |> Enum.reduce({%{}, %{}}, fn {var_name, spec}, {values_acc, errors_acc} ->
        case validate_single_variable(var_name, spec, normalized_values) do
          {:ok, value} ->
            {Map.put(values_acc, var_name, value), errors_acc}

          {:error, error_message} ->
            {values_acc, Map.put(errors_acc, var_name, error_message)}
        end
      end)

    case errors do
      empty when map_size(empty) == 0 -> {:ok, validated_values}
      _ -> {:error, errors}
    end
  end

  def validate_variables(_, _), do: {:error, %{"_form" => "Invalid input format"}}

  @doc """
  Validates a single variable value against its specification.

  ## Examples

      iex> spec = %{"type" => "int", "required" => true}
      iex> VariableValidator.validate_value("42", spec)
      {:ok, 42}

      iex> spec = %{"type" => "bool", "required" => true}
      iex> VariableValidator.validate_value("true", spec)
      {:ok, true}

  """
  @spec validate_value(any(), variable_spec()) :: value_result()
  def validate_value(value, spec) when is_map(spec) do
    type = Map.get(spec, "type", "string")

    case coerce_value(value, type, spec) do
      {:ok, coerced_value} ->
        validate_constraints(coerced_value, type, spec)

      {:error, _} = error ->
        error
    end
  end

  def validate_value(_, _), do: {:error, "Invalid specification format"}

  @doc """
  Applies default values to missing variables.

  Takes variable specifications and current values, then adds default values
  for any missing optional variables.

  ## Examples

      iex> specs = %{
      ...>   "NAME" => %{"type" => "string", "required" => true},
      ...>   "COUNT" => %{"type" => "int", "default" => 10}
      ...> }
      iex> values = %{"NAME" => "John"}
      iex> VariableValidator.apply_defaults(specs, values)
      %{"NAME" => "John", "COUNT" => 10}

  """
  @spec apply_defaults(map(), map()) :: map()
  def apply_defaults(variable_specs, values) when is_map(variable_specs) and is_map(values) do
    variable_specs
    |> Enum.reduce(values, fn {var_name, spec}, acc ->
      if Map.has_key?(acc, var_name) do
        acc
      else
        case Map.get(spec, "default") do
          nil -> acc
          default_value -> Map.put(acc, var_name, default_value)
        end
      end
    end)
  end

  def apply_defaults(_, values), do: values

  @doc """
  Checks if all required variables are provided.

  ## Examples

      iex> specs = %{
      ...>   "NAME" => %{"required" => true},
      ...>   "AGE" => %{"required" => false}
      ...> }
      iex> values = %{"NAME" => "John"}
      iex> VariableValidator.check_required(specs, values)
      :ok

      iex> specs = %{"NAME" => %{"required" => true}}
      iex> values = %{}
      iex> VariableValidator.check_required(specs, values)
      {:error, ["NAME"]}

  """
  @spec check_required(map(), map()) :: :ok | {:error, [String.t()]}
  def check_required(variable_specs, values) when is_map(variable_specs) and is_map(values) do
    missing_required =
      variable_specs
      |> Enum.filter(fn {var_name, spec} ->
        Map.get(spec, "required", false) and not Map.has_key?(values, var_name)
      end)
      |> Enum.map(fn {var_name, _spec} -> var_name end)

    case missing_required do
      [] -> :ok
      missing -> {:error, missing}
    end
  end

  def check_required(_, _), do: {:error, ["Invalid input format"]}

  # Private functions

  defp validate_single_variable(var_name, spec, provided_values) do
    required = Map.get(spec, "required", false)

    case Map.get(provided_values, var_name) do
      nil ->
        if required do
          {:error, "is required"}
        else
          # Apply default value if available
          case Map.get(spec, "default") do
            nil -> {:ok, nil}
            default -> {:ok, default}
          end
        end

      value ->
        validate_value(value, spec)
    end
  end

  defp normalize_keys(map) when is_map(map) do
    map
    |> Enum.into(%{}, fn {key, value} -> {to_string(key), value} end)
  end

  defp coerce_value(value, type, spec) do
    case type do
      "string" -> coerce_string(value)
      "text" -> coerce_string(value)
      "int" -> coerce_integer(value)
      "float" -> coerce_float(value)
      "bool" -> coerce_boolean(value)
      "date" -> coerce_date(value)
      "datetime" -> coerce_datetime(value)
      "enum" -> coerce_enum(value, spec)
      "list[string]" -> coerce_list_string(value)
      "list[int]" -> coerce_list_integer(value)
      "json" -> coerce_json(value)
      _ -> {:error, "unsupported type: #{type}"}
    end
  end

  defp coerce_string(value) when is_binary(value), do: {:ok, value}
  defp coerce_string(value), do: {:ok, to_string(value)}

  defp coerce_integer(value) when is_integer(value), do: {:ok, value}
  defp coerce_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> {:ok, int}
      _ -> {:error, "must be a valid integer"}
    end
  end
  defp coerce_integer(_), do: {:error, "must be a valid integer"}

  defp coerce_float(value) when is_float(value), do: {:ok, value}
  defp coerce_float(value) when is_integer(value), do: {:ok, value * 1.0}
  defp coerce_float(value) when is_binary(value) do
    case Float.parse(value) do
      {float, ""} -> {:ok, float}
      _ -> {:error, "must be a valid number"}
    end
  end
  defp coerce_float(_), do: {:error, "must be a valid number"}

  defp coerce_boolean(value) when is_boolean(value), do: {:ok, value}
  defp coerce_boolean(value) when is_binary(value) do
    case String.downcase(String.trim(value)) do
      "true" -> {:ok, true}
      "false" -> {:ok, false}
      "1" -> {:ok, true}
      "0" -> {:ok, false}
      "yes" -> {:ok, true}
      "no" -> {:ok, false}
      "on" -> {:ok, true}
      "off" -> {:ok, false}
      _ -> {:error, "must be true or false"}
    end
  end
  defp coerce_boolean(_), do: {:error, "must be true or false"}

  defp coerce_date(value) when is_binary(value) do
    case Date.from_iso8601(String.trim(value)) do
      {:ok, date} -> {:ok, Date.to_iso8601(date)}
      {:error, _} -> {:error, "must be a valid date in YYYY-MM-DD format"}
    end
  end
  defp coerce_date(_), do: {:error, "must be a valid date in YYYY-MM-DD format"}

  defp coerce_datetime(value) when is_binary(value) do
    case DateTime.from_iso8601(String.trim(value)) do
      {:ok, datetime, _offset} -> {:ok, DateTime.to_iso8601(datetime)}
      {:error, _} -> {:error, "must be a valid datetime in ISO 8601 format"}
    end
  end
  defp coerce_datetime(_), do: {:error, "must be a valid datetime in ISO 8601 format"}

  defp coerce_enum(value, spec) when is_binary(value) do
    enum_values = Map.get(spec, "enum_values", [])
    trimmed_value = String.trim(value)

    if trimmed_value in enum_values do
      {:ok, trimmed_value}
    else
      {:error, "must be one of: #{Enum.join(enum_values, ", ")}"}
    end
  end
  defp coerce_enum(_, spec) do
    enum_values = Map.get(spec, "enum_values", [])
    {:error, "must be one of: #{Enum.join(enum_values, ", ")}"}
  end

  defp coerce_list_string(value) when is_list(value) do
    if Enum.all?(value, &is_binary/1) do
      {:ok, value}
    else
      {:error, "all list elements must be strings"}
    end
  end
  defp coerce_list_string(value) when is_binary(value) do
    try do
      case Jason.decode(value) do
        {:ok, list} when is_list(list) ->
          if Enum.all?(list, &is_binary/1) do
            {:ok, list}
          else
            {:error, "all list elements must be strings"}
          end
        {:ok, _} -> {:error, "must be a JSON array of strings"}
        {:error, _} -> {:error, "must be a valid JSON array"}
      end
    rescue
      _ -> {:error, "must be a valid JSON array"}
    end
  end
  defp coerce_list_string(_), do: {:error, "must be a list of strings"}

  defp coerce_list_integer(value) when is_list(value) do
    if Enum.all?(value, &is_integer/1) do
      {:ok, value}
    else
      {:error, "all list elements must be integers"}
    end
  end
  defp coerce_list_integer(value) when is_binary(value) do
    try do
      case Jason.decode(value) do
        {:ok, list} when is_list(list) ->
          if Enum.all?(list, &is_integer/1) do
            {:ok, list}
          else
            {:error, "all list elements must be integers"}
          end
        {:ok, _} -> {:error, "must be a JSON array of integers"}
        {:error, _} -> {:error, "must be a valid JSON array"}
      end
    rescue
      _ -> {:error, "must be a valid JSON array"}
    end
  end
  defp coerce_list_integer(_), do: {:error, "must be a list of integers"}

  defp coerce_json(value) when is_binary(value) do
    try do
      case Jason.decode(value) do
        {:ok, parsed} -> {:ok, parsed}
        {:error, _} -> {:error, "must be valid JSON"}
      end
    rescue
      _ -> {:error, "must be valid JSON"}
    end
  end
  defp coerce_json(value) when is_map(value) or is_list(value), do: {:ok, value}
  defp coerce_json(_), do: {:error, "must be valid JSON"}

  defp validate_constraints(value, type, spec) do
    # Additional constraint validation can be added here
    # For now, we just return the coerced value
    case type do
      "string" -> validate_string_constraints(value, spec)
      "text" -> validate_string_constraints(value, spec)
      "int" -> validate_number_constraints(value, spec)
      "float" -> validate_number_constraints(value, spec)
      _ -> {:ok, value}
    end
  end

  defp validate_string_constraints(value, spec) when is_binary(value) do
    cond do
      Map.has_key?(spec, "min_length") and String.length(value) < Map.get(spec, "min_length") ->
        {:error, "must be at least #{Map.get(spec, "min_length")} characters long"}

      Map.has_key?(spec, "max_length") and String.length(value) > Map.get(spec, "max_length") ->
        {:error, "must be at most #{Map.get(spec, "max_length")} characters long"}

      true ->
        {:ok, value}
    end
  end
  defp validate_string_constraints(value, _spec), do: {:ok, value}

  defp validate_number_constraints(value, spec) when is_number(value) do
    cond do
      Map.has_key?(spec, "min") and value < Map.get(spec, "min") ->
        {:error, "must be at least #{Map.get(spec, "min")}"}

      Map.has_key?(spec, "max") and value > Map.get(spec, "max") ->
        {:error, "must be at most #{Map.get(spec, "max")}"}

      true ->
        {:ok, value}
    end
  end
  defp validate_number_constraints(value, _spec), do: {:ok, value}

  # INTEGRATION_SEAM: External systems can extend this module to support additional
  # validation rules or custom type coercion by implementing custom validators.
end
