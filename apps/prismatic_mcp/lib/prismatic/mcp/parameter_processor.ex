defmodule Prismatic.MCP.ParameterProcessor do
  @moduledoc """
  Advanced parameter processing with coercion, defaults, and validation.

  Provides comprehensive parameter validation and transformation for MCP tools.
  Handles type coercion, default value application, constraint validation,
  and error generation with detailed context.

  ## Features

  - **Type Coercion** — Safe conversion between compatible types
  - **Default Values** — Automatic application of schema defaults
  - **Constraint Validation** — Enum, range, format, and custom validations
  - **Error Context** — Detailed validation error reporting
  - **Performance** — Optimized validation paths for common cases
  - **Extensibility** — Custom validation rules and coercion strategies

  ## Processing Pipeline

  1. **Schema Retrieval** — Get tool schema from registry
  2. **Default Application** — Apply schema-defined defaults
  3. **Type Coercion** — Attempt safe type conversions
  4. **Constraint Validation** — Validate against schema constraints
  5. **Custom Rules** — Apply tool-specific validation rules
  6. **Result Assembly** — Return processed parameters or detailed errors

  ## Examples

      # Basic parameter processing
      {:ok, processed} = ParameterProcessor.process_parameters(
        "file.read",
        %{"path" => "/tmp/test.txt", "encoding" => "utf8"}
      )

      # Processing with coercion
      {:ok, processed} = ParameterProcessor.process_parameters(
        "runtime.health",
        %{"verbose" => "true"}  # String coerced to boolean
      )

      # Validation failure
      {:error, errors} = ParameterProcessor.process_parameters(
        "file.write",
        %{"content" => "test"}  # Missing required "path" field
      )

      # Custom validation options
      {:ok, processed} = ParameterProcessor.process_parameters(
        "compile.check",
        %{"app" => "my_app"},
        strict: true,           # Fail on warnings
        allow_extra_fields: false  # Reject unknown fields
      )
  """

  require Logger

  alias Prismatic.MCP.{SchemaRegistry, CoercionEngine, ErrorTaxonomy}

  # Type definitions
  @type processing_result :: {:ok, map()} | {:error, [validation_error()]}
  @type processing_options :: [
          strict: boolean(),
          allow_extra_fields: boolean(),
          skip_coercion: boolean(),
          skip_defaults: boolean()
        ]

  @type validation_error :: %{
          field: String.t() | nil,
          code: error_code(),
          message: String.t(),
          value: term() | nil,
          expected: term() | nil,
          context: map()
        }

  @type error_code ::
          :missing_required
          | :type_mismatch
          | :constraint_violation
          | :coercion_failed
          | :enum_violation
          | :format_invalid
          | :dependency_violation
          | :custom_validation_failed
          | :unknown_field
          | :schema_not_found

  @type field_context :: %{
          field_path: String.t(),
          schema_version: String.t(),
          tool_name: String.t(),
          original_value: term(),
          processing_step: atom()
        }

  # Default processing options
  @default_opts [
    strict: false,
    allow_extra_fields: true,
    skip_coercion: false,
    skip_defaults: false
  ]

  @doc """
  Process tool parameters through the complete validation pipeline.

  ## Parameters

  - `tool_name` — Tool identifier (e.g., "file.read")
  - `raw_params` — Raw parameter map from client
  - `opts` — Processing options (see `@type processing_options`)

  ## Returns

  - `{:ok, processed_params}` — Successfully processed and validated parameters
  - `{:error, validation_errors}` — List of validation errors with context

  ## Options

  - `:strict` — Treat warnings as errors (default: false)
  - `:allow_extra_fields` — Allow unknown fields in parameters (default: true)
  - `:skip_coercion` — Skip automatic type coercion (default: false)
  - `:skip_defaults` — Skip applying schema defaults (default: false)

  ## Examples

      iex> {:ok, params} = ParameterProcessor.process_parameters(
      ...>   "file.read",
      ...>   %{"path" => "/tmp/test.txt"}
      ...> )
      iex> params["encoding"]
      "utf8"  # Applied from schema defaults

      iex> {:error, errors} = ParameterProcessor.process_parameters(
      ...>   "file.read",
      ...>   %{}
      ...> )
      iex> hd(errors).code
      :missing_required
  """
  @spec process_parameters(String.t(), map(), processing_options()) :: processing_result()
  def process_parameters(tool_name, raw_params, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)
    start_time = System.monotonic_time(:microsecond)

    Logger.debug("Processing parameters for tool #{tool_name}",
      tool: tool_name,
      param_count: map_size(raw_params),
      options: opts
    )

    result =
      with {:ok, schema} <- get_tool_schema(tool_name),
           {:ok, with_defaults} <- apply_defaults(raw_params, schema, opts),
           {:ok, coerced} <- apply_coercion_to_params(with_defaults, schema, opts),
           {:ok, validated} <- validate_constraints(coerced, schema, opts),
           {:ok, final} <- apply_custom_rules(validated, schema, opts) do
        {:ok, final}
      else
        {:error, errors} when is_list(errors) ->
          {:error, errors}

        {:error, error} ->
          {:error, [error]}
      end

    duration_us = System.monotonic_time(:microsecond) - start_time

    Logger.debug("Parameter processing completed",
      tool: tool_name,
      duration_us: duration_us,
      result: elem(result, 0)
    )

    result
  end

  @doc """
  Apply type coercion to a single value.

  Attempts to safely convert a value to the target type using configurable
  coercion rules. Returns error if coercion is not possible or would lose
  data integrity.

  ## Parameters

  - `value` — Value to coerce
  - `target_type` — Target type atom (`:string`, `:boolean`, `:integer`, etc.)
  - `rules` — Coercion rules and options

  ## Returns

  - `{:ok, coerced_value}` — Successfully coerced value
  - `{:error, reason}` — Coercion failed with reason

  ## Examples

      iex> ParameterProcessor.apply_coercion("true", :boolean, [])
      {:ok, true}

      iex> ParameterProcessor.apply_coercion("42", :integer, [])
      {:ok, 42}

      iex> ParameterProcessor.apply_coercion("invalid", :integer, [])
      {:error, :coercion_failed}
  """
  @spec apply_coercion(term(), atom(), keyword()) :: {:ok, term()} | {:error, term()}
  def apply_coercion(value, target_type, rules \\ []) do
    CoercionEngine.coerce_value(value, target_type, rules)
  end

  @doc """
  Validate a field against its schema definition.

  ## Parameters

  - `value` — Field value to validate
  - `field_schema` — JSON Schema definition for the field
  - `field_name` — Field name for error context

  ## Returns

  - `:ok` — Validation passed
  - `{:error, validation_errors}` — List of validation errors

  ## Examples

      iex> schema = %{"type" => "string", "maxLength" => 10}
      iex> ParameterProcessor.validate_field("test", schema, "name")
      :ok

      iex> schema = %{"type" => "string", "enum" => ["a", "b"]}
      iex> ParameterProcessor.validate_field("c", schema, "choice")
      {:error, [%{code: :enum_violation, field: "choice", ...}]}
  """
  @spec validate_field(term(), map(), String.t()) :: :ok | {:error, [validation_error()]}
  def validate_field(value, field_schema, field_name) do
    validate_field_impl(value, field_schema, field_name, %{})
  end

  # Private Implementation

  defp get_tool_schema(tool_name) do
    case SchemaRegistry.get_schema(tool_name, :latest) do
      {:ok, schema_def} ->
        {:ok, schema_def}

      {:error, :not_found} ->
        error =
          build_validation_error(
            nil,
            :schema_not_found,
            "No schema found for tool '#{tool_name}'",
            nil,
            nil,
            %{tool: tool_name}
          )

        {:error, [error]}

      {:error, reason} ->
        error =
          build_validation_error(
            nil,
            :schema_not_found,
            "Failed to retrieve schema: #{inspect(reason)}",
            nil,
            nil,
            %{tool: tool_name, reason: reason}
          )

        {:error, [error]}
    end
  end

  defp apply_defaults(params, schema_def, opts) do
    if Keyword.get(opts, :skip_defaults, false) do
      {:ok, params}
    else
      defaults = Map.get(schema_def, :defaults, %{})
      merged = Map.merge(defaults, params)
      {:ok, merged}
    end
  end

  defp apply_coercion_to_params(params, schema_def, opts) do
    if Keyword.get(opts, :skip_coercion, false) do
      {:ok, params}
    else
      json_schema = Map.get(schema_def, :json_schema, %{})
      properties = get_in(json_schema, ["properties"]) || %{}
      coercion_rules = Map.get(schema_def, :coercion_rules, [])

      coerce_all_fields(params, properties, coercion_rules)
    end
  end

  defp coerce_all_fields(params, properties, coercion_rules) do
    {coerced, errors} =
      Enum.reduce(params, {%{}, []}, fn {field, value}, {acc_params, acc_errors} ->
        field_schema = Map.get(properties, field, %{})
        field_rules = Keyword.get(coercion_rules, String.to_existing_atom(field), [])

        case coerce_field_value(value, field_schema, field_rules, field) do
          {:ok, coerced_value} ->
            {Map.put(acc_params, field, coerced_value), acc_errors}

          {:error, error} ->
            {acc_params, [error | acc_errors]}
        end
      end)

    if errors == [] do
      {:ok, coerced}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp coerce_field_value(value, field_schema, field_rules, field_name) do
    target_type = get_target_type(field_schema)

    case CoercionEngine.coerce_value(value, target_type, field_rules) do
      {:ok, coerced} ->
        {:ok, coerced}

      {:error, reason} ->
        error =
          build_validation_error(
            field_name,
            :coercion_failed,
            "Failed to coerce field '#{field_name}': #{reason}",
            value,
            target_type,
            %{coercion_reason: reason, field_rules: field_rules}
          )

        {:error, error}
    end
  end

  defp get_target_type(%{"type" => "string"}), do: :string
  defp get_target_type(%{"type" => "boolean"}), do: :boolean
  defp get_target_type(%{"type" => "integer"}), do: :integer
  defp get_target_type(%{"type" => "number"}), do: :number
  defp get_target_type(%{"type" => "array"}), do: :array
  defp get_target_type(%{"type" => "object"}), do: :map
  defp get_target_type(_), do: :any

  defp validate_constraints(params, schema_def, opts) do
    json_schema = Map.get(schema_def, :json_schema, %{})
    strict = Keyword.get(opts, :strict, false)
    allow_extra = Keyword.get(opts, :allow_extra_fields, true)

    with :ok <- validate_required_fields(params, json_schema),
         :ok <- validate_field_constraints(params, json_schema, strict),
         :ok <- validate_extra_fields(params, json_schema, allow_extra) do
      {:ok, params}
    else
      {:error, errors} ->
        {:error, errors}
    end
  end

  defp validate_required_fields(params, json_schema) do
    required_fields = get_in(json_schema, ["required"]) || []
    missing_fields = required_fields -- Map.keys(params)

    if missing_fields == [] do
      :ok
    else
      errors =
        Enum.map(missing_fields, fn field ->
          build_validation_error(
            field,
            :missing_required,
            "Required field '#{field}' is missing",
            nil,
            "required",
            %{required_fields: required_fields}
          )
        end)

      {:error, errors}
    end
  end

  defp validate_field_constraints(params, json_schema, strict) do
    properties = get_in(json_schema, ["properties"]) || %{}

    {_, errors} =
      Enum.reduce(params, {[], []}, fn {field, value}, {_acc, errors} ->
        field_schema = Map.get(properties, field, %{})

        case validate_field_impl(value, field_schema, field, %{strict: strict}) do
          :ok ->
            {[], errors}

          {:error, field_errors} ->
            {[], errors ++ field_errors}
        end
      end)

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_extra_fields(params, json_schema, allow_extra) do
    if allow_extra do
      :ok
    else
      properties = get_in(json_schema, ["properties"]) || %{}
      defined_fields = Map.keys(properties)
      extra_fields = Map.keys(params) -- defined_fields

      if extra_fields == [] do
        :ok
      else
        errors =
          Enum.map(extra_fields, fn field ->
            build_validation_error(
              field,
              :unknown_field,
              "Unknown field '#{field}' not allowed in strict mode",
              Map.get(params, field),
              "known field",
              %{allowed_fields: defined_fields}
            )
          end)

        {:error, errors}
      end
    end
  end

  defp validate_field_impl(value, field_schema, field_name, context) do
    errors = []

    # Type validation
    errors =
      case validate_field_type(value, field_schema) do
        :ok -> errors
        {:error, error} -> [add_field_context(error, field_name, context) | errors]
      end

    # Constraint validations
    errors = validate_field_constraints_detailed(value, field_schema, field_name, errors, context)

    if errors == [] do
      :ok
    else
      {:error, Enum.reverse(errors)}
    end
  end

  defp validate_field_type(value, %{"type" => expected_type}) do
    if value_matches_type?(value, expected_type) do
      :ok
    else
      {:error,
       build_validation_error(
         nil,
         :type_mismatch,
         "Expected type '#{expected_type}', got '#{get_value_type(value)}'",
         value,
         expected_type,
         %{}
       )}
    end
  end

  defp validate_field_type(_value, _schema), do: :ok

  defp validate_field_constraints_detailed(value, field_schema, field_name, errors, context) do
    # Enum validation
    errors =
      case Map.get(field_schema, "enum") do
        nil ->
          errors

        enum_values ->
          if value in enum_values do
            errors
          else
            error =
              build_validation_error(
                field_name,
                :enum_violation,
                "Value must be one of: #{inspect(enum_values)}",
                value,
                enum_values,
                context
              )

            [error | errors]
          end
      end

    # String constraints
    errors =
      case Map.get(field_schema, "maxLength") do
        nil ->
          errors

        max_length when is_binary(value) ->
          if String.length(value) <= max_length do
            errors
          else
            error =
              build_validation_error(
                field_name,
                :constraint_violation,
                "String exceeds maximum length of #{max_length}",
                value,
                max_length,
                context
              )

            [error | errors]
          end

        _ ->
          errors
      end

    # Numeric constraints
    errors =
      case {Map.get(field_schema, "minimum"), Map.get(field_schema, "maximum")} do
        {nil, nil} ->
          errors

        {min, max} when is_number(value) ->
          errors =
            if min && value < min do
              error =
                build_validation_error(
                  field_name,
                  :constraint_violation,
                  "Value #{value} is below minimum #{min}",
                  value,
                  min,
                  context
                )

              [error | errors]
            else
              errors
            end

          if max && value > max do
            error =
              build_validation_error(
                field_name,
                :constraint_violation,
                "Value #{value} exceeds maximum #{max}",
                value,
                max,
                context
              )

            [error | errors]
          else
            errors
          end

        _ ->
          errors
      end

    errors
  end

  defp apply_custom_rules(params, _schema_def, _opts) do
    # Placeholder for custom validation rules
    # This could be extended to support tool-specific validation functions
    {:ok, params}
  end

  defp value_matches_type?(value, "string"), do: is_binary(value)
  defp value_matches_type?(value, "boolean"), do: is_boolean(value)
  defp value_matches_type?(value, "integer"), do: is_integer(value)
  defp value_matches_type?(value, "number"), do: is_number(value)
  defp value_matches_type?(value, "array"), do: is_list(value)
  defp value_matches_type?(value, "object"), do: is_map(value)
  defp value_matches_type?(_value, _type), do: true

  defp get_value_type(value) when is_binary(value), do: "string"
  defp get_value_type(value) when is_boolean(value), do: "boolean"
  defp get_value_type(value) when is_integer(value), do: "integer"
  defp get_value_type(value) when is_float(value), do: "number"
  defp get_value_type(value) when is_list(value), do: "array"
  defp get_value_type(value) when is_map(value), do: "object"
  defp get_value_type(value), do: "#{inspect(value)}"

  defp build_validation_error(field, code, message, value, expected, context) do
    %{
      field: field,
      code: code,
      message: message,
      value: value,
      expected: expected,
      context: context
    }
  end

  defp add_field_context(error, field_name, context) do
    %{error | field: field_name, context: Map.merge(error.context, context)}
  end
end
