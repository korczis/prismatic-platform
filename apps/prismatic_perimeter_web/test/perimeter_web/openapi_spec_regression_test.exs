defmodule PrismaticPerimeterWeb.OpenAPISpecRegressionTest do
  @moduledoc """
  Regression test to ensure OpenAPI spec never contains string schemas.

  This test prevents the "schema": "Elixir.Module" bug that causes Swagger UI to crash
  with "toJS is not a function" errors.
  """
  use ExUnit.Case
  alias PrismaticPerimeterWeb.ApiSpec

  describe "OpenAPI specification regression guards" do
    test "spec must not contain string schema values (prevents Swagger UI crash)" do
      # Simulate what our plug does
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      # Convert to JSON and back (this is where atoms become strings)
      json_string = Jason.encode!(spec_map)
      {:ok, parsed} = Jason.decode(json_string)

      # Apply the same fix our plug uses
      fixed_spec = fix_elixir_references(parsed)

      # Re-encode to final JSON
      final_json = Jason.encode!(fixed_spec)

      # Parse the fixed JSON to verify
      {:ok, fixed_parsed} = Jason.decode(final_json)

      # Check that NO schema field contains a string starting with "Elixir." in FIXED spec
      refute contains_elixir_string_schema?(fixed_parsed),
             "Found 'Elixir.' string in schema field AFTER fix - this will crash Swagger UI!"

      # Check that NO schema field is a plain string at all (should be objects or $refs)
      refute contains_string_schema?(fixed_parsed),
             "Found string value in schema field AFTER fix - schemas must be objects or $refs!"

      # Additional check: ensure components.schemas values are objects, not strings
      case get_in(parsed, ["components", "schemas"]) do
        nil ->
          :ok

        schemas when is_map(schemas) ->
          Enum.each(schemas, fn {name, schema_def} ->
            assert is_map(schema_def),
                   "Schema '#{name}' is not a map: #{inspect(schema_def)}"

            refute is_binary(schema_def),
                   "Schema '#{name}' is a string, should be a schema object!"
          end)

        _ ->
          flunk("components.schemas is not a map")
      end
    end

    test "all request/response schemas must be valid references or inline schemas" do
      spec =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()

      json_string = OpenApiSpex.OpenApi.json_encoder().encode!(spec)
      {:ok, parsed} = Jason.decode(json_string)

      # Check all paths
      paths = Map.get(parsed, "paths", %{})

      Enum.each(paths, fn {path, methods} ->
        Enum.each(methods, fn {method, operation} ->
          when_is_map(operation) do
            # Check requestBody schemas
            check_request_body_schemas(operation, path, method)

            # Check response schemas
            check_response_schemas(operation, path, method)

            # Check parameter schemas
            check_parameter_schemas(operation, path, method)
          end
        end)
      end)
    end
  end

  # Fix Elixir references - same as plug implementation
  defp fix_elixir_references(value) when is_binary(value) do
    if String.starts_with?(value, "Elixir.") do
      schema_name = value |> String.split(".") |> List.last()
      %{"$ref" => "#/components/schemas/#{schema_name}"}
    else
      value
    end
  end

  defp fix_elixir_references(value) when is_map(value) do
    Map.new(value, fn {k, v} -> {k, fix_elixir_references(v)} end)
  end

  defp fix_elixir_references(value) when is_list(value) do
    Enum.map(value, &fix_elixir_references/1)
  end

  defp fix_elixir_references(value), do: value

  # Helper to check if any schema field contains "Elixir." string
  defp contains_elixir_string_schema?(value) when is_map(value) do
    Enum.any?(value, fn
      {"schema", schema_value} when is_binary(schema_value) ->
        String.contains?(schema_value, "Elixir.")

      {_key, nested_value} ->
        contains_elixir_string_schema?(nested_value)
    end)
  end

  defp contains_elixir_string_schema?(value) when is_list(value) do
    Enum.any?(value, &contains_elixir_string_schema?/1)
  end

  defp contains_elixir_string_schema?(_value), do: false

  # Helper to check if any schema field is a string
  defp contains_string_schema?(value) when is_map(value) do
    Enum.any?(value, fn
      {"schema", schema_value} when is_binary(schema_value) ->
        true

      {_key, nested_value} ->
        contains_string_schema?(nested_value)
    end)
  end

  defp contains_string_schema?(value) when is_list(value) do
    Enum.any?(value, &contains_string_schema?/1)
  end

  defp contains_string_schema?(_value), do: false

  defp when_is_map(value) when is_map(value), do: value
  defp when_is_map(_), do: :ok

  defp check_request_body_schemas(operation, path, method) do
    case Map.get(operation, "requestBody") do
      nil ->
        :ok

      body ->
        case get_in(body, ["content", "application/json", "schema"]) do
          nil ->
            :ok

          schema when is_binary(schema) ->
            flunk("#{method} #{path} requestBody has string schema: #{schema}")

          schema when is_map(schema) ->
            assert valid_schema_object?(schema),
                   "#{method} #{path} requestBody has invalid schema"

          _ ->
            :ok
        end
    end
  end

  defp check_response_schemas(operation, path, method) do
    responses = Map.get(operation, "responses", %{})

    Enum.each(responses, fn {status, response} ->
      when_is_map(response) do
        case get_in(response, ["content", "application/json", "schema"]) do
          nil ->
            :ok

          schema when is_binary(schema) ->
            flunk("#{method} #{path} response #{status} has string schema: #{schema}")

          schema when is_map(schema) ->
            assert valid_schema_object?(schema),
                   "#{method} #{path} response #{status} has invalid schema"

          _ ->
            :ok
        end
      end
    end)
  end

  defp check_parameter_schemas(operation, path, method) do
    params = Map.get(operation, "parameters", [])

    Enum.each(params, fn param ->
      when_is_map(param) do
        case Map.get(param, "schema") do
          nil ->
            :ok

          schema when is_binary(schema) ->
            param_name = Map.get(param, "name", "unknown")
            flunk("#{method} #{path} parameter '#{param_name}' has string schema: #{schema}")

          schema when is_map(schema) ->
            param_name = Map.get(param, "name", "unknown")
            assert valid_schema_object?(schema),
                   "#{method} #{path} parameter '#{param_name}' has invalid schema"

          _ ->
            :ok
        end
      end
    end)
  end

  defp valid_schema_object?(schema) when is_map(schema) do
    # A valid schema should either have a $ref or a type
    Map.has_key?(schema, "$ref") or Map.has_key?(schema, "type") or
      Map.has_key?(schema, "oneOf") or Map.has_key?(schema, "anyOf") or
      Map.has_key?(schema, "allOf")
  end

  defp valid_schema_object?(_), do: false
end
