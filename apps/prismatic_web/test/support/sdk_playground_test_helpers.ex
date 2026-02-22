defmodule PrismaticWeb.SdkPlaygroundTestHelpers do
  @moduledoc """
  Test helper utilities for SDK Playground LiveView testing.

  Provides behavior definitions and test utilities for SDK Playground
  helper modules to support integration testing.
  """

  require Logger

  # ApiClient behavior and mock
  defmodule ApiClientBehavior do
    @moduledoc "Behavior for API client operations"

    alias PrismaticWeb.SdkPlaygroundLive.ApiClient

    @callback discover_endpoints() :: list(ApiClient.endpoint())
    @callback execute_request(ApiClient.endpoint(), map(), ApiClient.auth_config()) ::
                {:ok, term()} | {:error, term()}
    @callback health_check() :: {:ok, map()} | {:error, term()}
  end

  # CodeGenerator behavior and mock
  defmodule CodeGeneratorBehavior do
    @moduledoc "Behavior for code generation operations"

    alias PrismaticWeb.SdkPlaygroundLive.ApiClient

    @callback generate(String.t(), ApiClient.endpoint(), map(), ApiClient.auth_config()) :: String.t()
  end

  # AuthManager behavior and mock
  defmodule AuthManagerBehavior do
    @moduledoc "Behavior for authentication operations"

    alias PrismaticWeb.SdkPlaygroundLive.ApiClient

    @callback test_authentication(ApiClient.auth_config()) :: {:ok, map()} | {:error, term()}
    @callback start_oauth_flow() :: {:ok, String.t()} | {:error, term()}
  end

  # WebSocketManager behavior and mock
  defmodule WebSocketManagerBehavior do
    @moduledoc "Behavior for WebSocket operations"

    @callback connect(map()) :: {:ok, String.t()} | {:error, term()}
    @callback disconnect(String.t()) :: :ok
    @callback send_message(String.t(), String.t()) :: :ok | {:error, term()}
  end

  # CircuitBreakerMonitor behavior and mock
  defmodule CircuitBreakerMonitorBehavior do
    @moduledoc "Behavior for circuit breaker monitoring"

    @callback reset_circuit(String.t()) :: :ok
    @callback update_config(String.t(), map()) :: :ok
    @callback get_status_all() :: map()
  end

  # PerformanceTracker behavior and mock
  defmodule PerformanceTrackerBehavior do
    @moduledoc "Behavior for performance tracking"

    alias PrismaticWeb.SdkPlaygroundLive.ApiClient

    @callback get_current_metrics() :: map()
    @callback record_request(map(), ApiClient.endpoint(), atom(), term()) :: map()
    @callback export_metrics(map()) :: String.t()
  end

  # ErrorAnalyzer behavior and mock
  defmodule ErrorAnalyzerBehavior do
    @moduledoc "Behavior for error analysis"

    @callback analyze_error(map()) :: map()
  end

  # Test helper implementations for testing purposes

  defmodule ApiClientTestHelper do
    @moduledoc "Test helper implementation for ApiClient testing"
    @behaviour ApiClientBehavior

    @impl true
    def discover_endpoints do
      [
        %{
          path: "/api/health",
          method: "GET",
          description: "Health check endpoint",
          parameters: [],
          responses: %{"200" => %{"description" => "API is healthy"}},
          tags: ["health"]
        },
        %{
          path: "/api/test",
          method: "POST",
          description: "Test endpoint",
          parameters: [
            %{"name" => "query", "type" => "string", "required" => true}
          ],
          responses: %{"200" => %{"description" => "Success"}},
          tags: ["test"]
        }
      ]
    end

    @impl true
    def execute_request(_endpoint, _params, _auth_config) do
      {:ok, %{"status" => "success", "data" => "mock_response"}}
    end

    @impl true
    def health_check do
      {:ok, %{"status" => "healthy", "timestamp" => DateTime.utc_now()}}
    end
  end

  defmodule CodeGeneratorTestHelper do
    @moduledoc "TestHelper implementation of CodeGenerator"
    @behaviour CodeGeneratorBehavior

    @impl true
    def generate(language, endpoint, params, _auth_config) do
      """
      // Generated #{String.capitalize(language)} code for #{endpoint.path}
      // Parameters: #{inspect(params)}
      console.log("TestHelper generated code");
      """
    end
  end

  defmodule AuthManagerTestHelper do
    @moduledoc "TestHelper implementation of AuthManager"
    @behaviour AuthManagerBehavior

    @impl true
    def test_authentication(%{method: method, token: token}) when token != "" do
      {:ok, %{"valid" => true, "method" => method, "user_id" => "mock_user"}}
    end

    def test_authentication(_config) do
      {:error, %{"valid" => false, "error" => "Invalid or missing credentials"}}
    end

    @impl true
    def start_oauth_flow do
      {:ok, "https://mock-oauth.provider.com/auth?client_id=mock&redirect_uri=localhost"}
    end
  end

  defmodule WebSocketManagerTestHelper do
    @moduledoc "TestHelper implementation of WebSocketManager"
    @behaviour WebSocketManagerBehavior

    @impl true
    def connect(_config) do
      connection_id = "mock_connection_#{:erlang.unique_integer([:positive])}"
      {:ok, connection_id}
    end

    @impl true
    def disconnect(_connection_id) do
      :ok
    end

    @impl true
    def send_message(_connection_id, _message) do
      :ok
    end
  end

  defmodule CircuitBreakerMonitorTestHelper do
    @moduledoc "TestHelper implementation of CircuitBreakerMonitor"
    @behaviour CircuitBreakerMonitorBehavior

    @impl true
    def reset_circuit(_service) do
      :ok
    end

    @impl true
    def update_config(_service, _config) do
      :ok
    end

    @impl true
    def get_status_all do
      %{
        "api_service" => %{
          state: :closed,
          failure_count: 0,
          success_count: 100,
          last_failure: nil
        },
        "websocket_service" => %{
          state: :closed,
          failure_count: 0,
          success_count: 50,
          last_failure: nil
        }
      }
    end
  end

  defmodule PerformanceTrackerTestHelper do
    @moduledoc "TestHelper implementation of PerformanceTracker"
    @behaviour PerformanceTrackerBehavior

    @impl true
    def get_current_metrics do
      %{
        total_requests: 100,
        successful_requests: 95,
        failed_requests: 5,
        average_response_time: 150,
        min_response_time: 50,
        max_response_time: 500,
        p95_response_time: 300,
        p99_response_time: 450,
        requests_per_second: 10.5,
        error_rate: 0.05,
        uptime: 99.9,
        last_updated: DateTime.utc_now()
      }
    end

    @impl true
    def record_request(metrics, _endpoint, status, _response) do
      total = Map.get(metrics, :total_requests, 0) + 1

      case status do
        :success ->
          Map.merge(metrics, %{
            total_requests: total,
            successful_requests: Map.get(metrics, :successful_requests, 0) + 1
          })

        :error ->
          Map.merge(metrics, %{
            total_requests: total,
            failed_requests: Map.get(metrics, :failed_requests, 0) + 1
          })

        _ ->
          Map.put(metrics, :total_requests, total)
      end
    end

    @impl true
    def export_metrics(metrics) do
      Jason.encode!(%{
        exported_at: DateTime.utc_now(),
        metrics: metrics,
        format: "json"
      })
    end
  end

  defmodule ErrorAnalyzerTestHelper do
    @moduledoc "TestHelper implementation of ErrorAnalyzer"
    @behaviour ErrorAnalyzerBehavior

    @impl true
    def analyze_error(error) do
      %{
        category: classify_error(error),
        severity: "medium",
        suggestions: [
          "Check network connectivity",
          "Verify authentication credentials",
          "Review request parameters"
        ],
        error_code: Map.get(error, :code, "UNKNOWN"),
        timestamp: DateTime.utc_now()
      }
    end

    defp classify_error(%{message: message}) when is_binary(message) do
      cond do
        String.contains?(message, "network") -> "network"
        String.contains?(message, "auth") -> "authentication"
        String.contains?(message, "timeout") -> "timeout"
        String.contains?(message, "validation") -> "validation"
        true -> "unknown"
      end
    end

    defp classify_error(_), do: "unknown"
  end
end
