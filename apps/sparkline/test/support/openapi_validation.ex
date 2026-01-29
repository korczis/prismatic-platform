defmodule SparklineWeb.OpenApiValidation do
  @moduledoc """
  OpenAPISpex Contract Validation Helpers

  This module provides comprehensive OpenAPI schema validation for integration tests.
  It ensures that all API responses conform exactly to the documented OpenAPI specifications,
  preventing contract violations from reaching production.

  ## Features

  - Strict schema validation against OpenAPISpex definitions
  - Detailed error reporting with path and violation details
  - Support for nested schema validation
  - Enum and format validation
  - Required field enforcement
  - Type checking for all data types

  ## Usage

      use SparklineWeb.IntegrationCase

      test "response matches OpenAPI schema", %{conn: conn} do
        conn = post(conn, "/api/v1/resource", %{"data" => "value"})

        validate_response!(conn, 201, MySchema.Response)
        # Throws detailed error if validation fails
      end
  """

  import ExUnit.Assertions
  alias OpenApiSpex.{Cast, Schema}

  @doc """
  Validates a response against an OpenAPISpex schema with strict enforcement.

  Raises with detailed error information if validation fails.
  """
  def validate_response!(conn, expected_status, schema_module) when is_atom(schema_module) do
    # Check status code
    assert conn.status == expected_status,
           "Expected status #{expected_status}, got #{conn.status}. Response: #{conn.resp_body}"

    # Parse response
    response = Jason.decode!(conn.resp_body)

    # Get schema definition
    schema = get_schema(schema_module)

    # Perform validation
    validate_against_schema!(response, schema, schema_module)

    response
  end

  @doc """
  Validates a data structure against a schema.
  """
  def validate_against_schema!(data, %Schema{} = schema, context \\ nil) do
    # Use OpenApiSpex Cast to validate
    case Cast.cast(schema, data) do
      {:ok, _} ->
        :ok

      {:error, errors} when is_list(errors) ->
        formatted_errors = format_validation_errors(errors, context)

        flunk("""
        OpenAPI Schema Validation Failed#{if context, do: " for #{inspect(context)}", else: ""}

        Validation Errors:
        #{formatted_errors}

        Actual Data:
        #{Jason.encode!(data, pretty: true)}

        Expected Schema:
        #{inspect_schema(schema)}
        """)

      {:error, error} ->
        flunk("""
        OpenAPI Schema Validation Failed#{if context, do: " for #{inspect(context)}", else: ""}

        Error: #{inspect(error)}

        Actual Data:
        #{Jason.encode!(data, pretty: true)}
        """)
    end
  end

  @doc """
  Validates that a response contains all required fields.
  """
  def validate_required_fields!(data, required_fields)
      when is_map(data) and is_list(required_fields) do
    missing_fields = required_fields -- Map.keys(data)

    unless Enum.empty?(missing_fields) do
      flunk("""
      Missing required fields in response

      Missing: #{inspect(missing_fields)}
      Present: #{inspect(Map.keys(data))}

      Response:
      #{Jason.encode!(data, pretty: true)}
      """)
    end
  end

  @doc """
  Validates field types in a response.
  """
  def validate_field_types!(data, field_types) when is_map(data) and is_map(field_types) do
    Enum.each(field_types, fn {field, expected_type} ->
      if Map.has_key?(data, field) do
        value = Map.get(data, field)
        validate_type!(value, expected_type, field)
      end
    end)
  end

  @doc """
  Validates enum values.
  """
  def validate_enum!(value, allowed_values, field_name) do
    unless value in allowed_values do
      flunk("""
      Invalid enum value for field '#{field_name}'

      Got: #{inspect(value)}
      Allowed values: #{inspect(allowed_values)}
      """)
    end
  end

  @doc """
  Validates numeric ranges.
  """
  def validate_range!(value, min, max, field_name) do
    unless value >= min and value <= max do
      flunk("""
      Value out of range for field '#{field_name}'

      Got: #{value}
      Expected range: #{min}..#{max}
      """)
    end
  end

  @doc """
  Validates string format (email, uuid, datetime, etc).
  """
  def validate_format!(value, format, field_name) do
    valid =
      case format do
        :email ->
          String.match?(value, ~r/^[^\s]+@[^\s]+\.[^\s]+$/)

        :uuid ->
          String.match?(
            value,
            ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
          )

        :datetime ->
          match?({:ok, _, _}, DateTime.from_iso8601(value))

        :url ->
          String.match?(value, ~r/^https?:\/\//)

        _ ->
          true
      end

    unless valid do
      flunk("""
      Invalid format for field '#{field_name}'

      Expected format: #{format}
      Got: #{inspect(value)}
      """)
    end
  end

  @doc """
  Validates nested objects.
  """
  def validate_nested!(data, field, nested_schema) do
    if Map.has_key?(data, field) do
      nested_data = Map.get(data, field)
      validate_against_schema!(nested_data, nested_schema, "#{field} (nested)")
    end
  end

  @doc """
  Validates arrays of objects.
  """
  def validate_array!(data, field, item_schema) do
    if Map.has_key?(data, field) do
      items = Map.get(data, field)

      unless is_list(items) do
        flunk("Field '#{field}' must be an array, got: #{inspect(items)}")
      end

      Enum.with_index(items, fn item, index ->
        validate_against_schema!(item, item_schema, "#{field}[#{index}]")
      end)
    end
  end

  @doc """
  Batch validates multiple responses.
  """
  def validate_batch!(responses, schema_module) when is_list(responses) do
    Enum.with_index(responses, fn response, index ->
      try do
        validate_against_schema!(response, get_schema(schema_module), "Response #{index}")
      rescue
        e in ExUnit.AssertionError ->
          reraise ExUnit.AssertionError,
                  [message: "Batch validation failed at index #{index}: #{e.message}"],
                  __STACKTRACE__
      end
    end)
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp get_schema(schema_module) when is_atom(schema_module) do
    if function_exported?(schema_module, :schema, 0) do
      schema_module.schema()
    else
      raise ArgumentError, "Schema module #{inspect(schema_module)} does not export schema/0"
    end
  end

  defp validate_type!(nil, :nullable, _field), do: :ok
  defp validate_type!(value, :string, _field) when is_binary(value), do: :ok
  defp validate_type!(value, :integer, _field) when is_integer(value), do: :ok
  defp validate_type!(value, :number, _field) when is_number(value), do: :ok
  defp validate_type!(value, :boolean, _field) when is_boolean(value), do: :ok
  defp validate_type!(value, :array, _field) when is_list(value), do: :ok
  defp validate_type!(value, :object, _field) when is_map(value), do: :ok

  defp validate_type!(value, expected_type, field) do
    actual_type =
      cond do
        is_binary(value) -> :string
        is_integer(value) -> :integer
        is_float(value) -> :number
        is_boolean(value) -> :boolean
        is_list(value) -> :array
        is_map(value) -> :object
        is_nil(value) -> :null
        true -> :unknown
      end

    flunk("""
    Type mismatch for field '#{field}'

    Expected type: #{expected_type}
    Actual type: #{actual_type}
    Value: #{inspect(value)}
    """)
  end

  defp format_validation_errors(errors, _context) when is_list(errors) do
    errors
    |> Enum.map(&format_single_error/1)
    |> Enum.join("\n")
  end

  defp format_single_error(%Cast.Error{} = error) do
    path = Enum.join(error.path || [], ".")
    message = Map.get(error, :message) || Map.get(error, :reason, "")
    "  • #{path}: #{message}"
  end

  defp format_single_error(%{path: path, message: message}) do
    path_str = Enum.join(path || [], ".")
    "  • #{path_str}: #{message}"
  end

  defp format_single_error(error) do
    "  • #{inspect(error)}"
  end

  defp inspect_schema(%Schema{} = schema) do
    %{
      type: schema.type,
      properties: Map.keys(schema.properties || %{}),
      required: schema.required || [],
      enum: schema.enum
    }
    |> Jason.encode!(pretty: true)
  end
end
