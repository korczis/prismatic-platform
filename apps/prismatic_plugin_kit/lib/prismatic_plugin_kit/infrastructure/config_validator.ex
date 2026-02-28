defmodule PrismaticPluginKit.Infrastructure.ConfigValidator do
  @moduledoc """
  Configuration validation for plugin configurations.

  Validates plugin configuration against schema definitions to ensure
  type safety, required fields, defaults, and constraints are properly
  handled before plugin initialization.

  ## Schema Format

  Configuration schemas are maps where keys are field names and values
  are type specifications with constraints:

      %{
        api_key: {:string, required: true},
        timeout: {:integer, default: 30_000, min: 1000, max: 60_000},
        base_url: {:string, default: "https://api.example.com"},
        enabled: {:boolean, default: true},
        retry_count: {:integer, default: 3, min: 0, max: 10}
      }

  ## Type Specifications

  ### Basic Types
  - `:string` - String values
  - `:integer` - Integer values
  - `:float` - Float values
  - `:boolean` - Boolean values (true/false)
  - `:atom` - Atom values

  ### Constraints
  - `required: true` - Field must be present
  - `default: value` - Default value if not provided
  - `min: value` - Minimum value (numbers)
  - `max: value` - Maximum value (numbers)
  - `in: [values]` - Value must be in list
  - `regex: ~r/pattern/` - String must match regex

  ## Examples

      # Valid configuration
      config = %{
        api_key: "sk-123456",
        timeout: 5000,
        enabled: true
      }

      schema = %{
        api_key: {:string, required: true},
        timeout: {:integer, default: 30_000, min: 1000},
        enabled: {:boolean, default: false}
      }

      {:ok, validated} = ConfigValidator.validate(config, schema)
      #=> {:ok, %{api_key: "sk-123456", timeout: 5000, enabled: true}}

      # Invalid configuration
      invalid_config = %{timeout: "invalid"}

      {:error, errors} = ConfigValidator.validate(invalid_config, schema)
      #=> {:error, [
      #     {:missing_required_field, :api_key},
      #     {:invalid_type, :timeout, "invalid", :integer}
      #   ]}

  ## Validation Process

  1. **Required Fields** - Check all required fields are present
  2. **Type Validation** - Verify each field matches expected type
  3. **Constraints** - Apply min/max/in/regex constraints
  4. **Defaults** - Apply default values for missing optional fields
  5. **Result** - Return validated config or list of errors

  ## Error Types

  - `{:missing_required_field, field}` - Required field not present
  - `{:invalid_type, field, value, expected_type}` - Type mismatch
  - `{:constraint_violation, field, constraint, value}` - Constraint failed
  - `{:unknown_field, field}` - Field not in schema (optional validation)
  """

  @type field_name :: atom()
  @type field_type :: :string | :integer | :float | :boolean | :atom
  @type constraint ::
          {:required, boolean()}
          | {:default, term()}
          | {:min, number()}
          | {:max, number()}
          | {:in, [term()]}
          | {:regex, Regex.t()}

  @type field_spec :: {field_type(), [constraint()]} | field_type()
  @type schema :: %{field_name() => field_spec()}
  @type config :: map()
  @type validated_config :: map()

  @type validation_error ::
          {:missing_required_field, field_name()}
          | {:invalid_type, field_name(), term(), field_type()}
          | {:constraint_violation, field_name(), atom(), term()}
          | {:unknown_field, field_name()}

  @doc """
  Validate configuration against schema.

  ## Parameters

  - `config` - Configuration map to validate
  - `schema` - Schema definition map
  - `opts` - Validation options

  ## Options

  - `:strict` - Reject unknown fields not in schema (default: false)
  - `:coerce` - Attempt type coercion (default: true)

  ## Returns

  - `{:ok, validated_config}` - Validation successful
  - `{:error, [validation_error()]}` - Validation failed with errors

  ## Examples

      schema = %{
        name: {:string, required: true},
        port: {:integer, default: 4000, min: 1024, max: 65535}
      }

      # Valid config
      ConfigValidator.validate(%{name: "myapp", port: 8080}, schema)
      #=> {:ok, %{name: "myapp", port: 8080}}

      # Config with defaults applied
      ConfigValidator.validate(%{name: "myapp"}, schema)
      #=> {:ok, %{name: "myapp", port: 4000}}

      # Invalid config
      ConfigValidator.validate(%{port: "invalid"}, schema)
      #=> {:error, [
      #     {:missing_required_field, :name},
      #     {:invalid_type, :port, "invalid", :integer}
      #   ]}
  """
  @spec validate(config(), schema(), keyword()) ::
          {:ok, validated_config()} | {:error, [validation_error()]}
  def validate(config, schema, opts \\ []) when is_map(config) and is_map(schema) do
    strict = Keyword.get(opts, :strict, false)
    coerce = Keyword.get(opts, :coerce, true)

    with {:ok, normalized_config} <- normalize_config(config, coerce),
         {:ok, validated_config} <- validate_fields(normalized_config, schema),
         {:ok, final_config} <- apply_defaults(validated_config, schema),
         {:ok, result} <- check_unknown_fields(final_config, schema, strict) do
      {:ok, result}
    else
      {:error, errors} when is_list(errors) -> {:error, errors}
      {:error, error} -> {:error, [error]}
    end
  end

  @doc """
  Validate a single field value against its specification.

  ## Examples

      ConfigValidator.validate_field(:port, 8080, {:integer, min: 1024})
      #=> {:ok, 8080}

      ConfigValidator.validate_field(:port, "8080", {:integer, min: 1024}, coerce: true)
      #=> {:ok, 8080}

      ConfigValidator.validate_field(:port, 0, {:integer, min: 1024})
      #=> {:error, {:constraint_violation, :port, :min, 0}}
  """
  @spec validate_field(field_name(), term(), field_spec(), keyword()) ::
          {:ok, term()} | {:error, validation_error()}
  def validate_field(field, value, spec, opts \\ []) do
    coerce = Keyword.get(opts, :coerce, true)

    {type, constraints} = parse_field_spec(spec)

    with {:ok, typed_value} <- validate_type(field, value, type, coerce),
         {:ok, final_value} <- validate_constraints(field, typed_value, constraints) do
      {:ok, final_value}
    end
  end

  ## Private Functions

  defp normalize_config(config, false), do: {:ok, config}

  defp normalize_config(config, true) do
    # Convert string keys to atoms if possible
    normalized =
      config
      |> Enum.map(fn
        {key, value} when is_binary(key) ->
          try do
            {String.to_existing_atom(key), value}
          rescue
            ArgumentError -> {key, value}
          end

        {key, value} ->
          {key, value}
      end)
      |> Enum.into(%{})

    {:ok, normalized}
  end

  defp validate_fields(config, schema) do
    errors =
      schema
      |> Enum.reduce([], fn {field, spec}, acc ->
        {_type, constraints} = parse_field_spec(spec)
        required = get_constraint(constraints, :required, false)

        case Map.get(config, field) do
          nil when required ->
            [{:missing_required_field, field} | acc]

          nil ->
            acc

          value ->
            case validate_field(field, value, spec) do
              {:ok, _} -> acc
              {:error, error} -> [error | acc]
            end
        end
      end)
      |> Enum.reverse()

    if errors == [] do
      {:ok, config}
    else
      {:error, errors}
    end
  end

  defp apply_defaults(config, schema) do
    defaults =
      schema
      |> Enum.reduce(config, fn {field, spec}, acc ->
        {_type, constraints} = parse_field_spec(spec)

        case get_constraint(constraints, :default) do
          nil -> acc
          default_value -> Map.put_new(acc, field, default_value)
        end
      end)

    {:ok, defaults}
  end

  defp check_unknown_fields(config, _schema, false), do: {:ok, config}

  defp check_unknown_fields(config, schema, true) do
    known_fields = MapSet.new(Map.keys(schema))
    config_fields = MapSet.new(Map.keys(config))
    unknown_fields = MapSet.difference(config_fields, known_fields)

    if MapSet.size(unknown_fields) == 0 do
      {:ok, config}
    else
      errors =
        unknown_fields
        |> MapSet.to_list()
        |> Enum.map(&{:unknown_field, &1})

      {:error, errors}
    end
  end

  defp parse_field_spec({type, constraints}) when is_list(constraints) do
    {type, constraints}
  end

  defp parse_field_spec({type, constraint}) when is_tuple(constraint) do
    {type, [constraint]}
  end

  defp parse_field_spec(type) when is_atom(type) do
    {type, []}
  end

  defp validate_type(field, value, expected_type, coerce) do
    case {value, expected_type, coerce} do
      # Exact type matches
      {value, :string, _} when is_binary(value) ->
        {:ok, value}

      {value, :integer, _} when is_integer(value) ->
        {:ok, value}

      {value, :float, _} when is_float(value) ->
        {:ok, value}

      {value, :boolean, _} when is_boolean(value) ->
        {:ok, value}

      {value, :atom, _} when is_atom(value) ->
        {:ok, value}

      # Coercion attempts
      {value, :string, true} when not is_binary(value) ->
        try do
          {:ok, to_string(value)}
        rescue
          _ -> {:error, {:invalid_type, field, value, :string}}
        end

      {value, :integer, true} when is_binary(value) ->
        case Integer.parse(value) do
          {int_val, ""} -> {:ok, int_val}
          _ -> {:error, {:invalid_type, field, value, :integer}}
        end

      {value, :integer, true} when is_float(value) ->
        {:ok, trunc(value)}

      {value, :float, true} when is_integer(value) ->
        {:ok, value * 1.0}

      {value, :float, true} when is_binary(value) ->
        case Float.parse(value) do
          {float_val, ""} -> {:ok, float_val}
          _ -> {:error, {:invalid_type, field, value, :float}}
        end

      {value, :boolean, true} when is_binary(value) ->
        case String.downcase(value) do
          val when val in ["true", "1", "yes", "on"] -> {:ok, true}
          val when val in ["false", "0", "no", "off"] -> {:ok, false}
          _ -> {:error, {:invalid_type, field, value, :boolean}}
        end

      {value, :atom, true} when is_binary(value) ->
        try do
          {:ok, String.to_existing_atom(value)}
        rescue
          ArgumentError ->
            # Only allow known atoms for configuration values
            {:error, {:invalid_atom, field, value}}
        end

      # Type mismatch
      {value, expected_type, _} ->
        {:error, {:invalid_type, field, value, expected_type}}
    end
  end

  defp validate_constraints(field, value, constraints) do
    Enum.reduce_while(constraints, {:ok, value}, fn
      {:required, _}, acc ->
        {:cont, acc}

      {:default, _}, acc ->
        {:cont, acc}

      {:min, min_val}, {:ok, value} when is_number(value) ->
        if value >= min_val do
          {:cont, {:ok, value}}
        else
          {:halt, {:error, {:constraint_violation, field, :min, value}}}
        end

      {:max, max_val}, {:ok, value} when is_number(value) ->
        if value <= max_val do
          {:cont, {:ok, value}}
        else
          {:halt, {:error, {:constraint_violation, field, :max, value}}}
        end

      {:in, valid_values}, {:ok, value} ->
        if value in valid_values do
          {:cont, {:ok, value}}
        else
          {:halt, {:error, {:constraint_violation, field, :in, value}}}
        end

      {:regex, pattern}, {:ok, value} when is_binary(value) ->
        if Regex.match?(pattern, value) do
          {:cont, {:ok, value}}
        else
          {:halt, {:error, {:constraint_violation, field, :regex, value}}}
        end

      _constraint, acc ->
        {:cont, acc}
    end)
  end

  defp get_constraint(constraints, key, default \\ nil) do
    case Enum.find(constraints, fn
           {^key, _} -> true
           _ -> false
         end) do
      {^key, value} -> value
      nil -> default
    end
  end
end
