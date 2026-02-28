# Test helper for PrismaticPerimeterCore
#
# This test helper sets up the testing environment for comprehensive
# test coverage following the NO MERCY NO DOUBTS doctrine.

# Start required OTP applications for telemetry
Application.ensure_all_started(:telemetry)

ExUnit.start()

# Test configuration for different test levels
case Application.get_env(:prismatic_perimeter_core, :test_level) do
  :unit ->
    # Fast unit tests - isolated functions only
    ExUnit.configure(exclude: [:integration, :e2e, :property])

  :integration ->
    # Integration tests - cross-module interaction
    ExUnit.configure(exclude: [:e2e, :property])

  :e2e ->
    # End-to-end tests - full system behavior
    ExUnit.configure(exclude: [:property])

  :property ->
    # Property-based tests only
    ExUnit.configure(exclude: [:unit, :integration, :e2e])

  _ ->
    # Run all tests by default (NO MERCY NO DOUBTS)
    ExUnit.configure([])
end

# Test utilities and helpers
defmodule PrismaticPerimeterCore.TestHelpers do
  @moduledoc """
  Test utilities for PrismaticPerimeterCore.

  Provides common functionality for setting up test environments,
  creating test data, and asserting on system behavior.
  """

  import ExUnit.Assertions

  @doc """
  Generate a unique workspace ID for testing.
  """
  def generate_test_workspace_id do
    "test_workspace_#{System.unique_integer([:positive])}"
  end

  @doc """
  Generate a unique evidence ID for testing.
  """
  def generate_test_evidence_id do
    "test_evidence_#{System.unique_integer([:positive])}"
  end

  @doc """
  Create test configuration for a module.
  """
  def test_config(overrides \\ []) do
    [
      max_workspaces: 10,
      cleanup_interval_ms: 1_000,
      default_timeout_ms: 5_000,
      max_chain_length: 100,
      hash_algorithm: :sha3_256,
      max_sandboxes: 5,
      resource_check_interval_ms: 500,
      security_scan_interval_ms: 2_000,
      max_entries: 1_000,
      retention_days: 30,
      batch_size: 100,
      buffer_size: 100,
      flush_interval_ms: 1_000,
      enable_prometheus: false
    ]
    |> Keyword.merge(overrides)
  end

  @doc """
  Start a temporary GenServer for testing.
  """
  def start_test_server(module, config \\ []) do
    test_config = test_config(config)
    {:ok, pid} = module.start_link(test_config)
    pid
  end

  @doc """
  Stop a test GenServer gracefully.
  """
  def stop_test_server(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid, :normal, 1_000)
    end
    :ok
  end

  @doc """
  Wait for a condition to be true within timeout.
  """
  def wait_until(fun, timeout \\ 1_000) do
    wait_until_helper(fun, :os.system_time(:millisecond), timeout)
  end

  defp wait_until_helper(fun, start_time, timeout) do
    if fun.() do
      :ok
    else
      current_time = :os.system_time(:millisecond)
      if current_time - start_time > timeout do
        {:error, :timeout}
      else
        :timer.sleep(10)
        wait_until_helper(fun, start_time, timeout)
      end
    end
  end

  @doc """
  Generate test metadata for evidence chains.
  """
  def test_evidence_metadata do
    %{
      test_run: "comprehensive_test_suite",
      timestamp: DateTime.utc_now(),
      purpose: "NMND quality verification"
    }
  end

  @doc """
  Generate test workspace metadata.
  """
  def test_workspace_metadata do
    %{
      test_environment: true,
      isolation_level: :high,
      created_by: "test_suite"
    }
  end

  @doc """
  Assert that a GenServer is in a specific state field.
  """
  def assert_server_state(pid, field, expected_value) when is_pid(pid) do
    state = :sys.get_state(pid)
    actual_value = Map.get(state, field)
    assert actual_value == expected_value,
           "Expected #{field} to be #{inspect(expected_value)}, got #{inspect(actual_value)}"
  end

  @doc """
  Generate test cryptographic data.
  """
  def test_crypto_state do
    %{
      secret_key: :crypto.strong_rand_bytes(32),
      hash_algorithm: :sha3_256
    }
  end
end
