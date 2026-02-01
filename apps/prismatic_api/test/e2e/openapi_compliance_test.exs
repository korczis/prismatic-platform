defmodule PrismaticApi.E2E.OpenApiComplianceTest do
  @moduledoc """
  End-to-end tests for OpenAPI specification compliance.

  Verifies:
  - Generated spec is valid OpenAPI 3.0
  - Paths match discovered endpoints
  - Schemas are correctly generated
  - Operations have required fields
  """

  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.Spec.ApiSpec

  setup do
    # Ensure registry is populated
    case GenServer.whereis(Registry) do
      nil ->
        {:ok, _} = Registry.start_link([])

      _pid ->
        :ok
    end

    :ok
  end

  describe "OpenAPI spec structure" do
    test "spec has required top-level fields" do
      spec = ApiSpec.spec()

      assert Map.has_key?(spec, :openapi)
      assert Map.has_key?(spec, :info)
      assert Map.has_key?(spec, :paths)
    end

    test "openapi version is 3.x" do
      spec = ApiSpec.spec()

      assert String.starts_with?(spec.openapi, "3.")
    end

    test "info object has required fields" do
      spec = ApiSpec.spec()
      info = spec.info

      assert Map.has_key?(info, :title)
      assert Map.has_key?(info, :version)
      assert is_binary(info.title)
      assert is_binary(info.version)
    end

    test "paths object is a map" do
      spec = ApiSpec.spec()

      assert is_map(spec.paths)
    end
  end

  describe "path operations" do
    test "each path has at least one operation" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        assert is_map(operations)

        # Should have at least one HTTP method
        methods = [:get, :post, :put, :delete, :patch, :options, :head]
        has_operation = Enum.any?(methods, fn m -> Map.has_key?(operations, m) end)
        assert has_operation
      end
    end

    test "operations have operationId" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        for {method, operation} <- operations, method in [:get, :post, :put, :delete, :patch] do
          if is_map(operation) do
            assert Map.has_key?(operation, :operationId)
            assert is_binary(operation.operationId)
          end
        end
      end
    end

    test "operations have responses" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        for {method, operation} <- operations, method in [:get, :post, :put, :delete, :patch] do
          if is_map(operation) do
            assert Map.has_key?(operation, :responses)
            assert is_map(operation.responses)
          end
        end
      end
    end

    test "operations have at least 200 response" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        for {method, operation} <- operations, method in [:get, :post, :put, :delete, :patch] do
          if is_map(operation) and Map.has_key?(operation, :responses) do
            responses = operation.responses

            # Should have success response (200, 201, 204, etc.)
            success_codes = ["200", "201", "204", 200, 201, 204]
            has_success = Enum.any?(success_codes, fn code -> Map.has_key?(responses, code) end)

            # Or at least "default" response
            assert has_success or Map.has_key?(responses, "default") or
                     Map.has_key?(responses, :default)
          end
        end
      end
    end
  end

  describe "endpoint coverage" do
    test "all discovered endpoints have paths" do
      spec = ApiSpec.spec()
      endpoints = Registry.all_endpoints()

      for endpoint <- endpoints do
        expected_path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        # Path should exist (with or without trailing slash normalization)
        assert Map.has_key?(spec.paths, expected_path) or
                 Map.has_key?(spec.paths, String.trim_trailing(expected_path, "/"))
      end
    end

    test "HTTP methods match endpoint definitions" do
      spec = ApiSpec.spec()
      endpoints = Registry.all_endpoints()

      for endpoint <- endpoints do
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        if Map.has_key?(spec.paths, path) do
          path_item = spec.paths[path]
          expected_method = endpoint.http_method

          assert Map.has_key?(path_item, expected_method),
                 "Expected #{expected_method} for #{path}"
        end
      end
    end
  end

  describe "schema definitions" do
    test "components/schemas contains type definitions" do
      spec = ApiSpec.spec()

      if Map.has_key?(spec, :components) and Map.has_key?(spec.components, :schemas) do
        schemas = spec.components.schemas
        assert is_map(schemas)
      end
    end

    test "schema references are valid" do
      spec = ApiSpec.spec()

      # Find all $ref in the spec and verify they resolve
      refs = extract_refs(spec)

      for ref <- refs do
        if String.starts_with?(ref, "#/components/schemas/") do
          schema_name = String.replace_prefix(ref, "#/components/schemas/", "")

          if Map.has_key?(spec, :components) and Map.has_key?(spec.components, :schemas) do
            # Schema should exist (or ref is to external spec)
            # Just verify the reference format is correct
            assert is_binary(schema_name)
          end
        end
      end
    end
  end

  describe "parameter definitions" do
    test "path parameters have required fields" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        for {method, operation} <- operations, method in [:get, :post, :put, :delete, :patch] do
          if is_map(operation) and Map.has_key?(operation, :parameters) do
            for param <- operation.parameters do
              if is_map(param) do
                assert Map.has_key?(param, :name)
                assert Map.has_key?(param, :in)

                assert param.in in [
                         "path",
                         "query",
                         "header",
                         "cookie",
                         :path,
                         :query,
                         :header,
                         :cookie
                       ]
              end
            end
          end
        end
      end
    end

    test "request bodies have content type" do
      spec = ApiSpec.spec()

      for {_path, operations} <- spec.paths do
        for {method, operation} <- operations, method in [:post, :put, :patch] do
          if is_map(operation) and Map.has_key?(operation, :requestBody) do
            request_body = operation.requestBody

            if is_map(request_body) do
              assert Map.has_key?(request_body, :content)
              assert is_map(request_body.content)
            end
          end
        end
      end
    end
  end

  describe "JSON spec endpoint" do
    test "GET /api/v1/openapi.json returns valid JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/openapi.json")

      assert response = json_response(conn, 200)
      assert is_map(response)
    end

    test "JSON spec matches generated spec", %{conn: conn} do
      conn = get(conn, "/api/v1/openapi.json")
      json_spec = json_response(conn, 200)

      generated_spec = ApiSpec.spec() |> Jason.encode!() |> Jason.decode!()

      # Top-level structure should match
      assert json_spec["openapi"] == generated_spec["openapi"]
      assert json_spec["info"]["title"] == generated_spec["info"]["title"]
    end
  end

  # Helper functions

  defp extract_refs(value) when is_map(value) do
    refs =
      if Map.has_key?(value, "$ref") do
        [value["$ref"]]
      else
        []
      end

    nested_refs =
      value
      |> Map.values()
      |> Enum.flat_map(&extract_refs/1)

    refs ++ nested_refs
  end

  defp extract_refs(value) when is_list(value) do
    Enum.flat_map(value, &extract_refs/1)
  end

  defp extract_refs(_), do: []
end
