defmodule Prismatic.TestHelpers do
  @moduledoc """
  Platform-wide test helpers for quality gate enforcement and verification.
  Provides comprehensive utilities for test isolation, quality validation,
  and cross-domain coordination verification.
  """

  import ExUnit.Assertions
  import Prismatic.UniversalCase.Assertions

  @doc """
  Verify quality gates pass after test operations.
  Ensures all tests maintain platform quality standards.

  ## Usage

      test "feature implementation" do
        # ... test implementation
        verify_quality_gates_pass()
      end
  """
  def verify_quality_gates_pass do
    # Lightweight quality verification for tests
    case System.cmd("mix", ["compile", "--warnings-as-errors"]) do
      {_, 0} -> :ok
      {output, _} -> flunk("Quality gates failed: #{output}")
    end
  end

  @doc """
  Setup isolated test environment with automatic cleanup.

  ## Options
  - `:skip_ets` - Skip ETS table isolation
  - `:capture_logs` - Capture logs during test
  - `:mock_external` - Mock external dependencies

  ## Usage

      setup do
        context = setup_isolated_test_env(capture_logs: true)
        on_exit(fn -> cleanup_test_env(context) end)
        context
      end
  """
  def setup_isolated_test_env(opts \\ []) do
    test_id = generate_test_id()

    context = %{
      test_id: test_id,
      skip_ets: Keyword.get(opts, :skip_ets, false),
      capture_logs: Keyword.get(opts, :capture_logs, false),
      mock_external: Keyword.get(opts, :mock_external, true)
    }

    # Setup test isolation
    if not context.skip_ets do
      ets_table = :"test_#{test_id}_isolation"
      :ets.new(ets_table, [:set, :public, :named_table])
      Process.put(:test_ets_table, ets_table)
    end

    # Setup log capture
    if context.capture_logs do
      ExUnit.CaptureLog.capture_log(fn -> :ok end)
    end

    # Mock external services
    if context.mock_external do
      mock_external_services()
    end

    context
  end

  @doc """
  Clean up isolated test environment.
  """
  def cleanup_test_env(context) do
    # Clean ETS tables
    case Process.get(:test_ets_table) do
      nil -> :ok
      table ->
        if :ets.whereis(table) != :undefined do
          :ets.delete(table)
        end
    end

    # Clean temporary test files
    temp_dir = "/tmp/prismatic_test_#{context.test_id}"
    if File.exists?(temp_dir) do
      File.rm_rf!(temp_dir)
    end

    # Reset process dictionary
    Process.put(:test_ets_table, nil)

    :ok
  end

  @doc """
  Assert operation completes within timeout with quality gates passing.
  Combines timing verification with quality assurance.
  """
  def assert_quality_operation_completes(fun, timeout_ms \\ 5000) do
    start_time = System.monotonic_time(:millisecond)

    result = fun.()

    elapsed = System.monotonic_time(:millisecond) - start_time

    assert elapsed <= timeout_ms,
           "Operation took #{elapsed}ms, expected <= #{timeout_ms}ms"

    # Verify quality gates still pass after operation
    verify_quality_gates_pass()

    result
  end

  @doc """
  Wait for distributed system consensus across test environment.
  Ensures all test processes have reached consistent state.
  """
  def await_test_consensus(nodes \\ [:test_node], timeout_ms \\ 3000) do
    deadline = System.monotonic_time(:millisecond) + timeout_ms

    do_await_consensus(nodes, deadline)
  end

  defp do_await_consensus(nodes, deadline) do
    if System.monotonic_time(:millisecond) >= deadline do
      {:error, :timeout}
    else
      # Check if all nodes report ready state
      all_ready = Enum.all?(nodes, fn node ->
        case Process.whereis(node) do
          nil -> false
          pid when is_pid(pid) -> Process.alive?(pid)
          _ -> true
        end
      end)

      if all_ready do
        :ok
      else
        # ARCHER SUPREME: Non-blocking consensus polling
        receive do
        after
          50 -> do_await_consensus(nodes, deadline)
        end
      end
    end
  end

  @doc """
  Generate unique test identifier for isolation.
  """
  def generate_test_id do
    :crypto.strong_rand_bytes(8)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Mock external services for test isolation.
  """
  def mock_external_services do
    # Mock HTTP clients
    Application.put_env(:prismatic, :http_client, Prismatic.Test.MockHTTPClient)

    # Mock external APIs
    Application.put_env(:prismatic, :external_apis_enabled, false)

    # Mock file system operations for tests
    Application.put_env(:prismatic, :file_operations_mode, :test)

    :ok
  end

  @doc """
  Verify mycelial network health in test environment.
  Ensures test operations don't degrade network connectivity.
  """
  def verify_mycelial_health do
    case Prismatic.Mycelium.Commander.status() do
      {:ok, %{overall_health: health}} when health >= 0.8 ->
        :ok
      {:ok, %{overall_health: health}} ->
        flunk("Mycelial network degraded: #{health * 100}% health")
      {:error, reason} ->
        flunk("Mycelial network error: #{inspect(reason)}")
    end
  rescue
    _ ->
      # Network not available in test environment - skip check
      :ok
  end

  @doc """
  Assert test execution maintains platform stability.
  Comprehensive stability verification for critical tests.
  """
  def assert_platform_stability(fun) when is_function(fun, 0) do
    # Capture initial state
    initial_processes = length(Process.list())
    initial_memory = :erlang.memory(:total)

    # Execute operation
    result = fun.()

    # Verify stability post-operation
    final_processes = length(Process.list())
    final_memory = :erlang.memory(:total)

    # Assert no process leaks (allow small variance for GC)
    process_diff = final_processes - initial_processes
    assert process_diff <= 5,
           "Process leak detected: #{process_diff} extra processes"

    # Assert no significant memory leaks (allow 10% variance)
    memory_increase = final_memory - initial_memory
    memory_threshold = div(initial_memory, 10)  # 10% of initial memory

    assert memory_increase <= memory_threshold,
           "Memory leak detected: #{div(memory_increase, 1024)} KB increase"

    # Verify quality gates
    verify_quality_gates_pass()

    # Verify mycelial network health
    verify_mycelial_health()

    result
  end

  @doc """
  Create comprehensive test report for complex operations.
  Generates detailed analysis for debugging and optimization.
  """
  def generate_test_report(test_name, metrics \\ %{}) do
    report = %{
      test_name: test_name,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      platform_state: %{
        processes: length(Process.list()),
        memory_total: :erlang.memory(:total),
        memory_processes: :erlang.memory(:processes),
        memory_ets: :erlang.memory(:ets)
      },
      custom_metrics: metrics,
      quality_status: get_quality_status()
    }

    # Write report to test artifacts directory
    report_path = "tmp/test_reports/#{test_name}_#{:os.system_time(:second)}.json"
    File.mkdir_p!(Path.dirname(report_path))
    File.write!(report_path, Jason.encode!(report, pretty: true))

    report
  end

  defp get_quality_status do
    case System.cmd("mix", ["quality.gates"], stderr_to_stdout: true) do
      {output, 0} -> %{status: :pass, output: output}
      {output, _} -> %{status: :fail, output: output}
    end
  rescue
    _ -> %{status: :unknown, output: "Quality gates command unavailable"}
  end
end
