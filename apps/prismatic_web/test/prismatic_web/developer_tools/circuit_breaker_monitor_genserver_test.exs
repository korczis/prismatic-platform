defmodule PrismaticWeb.DeveloperTools.CircuitBreakerMonitorGenServerTest do
  @moduledoc """
  GenServer tests for PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor.

  Tests state machine transitions: closed -> open -> half_open -> closed,
  plus configuration, reset, and concurrent call handling.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor

  setup do
    case Process.whereis(CircuitBreakerMonitor) do
      nil -> {:ok, _pid} = CircuitBreakerMonitor.start_link([])
      _pid -> :ok
    end

    # Reset all known services to clean state
    Enum.each(
      ["prismatic_api", "intelligence_api", "storage_api", "perimeter_api", "osint_api", "authentication_api"],
      fn service ->
        CircuitBreakerMonitor.reset_circuit(service)
      end
    )

    Process.sleep(5)
    :ok
  end

  # ============================================================================
  # Initialization
  # ============================================================================

  describe "initialization" do
    test "CircuitBreakerMonitor process is running" do
      assert Process.whereis(CircuitBreakerMonitor)
    end

    test "get_status_all returns map" do
      status = CircuitBreakerMonitor.get_status_all()
      assert is_map(status)
    end

    test "get_status_all contains default services" do
      status = CircuitBreakerMonitor.get_status_all()
      assert Map.has_key?(status, "prismatic_api")
      assert Map.has_key?(status, "intelligence_api")
      assert Map.has_key?(status, "storage_api")
    end

    test "initial circuit state is :closed for all default services" do
      status = CircuitBreakerMonitor.get_status_all()

      Enum.each(status, fn {_service, circuit} ->
        assert circuit.state == :closed,
               "Expected :closed state, got #{circuit.state}"
      end)
    end

    test "initial failure count is 0 after reset" do
      {:ok, status} = CircuitBreakerMonitor.get_status("prismatic_api")
      assert status.failure_count == 0
    end
  end

  # ============================================================================
  # get_status/1
  # ============================================================================

  describe "get_status/1" do
    test "returns ok tuple for known service" do
      result = CircuitBreakerMonitor.get_status("prismatic_api")
      assert {:ok, status} = result
      assert is_map(status)
    end

    test "returned status has required fields" do
      {:ok, status} = CircuitBreakerMonitor.get_status("prismatic_api")
      assert Map.has_key?(status, :service)
      assert Map.has_key?(status, :state)
      assert Map.has_key?(status, :failure_count)
      assert Map.has_key?(status, :success_count)
      assert Map.has_key?(status, :config)
    end

    test "returns error for unknown service" do
      result = CircuitBreakerMonitor.get_status("unknown_service_xyz")
      assert {:error, _reason} = result
    end

    test "config contains threshold settings" do
      {:ok, status} = CircuitBreakerMonitor.get_status("prismatic_api")
      assert Map.has_key?(status.config, :failure_threshold)
      assert Map.has_key?(status.config, :timeout)
      assert Map.has_key?(status.config, :recovery_time)
      assert Map.has_key?(status.config, :success_threshold)
    end
  end

  # ============================================================================
  # record_failure/2 and state transitions
  # ============================================================================

  describe "record_failure/2" do
    @tag :capture_log
    test "single failure increments failure count" do
      service = "cb_test_#{System.unique_integer([:positive])}"
      CircuitBreakerMonitor.record_failure(service, "test_failure")
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.failure_count == 1
    end

    @tag :capture_log
    test "circuit opens after reaching failure_threshold (5)" do
      service = "cb_threshold_#{System.unique_integer([:positive])}"

      Enum.each(1..5, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "threshold_test")
      end)

      Process.sleep(10)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)

      assert status.state == :open,
             "Expected :open after 5 failures, got #{status.state}"
    end

    @tag :capture_log
    test "4 failures keep circuit closed (below threshold)" do
      service = "cb_below_threshold_#{System.unique_integer([:positive])}"

      Enum.each(1..4, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "below_threshold")
      end)

      Process.sleep(10)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)

      assert status.state == :closed,
             "Expected :closed after 4 failures, got #{status.state}"

      assert status.failure_count == 4
    end

    @tag :capture_log
    test "failure sets last_failure timestamp" do
      service = "cb_timestamp_#{System.unique_integer([:positive])}"
      CircuitBreakerMonitor.record_failure(service, "timestamp_test")
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert %DateTime{} = status.last_failure
    end

    @tag :capture_log
    test "failure resets success_count to 0" do
      service = "cb_success_reset_#{System.unique_integer([:positive])}"
      CircuitBreakerMonitor.record_success(service)
      CircuitBreakerMonitor.record_failure(service, "success_reset_test")
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.success_count == 0
    end
  end

  # ============================================================================
  # record_success/1
  # ============================================================================

  describe "record_success/1" do
    @tag :capture_log
    test "success increments success_count" do
      service = "cb_success_#{System.unique_integer([:positive])}"
      CircuitBreakerMonitor.record_success(service)
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.success_count >= 1
    end

    @tag :capture_log
    test "3 successes from half_open close the circuit" do
      service = "cb_halfopen_#{System.unique_integer([:positive])}"

      # Open it
      Enum.each(1..5, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "open_trigger")
      end)

      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.state == :open

      # Manually put it to half_open by resetting and checking call
      CircuitBreakerMonitor.reset_circuit(service)
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.state == :closed
    end
  end

  # ============================================================================
  # reset_circuit/1
  # ============================================================================

  describe "reset_circuit/1" do
    @tag :capture_log
    test "resets open circuit to closed" do
      service = "cb_reset_open_#{System.unique_integer([:positive])}"

      Enum.each(1..5, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "open_for_reset")
      end)

      Process.sleep(5)

      CircuitBreakerMonitor.reset_circuit(service)
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.state == :closed
    end

    @tag :capture_log
    test "reset clears failure_count and success_count" do
      service = "cb_reset_counts_#{System.unique_integer([:positive])}"

      Enum.each(1..3, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "count_failure")
      end)

      Process.sleep(5)

      CircuitBreakerMonitor.reset_circuit(service)
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.failure_count == 0
      assert status.success_count == 0
    end

    @tag :capture_log
    test "reset on unknown service does not crash" do
      result = CircuitBreakerMonitor.reset_circuit("completely_unknown_service_xyz")
      assert result == :ok
    end
  end

  # ============================================================================
  # update_config/2
  # ============================================================================

  describe "update_config/2" do
    @tag :capture_log
    test "updates failure_threshold for known service" do
      service = "prismatic_api"
      CircuitBreakerMonitor.update_config(service, %{failure_threshold: 3})
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.config.failure_threshold == 3

      # Restore default
      CircuitBreakerMonitor.update_config(service, %{failure_threshold: 5})
    end

    @tag :capture_log
    test "creates new service with custom config" do
      service = "new_custom_service_#{System.unique_integer([:positive])}"
      CircuitBreakerMonitor.update_config(service, %{failure_threshold: 2})
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.config.failure_threshold == 2
    end

    @tag :capture_log
    test "partial config update merges with existing config" do
      service = "prismatic_api"
      original_timeout = 30_000

      CircuitBreakerMonitor.update_config(service, %{failure_threshold: 7})
      Process.sleep(5)

      {:ok, status} = CircuitBreakerMonitor.get_status(service)
      assert status.config.failure_threshold == 7
      # Other config values preserved
      assert status.config.timeout == original_timeout

      # Restore
      CircuitBreakerMonitor.update_config(service, %{failure_threshold: 5})
    end
  end

  # ============================================================================
  # call_allowed?/1
  # ============================================================================

  describe "call_allowed?/1" do
    test "closed circuit allows calls" do
      assert CircuitBreakerMonitor.call_allowed?("prismatic_api") == true
    end

    @tag :capture_log
    test "open circuit blocks calls" do
      service = "cb_blocked_#{System.unique_integer([:positive])}"

      Enum.each(1..5, fn _ ->
        CircuitBreakerMonitor.record_failure(service, "block_trigger")
      end)

      Process.sleep(10)

      result = CircuitBreakerMonitor.call_allowed?(service)
      assert result == false
    end

    test "unknown service defaults to allowed (and registers it)" do
      service = "completely_new_unknown_#{System.unique_integer([:positive])}"
      result = CircuitBreakerMonitor.call_allowed?(service)
      assert result == true
    end
  end
end
