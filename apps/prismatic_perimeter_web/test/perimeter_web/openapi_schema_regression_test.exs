defmodule PrismaticPerimeterWeb.OpenApiSchemaRegressionTest do
  @moduledoc """
  Regression test to ensure OpenAPI spec never contains Elixir module string references.

  This test guards against the Swagger UI crash bug caused by `"schema": "Elixir.Module"`
  appearing in the OpenAPI JSON, which causes 'toJS is not a function' errors.
  """

  use ExUnit.Case
  alias PrismaticPerimeterWeb.ApiSpec

  describe "OpenAPI spec generation" do
    test "spec contains no Elixir module string references" do
      # Build the spec exactly as the endpoint does
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      # Encode to JSON
      json_string = Jason.encode!(spec_map)

      # Assert no Elixir module strings in schema fields
      refute String.contains?(json_string, ~s["schema":"Elixir.]),
             "Found Elixir module string in schema field! This will crash Swagger UI."

      refute String.contains?(json_string, ~s["schema": "Elixir.]),
             "Found Elixir module string in schema field with space! This will crash Swagger UI."

      # More comprehensive check: ensure no string values for any "schema" field
      {:ok, parsed} = Jason.decode(json_string)
      assert_no_string_schemas(parsed)
    end

    test "all schema references use proper $ref format" do
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      json_string = Jason.encode!(spec_map)
      {:ok, parsed} = Jason.decode(json_string)

      # Check that all $ref targets exist in components.schemas
      refs = collect_refs(parsed, [])
      schemas = Map.get(parsed, "components", %{}) |> Map.get("schemas", %{}) |> Map.keys()

      for ref <- refs do
        # Extract schema name from $ref like "#/components/schemas/SchemaName"
        case Regex.run(~r{#/components/schemas/(.+)}, ref) do
          [_, schema_name] ->
            assert schema_name in schemas,
                   "Referenced schema #{schema_name} not found in components.schemas"
          _ ->
            # Other types of refs are okay (e.g., parameters, responses)
            :ok
        end
      end
    end

    test "operations have valid request/response schemas" do
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      paths = Map.get(spec_map, "paths", %{})

      # Check each operation
      for {_path, path_item} <- paths,
          {method, operation} <- path_item,
          method in ["get", "post", "put", "patch", "delete"] do

        # Check request body if present
        if request_body = Map.get(operation, "requestBody") do
          content = Map.get(request_body, "content", %{})
          for {_media_type, media} <- content do
            schema = Map.get(media, "schema")
            refute is_binary(schema),
                   "Request body schema is a string, should be object or $ref"
            assert is_map(schema),
                   "Request body schema should be a map (object or $ref)"
          end
        end

        # Check responses
        responses = Map.get(operation, "responses", %{})
        for {_status, response} <- responses do
          if content = Map.get(response, "content") do
            for {_media_type, media} <- content do
              schema = Map.get(media, "schema")
              refute is_binary(schema),
                     "Response schema is a string, should be object or $ref"
              assert is_map(schema),
                     "Response schema should be a map (object or $ref)"
            end
          end
        end
      end
    end
  end

  # Helper to recursively check for string schemas
  defp assert_no_string_schemas(value) when is_map(value) do
    Enum.each(value, fn
      {"schema", schema_value} when is_binary(schema_value) ->
        flunk("Found string value for 'schema' field: #{inspect(schema_value)}")

      {_key, child_value} ->
        assert_no_string_schemas(child_value)
    end)
  end

  defp assert_no_string_schemas(value) when is_list(value) do
    Enum.each(value, &assert_no_string_schemas/1)
  end

  defp assert_no_string_schemas(_value), do: :ok

  # Helper to collect all $ref values
  defp collect_refs(value, acc) when is_map(value) do
    acc =
      case Map.get(value, "$ref") do
        nil -> acc
        ref -> [ref | acc]
      end

    Enum.reduce(value, acc, fn {_k, v}, acc ->
      collect_refs(v, acc)
    end)
  end

  defp collect_refs(value, acc) when is_list(value) do
    Enum.reduce(value, acc, &collect_refs/2)
  end

  defp collect_refs(_value, acc), do: acc
end
