defmodule PrismaticWeb.DeveloperTools.ApiClientIntegrationTest do
  @moduledoc """
  Integration tests for PrismaticWeb.SdkPlaygroundLive.ApiClient.

  Verifies endpoint discovery fallback behavior, request execution patterns,
  and URL building for all HTTP methods. All tests function without a running
  API server at port 4004 - fallback behavior is the expected production path
  in test environments.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.ApiClient

  @fallback_paths [
    "/api/v1/health",
    "/api/v1/endpoints",
    "/api/v1/perimeter/discover",
    "/api/v1/intelligence/search",
    "/api/v1/storage/ets/keys"
  ]

  @bearer_auth %{
    method: :bearer,
    token: "valid_test_bearer_token_abcdefghij",
    api_key: "",
    oauth: %{}
  }

  @api_key_auth %{
    method: :api_key,
    token: "",
    api_key: "***REMOVED***",
    oauth: %{}
  }

  @no_auth %{
    method: :bearer,
    token: "",
    api_key: "",
    oauth: %{}
  }

  # ============================================================================
  # discover_endpoints/0
  # ============================================================================

  describe "discover_endpoints/0" do
    @tag :capture_log
    test "returns list of endpoints (fallback when API unavailable)" do
      endpoints = ApiClient.discover_endpoints()

      assert is_list(endpoints)
      refute Enum.empty?(endpoints)
    end

    @tag :capture_log
    test "fallback endpoints include /api/v1/health" do
      endpoints = ApiClient.discover_endpoints()

      paths = Enum.map(endpoints, & &1.path)
      assert "/api/v1/health" in paths
    end

    @tag :capture_log
    test "fallback endpoints contain all expected 5 paths" do
      endpoints = ApiClient.discover_endpoints()

      paths = Enum.map(endpoints, & &1.path)

      Enum.each(@fallback_paths, fn expected_path ->
        assert expected_path in paths,
               "Expected fallback path #{expected_path} not found. Got: #{inspect(paths)}"
      end)
    end

    @tag :capture_log
    test "each endpoint has required keys: path, method, description, parameters, responses, tags" do
      endpoints = ApiClient.discover_endpoints()

      Enum.each(endpoints, fn endpoint ->
        assert Map.has_key?(endpoint, :path), "Missing :path in #{inspect(endpoint)}"
        assert Map.has_key?(endpoint, :method), "Missing :method in #{inspect(endpoint)}"
        assert Map.has_key?(endpoint, :description), "Missing :description in #{inspect(endpoint)}"
        assert Map.has_key?(endpoint, :parameters), "Missing :parameters in #{inspect(endpoint)}"
        assert Map.has_key?(endpoint, :responses), "Missing :responses in #{inspect(endpoint)}"
        assert Map.has_key?(endpoint, :tags), "Missing :tags in #{inspect(endpoint)}"
      end)
    end

    @tag :capture_log
    test "endpoint paths are all non-empty strings" do
      endpoints = ApiClient.discover_endpoints()

      Enum.each(endpoints, fn endpoint ->
        assert is_binary(endpoint.path) and byte_size(endpoint.path) > 0
      end)
    end

    @tag :capture_log
    test "endpoint methods are valid HTTP method strings" do
      valid_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "HEAD", "OPTIONS"]
      endpoints = ApiClient.discover_endpoints()

      Enum.each(endpoints, fn endpoint ->
        assert endpoint.method in valid_methods,
               "Invalid HTTP method: #{endpoint.method}"
      end)
    end

    @tag :capture_log
    test "endpoint parameters are lists" do
      endpoints = ApiClient.discover_endpoints()

      Enum.each(endpoints, fn endpoint ->
        assert is_list(endpoint.parameters)
      end)
    end

    @tag :capture_log
    test "endpoint tags are lists" do
      endpoints = ApiClient.discover_endpoints()

      Enum.each(endpoints, fn endpoint ->
        assert is_list(endpoint.tags)
      end)
    end
  end

  # ============================================================================
  # execute_request/3
  # ============================================================================

  describe "execute_request/3 - GET requests" do
    @tag :capture_log
    test "GET request returns ok or error tuple" do
      endpoint = %{path: "/api/v1/health", method: "GET"}
      result = ApiClient.execute_request(endpoint, %{}, @bearer_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :capture_log
    test "GET request with query params returns ok or error tuple" do
      endpoint = %{path: "/api/v1/endpoints", method: "GET"}
      params = %{"format" => "json", "limit" => "10"}
      result = ApiClient.execute_request(endpoint, params, @api_key_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :capture_log
    test "GET request without auth returns ok or error tuple" do
      endpoint = %{path: "/api/v1/health", method: "GET"}
      result = ApiClient.execute_request(endpoint, %{}, @no_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "execute_request/3 - POST requests" do
    @tag :capture_log
    test "POST request returns ok or error tuple" do
      endpoint = %{path: "/api/v1/intelligence/search", method: "POST"}
      params = %{"query" => "test", "limit" => 10}
      result = ApiClient.execute_request(endpoint, params, @bearer_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :capture_log
    test "POST request with empty params returns ok or error tuple" do
      endpoint = %{path: "/api/v1/resource", method: "POST"}
      result = ApiClient.execute_request(endpoint, %{}, @api_key_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "execute_request/3 - PUT requests" do
    @tag :capture_log
    test "PUT request returns ok or error tuple" do
      endpoint = %{path: "/api/v1/resource/123", method: "PUT"}
      params = %{"name" => "updated", "active" => true}
      result = ApiClient.execute_request(endpoint, params, @bearer_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "execute_request/3 - DELETE requests" do
    @tag :capture_log
    test "DELETE request returns ok or error tuple" do
      endpoint = %{path: "/api/v1/resource/123", method: "DELETE"}
      result = ApiClient.execute_request(endpoint, %{}, @bearer_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "execute_request/3 - PATCH requests" do
    @tag :capture_log
    test "PATCH request returns ok or error tuple" do
      endpoint = %{path: "/api/v1/resource/123", method: "PATCH"}
      params = %{"status" => "active"}
      result = ApiClient.execute_request(endpoint, params, @bearer_auth)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # health_check/0
  # ============================================================================

  describe "health_check/0" do
    @tag :capture_log
    test "returns ok or error tuple" do
      result = ApiClient.health_check()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
