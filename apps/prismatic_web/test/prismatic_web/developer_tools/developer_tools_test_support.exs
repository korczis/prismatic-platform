defmodule PrismaticWeb.DeveloperTools.TestSupport do
  @moduledoc """
  Shared test support for developer tools integration tests.

  Provides fixtures, factories, helpers, and configuration for testing
  ExDocs integration, TestRunner, BenchmarkStore, and related components.
  """

  use ExUnit.Case

  @doc "Factory for creating test endpoints"
  def endpoint_factory(overrides \\ %{}) do
    base = %{
      path: "/api/v1/test",
      method: "GET",
      description: "Test endpoint",
      parameters: [],
      responses: %{200 => %{description: "Success"}},
      tags: ["test"]
    }

    Map.merge(base, overrides)
  end

  @doc "Factory for auth configurations"
  def auth_config_factory(type \\ :bearer, overrides \\ %{}) do
    base =
      case type do
        :bearer -> %{method: :bearer, token: "test_bearer_token", api_key: "", oauth: %{}}
        :api_key -> %{method: :api_key, token: "", api_key: "pk_test_key", oauth: %{}}
        :oauth -> %{method: :oauth, token: "", api_key: "", oauth: %{access_token: "oauth_token"}}
        :none -> %{method: :bearer, token: "", api_key: "", oauth: %{}}
      end

    Map.merge(base, overrides)
  end

  @doc "Factory for benchmark results"
  def benchmark_result_factory(overrides \\ %{}) do
    base = %{
      id: "bench_#{System.unique_integer([:positive])}",
      name: "Test Benchmark",
      module: "TestModule",
      function: "test_function",
      status: :completed,
      duration: 1500.0,
      memory: 1024,
      iterations: 1000,
      avg_time: 1.5,
      min_time: 1.0,
      max_time: 2.0,
      std_dev: 0.2,
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }

    Map.merge(base, overrides)
  end

  @doc "Factory for test results"
  def test_result_factory(overrides \\ %{}) do
    base = %{
      id: "test_#{System.unique_integer([:positive])}",
      test_file: "test/some_test.exs",
      status: :passed,
      duration: 0.5,
      output: "Test passed successfully",
      failures: [],
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }

    Map.merge(base, overrides)
  end

  @doc "Factory for ExDocs generation results"
  def docs_result_factory(overrides \\ %{}) do
    base = %{
      id: "docs_#{System.unique_integer([:positive])}",
      app: "prismatic_web",
      status: :completed,
      output_path: "doc",
      pages: 45,
      modules: 23,
      functions: 156,
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }

    Map.merge(base, overrides)
  end

  @doc "Mock HTTP responses for API testing"
  def mock_http_response(status_code, body \\ %{}) do
    %{
      status_code: status_code,
      headers: [{"content-type", "application/json"}],
      body: Jason.encode!(body)
    }
  end

  @doc "Create temporary files for testing"
  def create_temp_file(content, extension \\ ".txt") do
    path = Path.join(System.tmp_dir!(), "test_file_#{System.unique_integer()}" <> extension)
    File.write!(path, content)
    path
  end

  @doc "Clean up temporary files"
  def cleanup_temp_file(path) do
    if File.exists?(path), do: File.rm!(path)
  end

  @doc "Wait for async processes with timeout"
  def wait_for_condition(condition_fn, timeout \\ 1000) do
    deadline = System.monotonic_time(:millisecond) + timeout
    wait_until(condition_fn, deadline)
  end

  defp wait_until(condition_fn, deadline) do
    if System.monotonic_time(:millisecond) > deadline do
      {:error, :timeout}
    else
      if condition_fn.() do
        :ok
      else
        Process.sleep(10)
        wait_until(condition_fn, deadline)
      end
    end
  end

  @doc "Assert LiveView assigns contain expected values"
  def assert_assigns(socket_or_view, expected_assigns) do
    assigns =
      case socket_or_view do
        %Phoenix.LiveView.Socket{} = socket -> socket.assigns
        %{assigns: assigns} -> assigns
        assigns when is_map(assigns) -> assigns
      end

    Enum.each(expected_assigns, fn {key, expected_value} ->
      actual_value = Map.get(assigns, key)

      assert actual_value == expected_value,
             "Expected assigns.#{key} to be #{inspect(expected_value)}, got #{inspect(actual_value)}"
    end)
  end

  @doc "Create WebSocket configuration for testing"
  def websocket_config_factory(overrides \\ %{}) do
    base = %{
      url: "ws://localhost:4004/api/v1/websocket",
      protocols: ["prismatic-v1"],
      headers: %{},
      reconnect: true,
      heartbeat_interval: 30_000
    }

    Map.merge(base, overrides)
  end

  @doc "Generate random test data"
  def random_string(length \\ 10) do
    length
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64()
    |> String.slice(0, length)
  end

  def random_email do
    "test_#{random_string(8)}@example.com"
  end

  def random_url do
    "https://api-#{random_string(6)}.example.com/v1/resource"
  end

  @doc "Configuration helpers"
  def test_config do
    %{
      api_base_url: "http://localhost:4004",
      docs_output_dir: Path.join(System.tmp_dir!(), "test_docs"),
      benchmark_timeout: 5000,
      test_timeout: 3000
    }
  end
end
