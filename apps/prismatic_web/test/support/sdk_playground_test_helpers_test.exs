defmodule PrismaticWeb.SdkPlaygroundTestHelpersTest do
  @moduledoc """
  Test the SDK Playground test helper implementations to ensure they work correctly.

  This validates that our test helpers provide the expected behavior patterns
  for integration testing scenarios.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundTestHelpers.ApiClientTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.AuthManagerTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.CircuitBreakerMonitorTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.CodeGeneratorTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.ErrorAnalyzerTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.PerformanceTrackerTestHelper
  alias PrismaticWeb.SdkPlaygroundTestHelpers.WebSocketManagerTestHelper

  describe "ApiClientTestHelper" do
    test "discover_endpoints returns expected structure" do
      endpoints = ApiClientTestHelper.discover_endpoints()

      assert is_list(endpoints)
      refute Enum.empty?(endpoints)

      endpoint = hd(endpoints)
      assert Map.has_key?(endpoint, :path)
      assert Map.has_key?(endpoint, :method)
      assert Map.has_key?(endpoint, :description)
      assert Map.has_key?(endpoint, :parameters)
      assert Map.has_key?(endpoint, :responses)
      assert Map.has_key?(endpoint, :tags)
    end

    test "execute_request returns success response" do
      endpoint = %{path: "/test", method: "GET"}
      params = %{"query" => "test"}
      auth_config = %{method: :bearer, token: "test_token"}

      result = ApiClientTestHelper.execute_request(endpoint, params, auth_config)

      assert {:ok, response} = result
      assert Map.has_key?(response, "status")
      assert response["status"] == "success"
    end

    test "health_check returns healthy status" do
      result = ApiClientTestHelper.health_check()

      assert {:ok, health} = result
      assert health["status"] == "healthy"
      assert Map.has_key?(health, "timestamp")
    end
  end

  describe "CodeGeneratorTestHelper" do
    test "generate returns code string for different languages" do
      endpoint = %{path: "/api/test", method: "POST"}
      params = %{"query" => "test"}
      auth_config = %{method: :bearer, token: "token123"}

      languages = ["typescript", "python", "elixir", "go", "javascript"]

      for language <- languages do
        code = CodeGeneratorTestHelper.generate(language, endpoint, params, auth_config)

        assert is_binary(code)
        assert code =~ String.capitalize(language)
        assert code =~ endpoint.path
      end
    end

    test "generated code contains expected patterns" do
      endpoint = %{path: "/api/users", method: "POST"}
      params = %{"name" => "John", "email" => "john@example.com"}
      auth_config = %{method: :bearer, token: "secret"}

      code = CodeGeneratorTestHelper.generate("python", endpoint, params, auth_config)

      assert code =~ "Python"
      assert code =~ "/api/users"
      assert code =~ "TestHelper generated code"
    end
  end

  describe "AuthManagerTestHelper" do
    test "test_authentication succeeds with valid token" do
      config = %{method: :bearer, token: "valid_token"}

      result = AuthManagerTestHelper.test_authentication(config)

      assert {:ok, auth_result} = result
      assert auth_result["valid"] == true
      assert auth_result["method"] == :bearer
      assert auth_result["user_id"] == "mock_user"
    end

    test "test_authentication fails with empty token" do
      config = %{method: :bearer, token: ""}

      result = AuthManagerTestHelper.test_authentication(config)

      assert {:error, auth_result} = result
      assert auth_result["valid"] == false
      assert Map.has_key?(auth_result, "error")
    end

    test "start_oauth_flow returns URL" do
      result = AuthManagerTestHelper.start_oauth_flow()

      assert {:ok, url} = result
      assert is_binary(url)
      assert url =~ "oauth"
      assert url =~ "localhost"
    end
  end

  describe "WebSocketManagerTestHelper" do
    test "connect returns connection id" do
      config = %{url: "ws://localhost:4004/ws", protocols: ["v1"]}

      result = WebSocketManagerTestHelper.connect(config)

      assert {:ok, connection_id} = result
      assert is_binary(connection_id)
      assert connection_id =~ "mock_connection_"
    end

    test "disconnect succeeds" do
      result = WebSocketManagerTestHelper.disconnect("mock_connection_123")

      assert result == :ok
    end

    test "send_message succeeds" do
      result = WebSocketManagerTestHelper.send_message("mock_connection_123", "Hello, WebSocket!")

      assert result == :ok
    end
  end

  describe "CircuitBreakerMonitorTestHelper" do
    test "reset_circuit succeeds" do
      result = CircuitBreakerMonitorTestHelper.reset_circuit("api_service")

      assert result == :ok
    end

    test "update_config succeeds" do
      config = %{failure_threshold: 5, timeout: 30_000}

      result = CircuitBreakerMonitorTestHelper.update_config("api_service", config)

      assert result == :ok
    end

    test "get_status_all returns status map" do
      result = CircuitBreakerMonitorTestHelper.get_status_all()

      assert is_map(result)
      assert Map.has_key?(result, "api_service")

      api_status = result["api_service"]
      assert api_status.state == :closed
      assert is_integer(api_status.failure_count)
      assert is_integer(api_status.success_count)
    end
  end

  describe "PerformanceTrackerTestHelper" do
    test "get_current_metrics returns metrics map" do
      result = PerformanceTrackerTestHelper.get_current_metrics()

      assert is_map(result)

      required_fields = [
        :total_requests,
        :successful_requests,
        :failed_requests,
        :average_response_time,
        :error_rate,
        :uptime,
        :last_updated
      ]

      for field <- required_fields do
        assert Map.has_key?(result, field)
      end

      assert is_integer(result.total_requests)
      assert is_float(result.error_rate)
      assert %DateTime{} = result.last_updated
    end

    test "record_request updates metrics" do
      initial_metrics = %{total_requests: 10, successful_requests: 8, failed_requests: 2}
      endpoint = %{path: "/api/test", method: "GET"}

      # Test success recording
      success_metrics =
        PerformanceTrackerTestHelper.record_request(
          initial_metrics,
          endpoint,
          :success,
          %{"data" => "test"}
        )

      assert success_metrics.total_requests == 11
      assert success_metrics.successful_requests == 9

      # Test error recording
      error_metrics =
        PerformanceTrackerTestHelper.record_request(
          initial_metrics,
          endpoint,
          :error,
          %{"error" => "test"}
        )

      assert error_metrics.total_requests == 11
      assert error_metrics.failed_requests == 3
    end

    test "export_metrics returns JSON string" do
      metrics = %{total_requests: 100, error_rate: 0.05}

      result = PerformanceTrackerTestHelper.export_metrics(metrics)

      assert is_binary(result)

      parsed = Jason.decode!(result)
      assert Map.has_key?(parsed, "exported_at")
      assert Map.has_key?(parsed, "metrics")
      assert parsed["metrics"]["total_requests"] == 100
    end
  end

  describe "ErrorAnalyzerTestHelper" do
    test "analyze_error returns analysis map" do
      error = %{
        id: "error_123",
        message: "Network connection timeout",
        timestamp: DateTime.utc_now()
      }

      result = ErrorAnalyzerTestHelper.analyze_error(error)

      assert is_map(result)

      required_fields = [:category, :severity, :suggestions, :error_code, :timestamp]

      for field <- required_fields do
        assert Map.has_key?(result, field)
      end

      assert result.category == "network"
      assert is_list(result.suggestions)
      refute Enum.empty?(result.suggestions)
    end

    test "categorizes different error types correctly" do
      test_cases = [
        {%{message: "Authentication failed"}, "authentication"},
        {%{message: "Request timeout occurred"}, "timeout"},
        {%{message: "Validation error in field"}, "validation"},
        {%{message: "Unknown system error"}, "unknown"}
      ]

      for {error, expected_category} <- test_cases do
        result = ErrorAnalyzerTestHelper.analyze_error(error)
        assert result.category == expected_category
      end
    end

    test "handles errors without messages" do
      error = %{id: "error_456", code: 500}

      result = ErrorAnalyzerTestHelper.analyze_error(error)

      assert result.category == "unknown"
      assert is_list(result.suggestions)
    end
  end
end
