defmodule PrismaticWeb.DeveloperTools.PerformanceTrackerGenServerTest do
  @moduledoc """
  GenServer tests for PrismaticWeb.SdkPlaygroundLive.PerformanceTracker.

  Tests metrics accumulation, endpoint-specific tracking, request history,
  export functionality, and reset behavior.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.SdkPlaygroundLive.PerformanceTracker

  @test_endpoint %{path: "/api/v1/test", method: "GET"}
  @post_endpoint %{path: "/api/v1/resource", method: "POST"}

  setup do
    case Process.whereis(PerformanceTracker) do
      nil -> {:ok, _pid} = PerformanceTracker.start_link([])
      _pid -> :ok
    end

    PerformanceTracker.reset_metrics()
    Process.sleep(5)
    :ok
  end

  # ============================================================================
  # Initialization
  # ============================================================================

  describe "initialization" do
    test "PerformanceTracker process is running" do
      assert Process.whereis(PerformanceTracker)
    end

    test "get_current_metrics returns a map" do
      metrics = PerformanceTracker.get_current_metrics()
      assert is_map(metrics)
    end

    test "initial total_requests is 0 after reset" do
      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.total_requests == 0
    end

    test "initial error_rate is 0.0 after reset" do
      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.error_rate == 0.0
    end

    test "initial uptime is 100.0 after reset" do
      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.uptime == 100.0
    end
  end

  # ============================================================================
  # record_request/4
  # ============================================================================

  describe "record_request/4" do
    @tag :capture_log
    test "returns a map with updated metrics" do
      current_metrics = PerformanceTracker.get_current_metrics()
      result = PerformanceTracker.record_request(current_metrics, @test_endpoint, :success, %{})
      assert is_map(result)
    end

    @tag :capture_log
    test "increments total_requests" do
      before = PerformanceTracker.get_current_metrics()
      assert before.total_requests == 0

      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      after_metrics = PerformanceTracker.get_current_metrics()
      assert after_metrics.total_requests == 1
    end

    @tag :capture_log
    test "successful request increments successful_requests" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.successful_requests == 1
    end

    @tag :capture_log
    test "error request increments failed_requests" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :error, %{error: "test"})

      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.failed_requests == 1
    end

    @tag :capture_log
    test "error_rate is calculated as percentage" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})
      current2 = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current2, @test_endpoint, :error, %{})

      metrics = PerformanceTracker.get_current_metrics()
      # 1 error / 2 total = 50.0%
      assert metrics.error_rate == 50.0
    end

    @tag :capture_log
    test "response time is simulated (between 50 and 550ms)" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      metrics = PerformanceTracker.get_current_metrics()

      assert metrics.average_response_time >= 50.0,
             "Average response time should be >= 50ms"

      assert metrics.average_response_time <= 600.0,
             "Average response time should be <= 600ms"
    end

    @tag :capture_log
    test "multiple requests accumulate correctly" do
      Enum.each(1..5, fn _ ->
        current = PerformanceTracker.get_current_metrics()
        PerformanceTracker.record_request(current, @test_endpoint, :success, %{})
      end)

      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.total_requests == 5
      assert metrics.successful_requests == 5
      assert metrics.failed_requests == 0
    end

    @tag :capture_log
    test "nil endpoint handled without crash" do
      current = PerformanceTracker.get_current_metrics()
      result = PerformanceTracker.record_request(current, nil, :success, %{})
      assert is_map(result)
    end
  end

  # ============================================================================
  # get_current_metrics/0
  # ============================================================================

  describe "get_current_metrics/0" do
    test "returns map with all expected keys" do
      metrics = PerformanceTracker.get_current_metrics()

      expected_keys = [
        :total_requests,
        :successful_requests,
        :failed_requests,
        :average_response_time,
        :error_rate,
        :uptime,
        :last_updated
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(metrics, key), "Missing key: #{key}"
      end)
    end

    test "last_updated is a DateTime" do
      metrics = PerformanceTracker.get_current_metrics()
      assert %DateTime{} = metrics.last_updated
    end
  end

  # ============================================================================
  # get_endpoint_metrics/2
  # ============================================================================

  describe "get_endpoint_metrics/2" do
    @tag :capture_log
    test "returns error for endpoint with no requests" do
      result = PerformanceTracker.get_endpoint_metrics("GET", "/never/called")
      assert {:error, "Endpoint not found"} = result
    end

    @tag :capture_log
    test "returns ok with metrics after recording requests" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      result = PerformanceTracker.get_endpoint_metrics("GET", "/api/v1/test")
      assert {:ok, metrics} = result
      assert is_map(metrics)
    end

    @tag :capture_log
    test "endpoint metrics contain request count" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      {:ok, metrics} = PerformanceTracker.get_endpoint_metrics("GET", "/api/v1/test")
      assert metrics.total_requests >= 1
    end
  end

  # ============================================================================
  # list_endpoint_metrics/0
  # ============================================================================

  describe "list_endpoint_metrics/0" do
    test "returns empty list after reset" do
      metrics = PerformanceTracker.list_endpoint_metrics()
      assert metrics == []
    end

    @tag :capture_log
    test "returns list with entry after recording a request" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      metrics = PerformanceTracker.list_endpoint_metrics()
      assert is_list(metrics)
      assert length(metrics) >= 1
    end
  end

  # ============================================================================
  # get_request_history/1
  # ============================================================================

  describe "get_request_history/1" do
    test "returns empty list after reset" do
      history = PerformanceTracker.get_request_history()
      assert history == []
    end

    @tag :capture_log
    test "returns list after recording requests" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      history = PerformanceTracker.get_request_history()
      assert is_list(history)
      assert length(history) >= 1
    end

    @tag :capture_log
    test "each history record has required fields" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      history = PerformanceTracker.get_request_history()
      record = hd(history)

      assert Map.has_key?(record, :id)
      assert Map.has_key?(record, :endpoint_path)
      assert Map.has_key?(record, :method)
      assert Map.has_key?(record, :status)
      assert Map.has_key?(record, :response_time)
      assert Map.has_key?(record, :timestamp)
    end

    @tag :capture_log
    test "limit option restricts returned records" do
      current = PerformanceTracker.get_current_metrics()

      Enum.each(1..10, fn _ ->
        PerformanceTracker.record_request(current, @test_endpoint, :success, %{})
      end)

      history = PerformanceTracker.get_request_history(limit: 3)
      assert length(history) <= 3
    end
  end

  # ============================================================================
  # export_metrics/1
  # ============================================================================

  describe "export_metrics/1" do
    test "returns valid JSON string" do
      metrics = PerformanceTracker.get_current_metrics()
      json = PerformanceTracker.export_metrics(metrics)

      assert is_binary(json)
      assert {:ok, _parsed} = Jason.decode(json)
    end

    test "exported JSON contains global_metrics key" do
      metrics = PerformanceTracker.get_current_metrics()
      json = PerformanceTracker.export_metrics(metrics)
      {:ok, parsed} = Jason.decode(json)

      assert Map.has_key?(parsed, "global_metrics")
    end

    test "exported JSON contains export_timestamp key" do
      metrics = PerformanceTracker.get_current_metrics()
      json = PerformanceTracker.export_metrics(metrics)
      {:ok, parsed} = Jason.decode(json)

      assert Map.has_key?(parsed, "export_timestamp")
    end
  end

  # ============================================================================
  # reset_metrics/0
  # ============================================================================

  describe "reset_metrics/0" do
    @tag :capture_log
    test "resets total_requests to 0" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      metrics = PerformanceTracker.get_current_metrics()
      assert metrics.total_requests == 1

      PerformanceTracker.reset_metrics()
      Process.sleep(10)

      reset_metrics = PerformanceTracker.get_current_metrics()
      assert reset_metrics.total_requests == 0
    end

    @tag :capture_log
    test "reset clears request history" do
      current = PerformanceTracker.get_current_metrics()
      PerformanceTracker.record_request(current, @test_endpoint, :success, %{})

      PerformanceTracker.reset_metrics()
      Process.sleep(10)

      history = PerformanceTracker.get_request_history()
      assert history == []
    end
  end
end
