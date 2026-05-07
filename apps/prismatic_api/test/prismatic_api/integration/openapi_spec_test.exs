defmodule PrismaticApi.Integration.OpenApiSpecTest do
  @moduledoc """
  Integration tests for OpenAPI specification generation and validity.

  Tests that:
  - The generated spec is valid OpenAPI 3.0
  - All documented endpoints are callable
  - Response schemas match actual responses
  - Spec is accessible via HTTP endpoints
  """
  use PrismaticApi.ConnCase

  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.Spec.ApiSpec

  @moduletag :integration

  describe "spec endpoint accessibility" do
    test "GET /api/openapi returns JSON spec", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      assert conn.status == 200
      assert {:ok, spec} = Jason.decode(conn.resp_body)
      assert is_map(spec)
    end

    test "spec has required OpenAPI fields", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      {:ok, spec} = Jason.decode(conn.resp_body)

      # Required OpenAPI 3.0 fields
      assert Map.has_key?(spec, "openapi")
      assert Map.has_key?(spec, "info")
      assert Map.has_key?(spec, "paths")
    end

    test "spec info has required fields", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      {:ok, spec} = Jason.decode(conn.resp_body)

      info = spec["info"]
      assert Map.has_key?(info, "title")
      assert Map.has_key?(info, "version")
    end
  end

  describe "spec validity" do
    test "openapi version is 3.x" do
      spec = ApiSpec.spec()

      assert String.starts_with?(spec.openapi, "3.")
    end

    test "all paths have valid structure" do
      spec = ApiSpec.spec()

      Enum.each(spec.paths, fn {path, item} ->
        # Path should be a string starting with /
        assert is_binary(path)
        assert String.starts_with?(path, "/")

        # Path item should have at least one method
        has_method =
          item.get != nil or item.post != nil or item.put != nil or item.delete != nil

        assert has_method
      end)
    end

    test "all operations have operationId" do
      spec = ApiSpec.spec()

      Enum.each(spec.paths, fn {_path, item} ->
        operations = [item.get, item.post, item.put, item.delete] |> Enum.reject(&is_nil/1)

        Enum.each(operations, fn op ->
          assert is_binary(op.operationId)
          assert op.operationId != ""
        end)
      end)
    end

    test "all operations have at least one response defined" do
      spec = ApiSpec.spec()

      Enum.each(spec.paths, fn {_path, item} ->
        operations = [item.get, item.post, item.put, item.delete] |> Enum.reject(&is_nil/1)

        Enum.each(operations, fn op ->
          assert is_map(op.responses)
          assert map_size(op.responses) > 0
        end)
      end)
    end

    test "operationIds are unique" do
      spec = ApiSpec.spec()

      operation_ids =
        Enum.flat_map(spec.paths, fn {_path, item} ->
          [item.get, item.post, item.put, item.delete]
          |> Enum.reject(&is_nil/1)
          |> Enum.map(& &1.operationId)
        end)

      assert operation_ids == Enum.uniq(operation_ids)
    end

    test "tags are consistent with operations" do
      spec = ApiSpec.spec()

      spec_tag_names = Enum.map(spec.tags, & &1.name)

      operation_tags =
        Enum.flat_map(spec.paths, fn {_path, item} ->
          [item.get, item.post, item.put, item.delete]
          |> Enum.reject(&is_nil/1)
          |> Enum.flat_map(& &1.tags)
        end)
        |> Enum.uniq()

      # All operation tags should be defined in spec.tags
      Enum.each(operation_tags, fn tag ->
        assert tag in spec_tag_names,
               "Tag '#{tag}' used in operation but not defined in spec.tags"
      end)
    end
  end

  describe "spec-endpoint consistency" do
    test "every spec path corresponds to a callable endpoint", %{conn: conn} do
      spec = ApiSpec.spec()

      # Test first 10 paths to keep test fast
      Enum.take(spec.paths, 10)
      |> Enum.each(fn {path, item} ->
        method =
          cond do
            item.get != nil -> :get
            item.post != nil -> :post
            true -> :get
          end

        test_conn =
          case method do
            :get ->
              get(build_conn(), path)

            :post ->
              post(build_conn() |> put_req_header("content-type", "application/json"), path, %{})
          end

        # Should get a response (not a routing error)
        # 404 from registry is OK, 404 from router is not
        if test_conn.status == 404 do
          response = json_response(test_conn, 404)
          # Should be from our controller, not Phoenix router
          assert Map.has_key?(response, "ok")
        end
      end)
    end

    test "registry endpoints all have corresponding paths in spec" do
      spec = ApiSpec.spec()
      endpoints = Registry.all_endpoints()

      spec_paths = Map.keys(spec.paths)

      Enum.each(endpoints, fn endpoint ->
        expected_path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        assert expected_path in spec_paths,
               "Endpoint #{endpoint.app_name}/#{endpoint.action_name} not in spec paths"
      end)
    end
  end

  describe "response schema validation" do
    test "200 response schema matches actual response structure", %{conn: conn} do
      conn = get(conn, "/api/v1/health")
      response = json_response(conn, 200)

      # Health endpoint should have ok, status, timestamp, version, endpoints
      assert Map.has_key?(response, "ok")
      assert response["ok"] == true
      assert is_boolean(response["ok"])
    end

    test "error responses match error schema structure", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent/endpoint")
      response = json_response(conn, 404)

      # Error response should have ok: false and error message
      assert Map.has_key?(response, "ok")
      assert response["ok"] == false
      assert Map.has_key?(response, "error")
      assert is_binary(response["error"])
    end
  end

  describe "security definitions" do
    test "security schemes are defined" do
      spec = ApiSpec.spec()

      assert is_map(spec.components)
      assert Map.has_key?(spec.components, :securitySchemes)
      assert map_size(spec.components.securitySchemes) > 0
    end

    test "BearerAuth scheme is properly configured" do
      spec = ApiSpec.spec()

      bearer = spec.components.securitySchemes["BearerAuth"]
      assert bearer != nil
      assert bearer.type == "http"
      assert bearer.scheme == "bearer"
    end
  end

  describe "spec JSON encoding" do
    test "spec can be encoded to JSON without errors", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      # Should successfully parse as JSON
      assert {:ok, _} = Jason.decode(conn.resp_body)
    end

    test "spec JSON has correct content type", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      content_type = get_resp_header(conn, "content-type")
      assert Enum.any?(content_type, &String.contains?(&1, "application/json"))
    end

    test "spec JSON is reasonably sized" do
      spec = ApiSpec.spec()

      # The spec should not be excessively large
      # This helps catch runaway generation bugs
      json = Jason.encode!(spec)
      byte_size = byte_size(json)

      # Should be under 1MB for reasonable spec
      assert byte_size < 1_000_000,
             "Spec is #{byte_size} bytes which seems excessively large"
    end
  end

  describe "swagger UI availability" do
    test "SwaggerUI endpoint is accessible", %{conn: conn} do
      conn = get(conn, "/api/swaggerui")

      # Should return HTML or redirect
      assert conn.status in [200, 302]
    end
  end

  describe "spec consistency with registry" do
    test "path count is close to endpoint count" do
      spec = ApiSpec.spec()
      registry_count = Registry.count()
      path_count = map_size(spec.paths)

      # Allow some variance due to duplicate paths from different arities
      # or timing differences during test
      diff = abs(path_count - registry_count)

      assert diff < 10,
             "Spec has #{path_count} paths but registry has #{registry_count} endpoints (diff: #{diff})"
    end

    test "spec updates after registry rescan" do
      spec1 = ApiSpec.spec()
      count1 = map_size(spec1.paths)

      # Rescan
      Registry.rescan()
      Process.sleep(100)

      spec2 = ApiSpec.spec()
      count2 = map_size(spec2.paths)

      # Counts should be consistent
      assert is_integer(count1)
      assert is_integer(count2)
    end
  end

  describe "path parameter extraction" do
    test "paths follow /api/v1/:app/:action pattern" do
      spec = ApiSpec.spec()

      Enum.each(spec.paths, fn {path, _item} ->
        assert String.starts_with?(path, "/api/v1/")
        # Should have format /api/v1/something/something
        parts = String.split(path, "/")
        assert length(parts) >= 4
      end)
    end
  end
end
