defmodule PrismaticWeb.Prompts.VariableParser do
  @moduledoc """
  Variable extraction parser for the Prompt Hub system.

  This module safely extracts `{{VARIABLE}}` placeholders from prompt text,
  validates types, and normalizes variable specifications to canonical format.

  ## Supported Variable Patterns

  - `{{NAME}}` - Simple variable (defaults to string type, required)
  - `{{NAME:TYPE}}` - Typed variable
  - `{{NAME:TYPE=DEFAULT}}` - Typed variable with default value

  ## Supported Types

  - `string` - Text string (default)
  - `text` - Multi-line text
  - `int` - Integer number
  - `float` - Floating point number
  - `bool` - Boolean (true/false)
  - `date` - Date in ISO format (YYYY-MM-DD)
  - `datetime` - DateTime in ISO format
  - `enum(A,B,C)` - Enumeration with specific values
  - `list[string]` - List of strings
  - `list[int]` - List of integers
  - `json` - JSON object/array

  ## Canonical Variable Format

  Variables are normalized to this format:

      %{
        "name" => "variable_name",
        "type" => "string",
        "required" => true,
        "default" => nil,
        "description" => "Auto-generated description",
        "enum_values" => nil  # Only for enum types
      }

  ## Security

  This parser only extracts variable definitions and does not execute any code.
  All extracted content is treated as data, never as executable code.
  """

  @type variable_spec :: %{
          String.t() => %{
            String.t() => any()
          }
        }

  @type parse_result :: {:ok, variable_spec()} | {:error, String.t()}

  # Regex pattern as specified in requirements
  @variable_regex ~r/\{\{\s*([A-Z0-9_\.]+)(?::([a-zA-Z0-9_\[\]]+(?:\([^\)]*\))?))?(?:\s*=\s*([^}]+))?\s*\}\}/

  @valid_types [
    "string",
    "text",
    "int",
    "float",
    "bool",
    "date",
    "datetime",
    "json"
  ]

  @doc """
  Extracts and parses all variables from a prompt body.

  Returns a map of variable specifications in canonical format.

  ## Examples

      iex> VariableParser.parse("Hello {{NAME}}")
      {:ok, %{"NAME" => %{"name" => "NAME", "type" => "string", "required" => true, ...}}}

      iex> VariableParser.parse("Age: {{AGE:int=25}}")
      {:ok, %{"AGE" => %{"name" => "AGE", "type" => "int", "required" => false, "default" => 25, ...}}}

      iex> VariableParser.parse("Status: {{STATUS:enum(active,inactive)}}")
      {:ok, %{"STATUS" => %{"name" => "STATUS", "type" => "enum", "enum_values" => ["active", "inactive"], ...}}}

  """
  @spec parse(String.t()) :: parse_result()
  def parse(body) when is_binary(body) do
    try do
      variables =
        @variable_regex
        |> Regex.scan(body, capture: :all_but_first)
        |> Enum.reduce(%{}, fn match, acc ->
          case parse_variable_match(match) do
            {:ok, var_name, var_spec} ->
              Map.put(acc, var_name, var_spec)

            {:error, reason} ->
              throw({:parse_error, reason})
          end
        end)

      {:ok, variables}
    catch
      {:parse_error, reason} -> {:error, reason}
    end
  end

  def parse(_), do: {:error, "Body must be a string"}

  @doc """
  Validates that all variables in a prompt body are well-formed.

  Returns `:ok` if all variables are valid, or `{:error, reason}` if any are malformed.

  ## Examples

      iex> VariableParser.validate("Hello {{NAME}}")
      :ok

      iex> VariableParser.validate("Invalid {{NAME:badtype}}")
      {:error, "Invalid type 'badtype' for variable 'NAME'"}

  """
  @spec validate(String.t()) :: :ok | {:error, String.t()}
  def validate(body) when is_binary(body) do
    case parse(body) do
      {:ok, _variables} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  def validate(_), do: {:error, "Body must be a string"}

  @doc """
  Extracts just the variable names from a prompt body.

  Returns a list of unique variable names found in the prompt.

  ## Examples

      iex> VariableParser.extract_names("Hello {{NAME}}, your age is {{AGE:int}}")
      ["NAME", "AGE"]

  """
  @spec extract_names(String.t()) :: [String.t()]
  def extract_names(body) when is_binary(body) do
    @variable_regex
    |> Regex.scan(body, capture: :all_but_first)
    |> Enum.map(fn [name | _] -> name end)
    |> Enum.uniq()
  end

  def extract_names(_), do: []

  @doc """
  Checks if a prompt body contains any variables.

  ## Examples

      iex> VariableParser.has_variables?("Hello {{NAME}}")
      true

      iex> VariableParser.has_variables?("Hello World")
      false

  """
  @spec has_variables?(String.t()) :: boolean()
  def has_variables?(body) when is_binary(body) do
    Regex.match?(@variable_regex, body)
  end

  def has_variables?(_), do: false

  # Private functions

  defp parse_variable_match([name]) do
    # Simple variable: {{NAME}}
    var_spec = create_variable_spec(name, "string", true, nil, nil)
    {:ok, name, var_spec}
  end

  defp parse_variable_match([name, type_spec]) do
    # Typed variable: {{NAME:TYPE}}
    case parse_type_spec(type_spec) do
      {:ok, type, enum_values} ->
        var_spec = create_variable_spec(name, type, true, nil, enum_values)
        {:ok, name, var_spec}

      {:error, reason} ->
        {:error, "Invalid type specification for variable '#{name}': #{reason}"}
    end
  end

  defp parse_variable_match([name, type_spec, default_value]) do
    # Variable with default: {{NAME:TYPE=DEFAULT}}
    case parse_type_spec(type_spec) do
      {:ok, type, enum_values} ->
        case parse_default_value(default_value, type, enum_values) do
          {:ok, parsed_default} ->
            var_spec = create_variable_spec(name, type, false, parsed_default, enum_values)
            {:ok, name, var_spec}

          {:error, reason} ->
            {:error, "Invalid default value for variable '#{name}': #{reason}"}
        end

      {:error, reason} ->
        {:error, "Invalid type specification for variable '#{name}': #{reason}"}
    end
  end

  defp parse_variable_match(_), do: {:error, "Malformed variable specification"}

  defp parse_type_spec(type_spec) do
    cond do
      type_spec in @valid_types ->
        {:ok, type_spec, nil}

      String.starts_with?(type_spec, "enum(") and String.ends_with?(type_spec, ")") ->
        parse_enum_type(type_spec)

      String.starts_with?(type_spec, "list[") and String.ends_with?(type_spec, "]") ->
        parse_list_type(type_spec)

      true ->
        {:error, "Unknown type '#{type_spec}'"}
    end
  end

  defp parse_enum_type(type_spec) do
    # Extract enum values from enum(A,B,C)
    case Regex.run(~r/^enum\(([^\)]+)\)$/, type_spec, capture: :all_but_first) do
      [values_str] ->
        values =
          values_str
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))

        if Enum.empty?(values) do
          {:error, "Enum must have at least one value"}
        else
          {:ok, "enum", values}
        end

      nil ->
        {:error, "Malformed enum specification"}
    end
  end

  defp parse_list_type(type_spec) do
    # Extract list element type from list[TYPE]
    case Regex.run(~r/^list\[([^\]]+)\]$/, type_spec, capture: :all_but_first) do
      [element_type] ->
        if element_type in ["string", "int"] do
          {:ok, "list[#{element_type}]", nil}
        else
          {:error, "Unsupported list element type '#{element_type}'"}
        end

      nil ->
        {:error, "Malformed list specification"}
    end
  end

  defp parse_default_value(value_str, type, enum_values) do
    trimmed = String.trim(value_str)

    case type do
      "string" -> {:ok, trimmed}
      "text" -> {:ok, trimmed}
      "int" -> parse_int_default(trimmed)
      "float" -> parse_float_default(trimmed)
      "bool" -> parse_bool_default(trimmed)
      "date" -> parse_date_default(trimmed)
      "datetime" -> parse_datetime_default(trimmed)
      "enum" -> parse_enum_default(trimmed, enum_values)
      "list[string]" -> parse_list_string_default(trimmed)
      "list[int]" -> parse_list_int_default(trimmed)
      "json" -> parse_json_default(trimmed)
      _ -> {:error, "Cannot parse default for type '#{type}'"}
    end
  end

  defp parse_int_default(value) do
    case Integer.parse(value) do
      {int, ""} -> {:ok, int}
      _ -> {:error, "Invalid integer value '#{value}'"}
    end
  end

  defp parse_float_default(value) do
    case Float.parse(value) do
      {float, ""} -> {:ok, float}
      _ -> {:error, "Invalid float value '#{value}'"}
    end
  end

  defp parse_bool_default(value) do
    case String.downcase(value) do
      "true" -> {:ok, true}
      "false" -> {:ok, false}
      _ -> {:error, "Invalid boolean value '#{value}' (must be 'true' or 'false')"}
    end
  end

  defp parse_date_default(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> {:ok, Date.to_iso8601(date)}
      {:error, _} -> {:error, "Invalid date format '#{value}' (expected YYYY-MM-DD)"}
    end
  end

  defp parse_datetime_default(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _offset} -> {:ok, DateTime.to_iso8601(datetime)}
      {:error, _} -> {:error, "Invalid datetime format '#{value}' (expected ISO 8601)"}
    end
  end

  defp parse_enum_default(value, enum_values) do
    if value in enum_values do
      {:ok, value}
    else
      {:error, "Value '#{value}' not in enum options: #{Enum.join(enum_values, ", ")}"}
    end
  end

  defp parse_list_string_default(value) do
    try do
      case Jason.decode(value) do
        {:ok, list} when is_list(list) ->
          if Enum.all?(list, &is_binary/1) do
            {:ok, list}
          else
            {:error, "All list elements must be strings"}
          end

        {:ok, _} ->
          {:error, "Default value must be a JSON array"}

        {:error, _} ->
          {:error, "Invalid JSON array format"}
      end
    rescue
      _ -> {:error, "Invalid JSON array format"}
    end
  end

  defp parse_list_int_default(value) do
    try do
      case Jason.decode(value) do
        {:ok, list} when is_list(list) ->
          if Enum.all?(list, &is_integer/1) do
            {:ok, list}
          else
            {:error, "All list elements must be integers"}
          end

        {:ok, _} ->
          {:error, "Default value must be a JSON array"}

        {:error, _} ->
          {:error, "Invalid JSON array format"}
      end
    rescue
      _ -> {:error, "Invalid JSON array format"}
    end
  end

  defp parse_json_default(value) do
    try do
      case Jason.decode(value) do
        {:ok, parsed} -> {:ok, parsed}
        {:error, _} -> {:error, "Invalid JSON format"}
      end
    rescue
      _ -> {:error, "Invalid JSON format"}
    end
  end

  defp create_variable_spec(name, type, required, default, enum_values) do
    %{
      "name" => name,
      "type" => type,
      "required" => required,
      "default" => default,
      "description" => generate_description(name, type),
      "enum_values" => enum_values
    }
  end

  defp generate_description(name, type) do
    base_name = name |> String.downcase() |> String.replace("_", " ")

    case type do
      "string" -> "Text value for #{base_name}"
      "text" -> "Multi-line text for #{base_name}"
      "int" -> "Integer value for #{base_name}"
      "float" -> "Decimal value for #{base_name}"
      "bool" -> "Boolean flag for #{base_name}"
      "date" -> "Date value for #{base_name}"
      "datetime" -> "Date and time value for #{base_name}"
      "enum" -> "Selection value for #{base_name}"
      "list[string]" -> "List of text values for #{base_name}"
      "list[int]" -> "List of integer values for #{base_name}"
      "json" -> "JSON data for #{base_name}"
      _ -> "Value for #{base_name}"
    end
  end

  # INTEGRATION_SEAM: External systems can extend this module to support additional variable types
  # or custom parsing logic by implementing the VariableParser.Extension behaviour.
end
