defmodule PrismaticPerimeterWeb.OpenApiSpecUnitTest do
  @moduledoc """
  Unit test for OpenAPI spec generation to ensure no Elixir module string references.

  This test ensures the OpenAPI spec is properly generated without any
  `"schema": "Elixir.Module"` patterns that cause Swagger UI crashes.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.ApiSpec

  describe "OpenAPI spec generation" do
    test "generates spec without Elixir module string references" do
      # Build the spec exactly as the endpoint does
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      # Encode to JSON
      json_string = Jason.encode!(spec_map)

      # Assert no Elixir module strings in schema fields
      refute String.contains?(json_string, ~s["schema":"Elixir.]),
             "Found 'schema':'Elixir.' pattern that will crash Swagger UI"

      refute String.contains?(json_string, ~s["schema": "Elixir.]),
             "Found 'schema': 'Elixir.' pattern with space that will crash Swagger UI"

      # More comprehensive: ensure no string values for "schema" at all
      # All schema values should be objects (with $ref or type properties)
      assert validate_schema_values(json_string),
             "Found string value for 'schema' field - should be object or null"
    end

    test "all referenced schemas exist in components" do
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      json_string = Jason.encode!(spec_map)
      {:ok, parsed} = Jason.decode(json_string)

      # Collect all $ref values
      refs = collect_refs(parsed, [])

      # Get available schemas
      schemas =
        parsed
        |> Map.get("components", %{})
        |> Map.get("schemas", %{})
        |> Map.keys()

      # Check that all schema refs exist
      for ref <- refs do
        case Regex.run(~r{#/components/schemas/(.+)}, ref) do
          [_, schema_name] ->
            assert schema_name in schemas,
                   "Referenced schema '#{schema_name}' not found in components.schemas"
          _ ->
            # Other types of refs are okay
            :ok
        end
      end
    end

    test "request and response bodies have valid schemas" do
      spec_map =
        ApiSpec.spec()
        |> OpenApiSpex.resolve_schema_modules()
        |> OpenApiSpex.OpenApi.to_map()

      paths = Map.get(spec_map, "paths", %{})

      for {path, path_item} <- paths,
          {method, operation} <- path_item,
          method in ["get", "post", "put", "patch", "delete"] do

        # Check request body
        if request_body = Map.get(operation, "requestBody") do
          content = Map.get(request_body, "content", %{})
          for {media_type, media} <- content do
            schema = Map.get(media, "schema")
            assert is_map(schema),
                   "#{method} #{path} request body schema for #{media_type} is not a map"
            refute is_binary(schema),
                   "#{method} #{path} request body schema for #{media_type} is a string"
          end
        end

        # Check responses
        responses = Map.get(operation, "responses", %{})
        for {status, response} <- responses do
          if content = Map.get(response, "content") do
            for {media_type, media} <- content do
              schema = Map.get(media, "schema")
              assert is_map(schema),
                     "#{method} #{path} response #{status} schema for #{media_type} is not a map"
              refute is_binary(schema),
                     "#{method} #{path} response #{status} schema for #{media_type} is a string"
            end
          end
        end
      end
    end
  end

  # Helper to validate that no "schema" field has a string value
  defp validate_schema_values(json_string) do
    # Simple regex check: "schema" should not be followed by a string value
    # It should be followed by an object ({ or null)
    not Regex.match?(~r/"schema"\s*:\s*"[^"]+"/,json_string)
  end

  # Helper to collect all $ref values recursively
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
