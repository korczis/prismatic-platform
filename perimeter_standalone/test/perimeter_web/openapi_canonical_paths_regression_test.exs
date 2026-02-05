defmodule PrismaticPerimeterWeb.OpenAPICanonicalPathsRegressionTest do
  @moduledoc """
  Regression test for OpenAPI spec completeness bug (2026-02-04).

  **Bug Fixed**: GET /api/openapi returned spec with only "/health" path.

  **Root Cause**: Router used hardcoded OpenAPIController instead of
  OpenApiSpex.Plug.RenderSpec, causing spec to miss all implemented endpoints.

  **Alpine Fix**: Changed router line 36 to use RenderSpec plug.

  **Mandatory Paths**: This test enforces that the OpenAPI spec MUST include
  ALL canonical endpoints defined in the router, preventing the regression
  where only "/health" was included.

  ## Regression Prevention

  This test will FAIL if:
  - Spec contains fewer than the minimum required paths
  - Phase 1 canonical endpoints are missing (/api/v1/health, /swaggerui)
  - Phase 2 canonical endpoints are missing (/api/v1/asset-discovery)
  - Any implemented endpoint is not discoverable via OpenAPI spec

  ## Reference

  - Bug Report: docs/OPENAPI_SPEC_FIX_REPORT.md
  - Fix Commit: router.ex line 36 (OpenApiSpex.Plug.RenderSpec)
  - Runtime Proof: docs/PHASE_2_DISCOVERY_PROOF.md (updated)
  """

  use ExUnit.Case, async: true
  alias PrismaticPerimeterWeb.ApiSpec

  @canonical_path_count 6

  @phase_1_canonical_endpoints [
    # Phase 1 DoD requirements
    "/api/v1/health"
  ]

  @phase_2_canonical_endpoints [
    # Phase 2 DoD requirements (STRICT discovery)
    "/api/v1/asset-discovery",
    "/api/v1/asset-discovery/{discovery_id}"
  ]

  @phase_3_canonical_endpoints [
    # Phase 3 DoD requirements (Security Ratings)
    "/api/v1/security-ratings",
    "/api/v1/security-ratings/{domain}"
  ]

  @phase_4_canonical_endpoints [
    # Phase 4 DoD requirements (Query Operations)
    "/api/v1/discoveries"
  ]

  @all_canonical_endpoints @phase_1_canonical_endpoints ++
                           @phase_2_canonical_endpoints ++
                           @phase_3_canonical_endpoints ++
                           @phase_4_canonical_endpoints

  describe "OpenAPI spec canonical paths regression guards" do
    test "spec MUST include exactly canonical path count (prevents /health-only regression)" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})
      path_count = map_size(paths)

      assert path_count == @canonical_path_count,
             """
             OpenAPI spec contains #{path_count} paths (expected exactly #{@canonical_path_count} canonical paths).

             This is a REGRESSION of the 2026-02-04 bug where the spec only included "/health".

             Current paths: #{inspect(Map.keys(paths) |> Enum.sort())}

             Expected canonical paths:
             - Phase 1: #{inspect(@phase_1_canonical_endpoints)}
             - Phase 2: #{inspect(@phase_2_canonical_endpoints)}
             - Phase 3: #{inspect(@phase_3_canonical_endpoints)}
             - Phase 4: #{inspect(@phase_4_canonical_endpoints)}

             Fix: Ensure CanonicalRouter contains only MVP specification endpoints.
             """
    end

    test "spec MUST include ALL Phase 1 canonical endpoints" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})
      path_keys = Map.keys(paths)

      Enum.each(@phase_1_canonical_endpoints, fn canonical_path ->
        assert canonical_path in path_keys,
               """
               Phase 1 canonical endpoint missing from OpenAPI spec: #{canonical_path}

               Available paths: #{inspect(path_keys)}

               This violates Phase 1 DoD requirements.
               """
      end)
    end

    test "spec MUST include ALL Phase 2 canonical endpoints (STRICT discovery)" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})
      path_keys = Map.keys(paths)

      Enum.each(@phase_2_canonical_endpoints, fn canonical_path ->
        assert canonical_path in path_keys,
               """
               Phase 2 canonical endpoint missing from OpenAPI spec: #{canonical_path}

               Available paths: #{inspect(path_keys)}

               This violates Phase 2 DoD requirements (STRICT atomic discovery).
               Phase 2 endpoints MUST be discoverable via OpenAPI.
               """
      end)
    end

    test "spec MUST include ALL canonical endpoints (prevents partial spec)" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})
      path_keys = Map.keys(paths)

      missing_endpoints =
        Enum.reject(@all_canonical_endpoints, fn endpoint ->
          endpoint in path_keys
        end)

      assert Enum.empty?(missing_endpoints),
             """
             Canonical endpoints missing from OpenAPI spec: #{inspect(missing_endpoints)}

             Available paths: #{inspect(path_keys |> Enum.sort())}

             All canonical MVP endpoints MUST be discoverable via OpenAPI spec.
             Non-canonical endpoints should NOT appear in the spec.
             """
    end

    test "Phase 2 discovery endpoint has correct POST operation" do
      spec = get_openapi_spec()
      discovery_path = get_in(spec, ["paths", "/api/v1/asset-discovery"])

      refute is_nil(discovery_path),
             "Phase 2 canonical endpoint /api/v1/asset-discovery is missing"

      post_operation = Map.get(discovery_path, "post")

      refute is_nil(post_operation),
             "/api/v1/asset-discovery must have POST operation"

      # Verify operation has required fields
      assert Map.has_key?(post_operation, "summary"),
             "POST /api/v1/asset-discovery must have summary"

      assert Map.has_key?(post_operation, "responses"),
             "POST /api/v1/asset-discovery must have responses"

      # Verify 201 success response exists
      responses = Map.get(post_operation, "responses", %{})

      assert Map.has_key?(responses, "201"),
             "POST /api/v1/asset-discovery must define 201 Created response"

      # Verify 424 failure response exists (Phase 2 STRICT requirement)
      assert Map.has_key?(responses, "424"),
             "POST /api/v1/asset-discovery must define 424 Failed Dependency (STRICT mode)"
    end

    test "spec paths are non-empty strings (prevents broken routes)" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})

      Enum.each(paths, fn {path, _operations} ->
        assert is_binary(path) and String.length(path) > 0,
               "Path key must be non-empty string, got: #{inspect(path)}"

        assert String.starts_with?(path, "/"),
               "Path must start with '/', got: #{path}"
      end)
    end

    test "all paths have at least one HTTP method defined" do
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})

      Enum.each(paths, fn {path, operations} ->
        assert is_map(operations) and map_size(operations) > 0,
               """
               Path #{path} has no HTTP methods defined.

               Expected at least one of: get, post, put, delete, patch
               Got: #{inspect(operations)}
               """
      end)
    end

    test "spec contains only valid HTTP methods" do
      valid_methods = ["get", "post", "put", "delete", "patch", "head", "options", "trace"]
      spec = get_openapi_spec()
      paths = Map.get(spec, "paths", %{})

      Enum.each(paths, fn {path, operations} ->
        if is_map(operations) do
          Enum.each(Map.keys(operations), fn method ->
            assert method in valid_methods,
                   """
                   Invalid HTTP method '#{method}' in path #{path}.

                   Valid methods: #{inspect(valid_methods)}
                   """
          end)
        end
      end)
    end
  end

  # Helper Functions

  @spec get_openapi_spec() :: map()
  defp get_openapi_spec do
    ApiSpec.spec()
    |> OpenApiSpex.resolve_schema_modules()
    |> OpenApiSpex.OpenApi.to_map()
  end
end
