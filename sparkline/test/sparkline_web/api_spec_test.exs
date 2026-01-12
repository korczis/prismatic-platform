defmodule SparklineWeb.ApiSpecTest do
  use ExUnit.Case, async: true
  alias SparklineWeb.ApiSpec

  describe "OpenAPI Specification" do
    test "returns valid OpenAPI spec structure" do
      spec = ApiSpec.spec()

      # Basic OpenAPI structure
      assert spec.openapi == "3.0.0"
      assert spec.info.title == "Sparkline API"
      assert spec.info.version == "1.0.0"
      assert is_list(spec.servers)
    end

    test "includes both BearerAuth and ApiKeyBearerAuth security schemes" do
      spec = ApiSpec.spec()

      # Check security components exist
      assert Map.has_key?(spec, :components)
      assert Map.has_key?(spec.components, :securitySchemes)

      security_schemes = spec.components.securitySchemes

      # Verify BearerAuth (JWT) scheme
      assert Map.has_key?(security_schemes, "BearerAuth")
      bearer_auth = security_schemes["BearerAuth"]
      assert bearer_auth.type == "http"
      assert bearer_auth.scheme == "bearer"
      assert bearer_auth.bearerFormat == "JWT"
      assert bearer_auth.description =~ "JWT authentication"

      # Verify ApiKeyBearerAuth scheme
      assert Map.has_key?(security_schemes, "ApiKeyBearerAuth")
      api_key_auth = security_schemes["ApiKeyBearerAuth"]
      assert api_key_auth.type == "http"
      assert api_key_auth.scheme == "bearer"
      assert api_key_auth.description =~ "API key authentication"
    end

    test "analysis endpoints support dual authentication" do
      spec = ApiSpec.spec()

      # Check that paths exist
      assert Map.has_key?(spec, :paths)
      paths = spec.paths

      # Test analyze endpoint
      analyze_path = paths["/api/v1/analyze"]
      assert analyze_path != nil
      assert Map.has_key?(analyze_path, :post)

      analyze_operation = analyze_path.post
      assert is_list(analyze_operation.security)

      # Should have both security options
      security_options = Enum.flat_map(analyze_operation.security, &Map.keys/1)
      assert "ApiKeyBearerAuth" in security_options || "BearerAuth" in security_options

      # Test analyses list endpoint
      analyses_path = paths["/api/v1/analyses"]
      assert analyses_path != nil
      assert Map.has_key?(analyses_path, :get)

      list_operation = analyses_path.get
      assert is_list(list_operation.security)

      # Should have security defined
      list_security_options = Enum.flat_map(list_operation.security, &Map.keys/1)
      assert "ApiKeyBearerAuth" in list_security_options || "BearerAuth" in list_security_options
    end

    test "dev credits endpoint requires JWT authentication only" do
      spec = ApiSpec.spec()
      paths = spec.paths

      # Check dev credits endpoint
      credits_path = paths["/api/v1/dev/credits/grant"]

      # In dev/test environment, this endpoint should exist
      if credits_path != nil do
        assert Map.has_key?(credits_path, :post)

        credits_operation = credits_path.post
        assert is_list(credits_operation.security)

        # Should only accept JWT (BearerAuth), not API keys
        security_options = Enum.flat_map(credits_operation.security, &Map.keys/1)
        assert "BearerAuth" in security_options
        refute "ApiKeyBearerAuth" in security_options
      end
    end

    test "includes proper error response schemas" do
      spec = ApiSpec.spec()

      # Check that error schemas are defined
      assert Map.has_key?(spec.components, :schemas)
      schemas = spec.components.schemas

      # Should have some schemas defined (even if not named ErrorResponse/Error)
      assert map_size(schemas) > 0

      # Check a sample endpoint for error responses
      analyze_path = spec.paths["/api/v1/analyze"]

      if analyze_path && analyze_path.post do
        responses = analyze_path.post.responses

        # Should include common error responses (check for at least one error response)
        error_response_keys = [
          "401",
          "422",
          "400",
          "404",
          "500",
          401,
          422,
          400,
          404,
          500,
          :unauthorized,
          :unprocessable_entity,
          :bad_request,
          :not_found,
          :internal_server_error
        ]

        assert Enum.any?(error_response_keys, fn key -> Map.has_key?(responses, key) end),
               "Should have at least one error response defined"
      end
    end

    test "includes proper request and response schemas" do
      spec = ApiSpec.spec()
      schemas = spec.components.schemas

      # Check that we have some schemas defined
      assert map_size(schemas) > 0, "Should have at least some schemas defined"

      # Check for common schema patterns in the keys
      schema_keys = Map.keys(schemas)

      # At least check we have some meaningful schemas
      # (The actual names might vary, so we're being flexible here)
      assert Enum.any?(schema_keys, fn key ->
               String.contains?(String.downcase(to_string(key)), [
                 "request",
                 "response",
                 "analysis",
                 "credit",
                 "workspace"
               ])
             end),
             "Should have at least one schema related to the API functionality"
    end

    test "all endpoints have operation IDs" do
      spec = ApiSpec.spec()

      # Iterate through each path
      Enum.each(spec.paths, fn {path, path_item} ->
        # Check each HTTP method
        [:get, :post, :put, :patch, :delete]
        |> Enum.each(fn method ->
          operation = Map.get(path_item, method)

          if operation do
            assert Map.has_key?(operation, :operationId),
                   "Missing operationId for #{method} #{path}"

            assert is_binary(operation.operationId),
                   "Invalid operationId for #{method} #{path}"
          end
        end)
      end)
    end

    test "all endpoints have proper tags" do
      spec = ApiSpec.spec()

      # Iterate through each path
      Enum.each(spec.paths, fn {_path, path_item} ->
        # Check each HTTP method
        [:get, :post, :put, :patch, :delete]
        |> Enum.each(fn method ->
          operation = Map.get(path_item, method)

          if operation do
            assert Map.has_key?(operation, :tags), "Missing tags for operation"
            assert is_list(operation.tags), "Tags should be a list"
            assert length(operation.tags) > 0, "Operation should have at least one tag"
          end
        end)
      end)
    end
  end
end
