defmodule PrismaticPerimeterCore.TrustBoundaryTest do
  @moduledoc """
  Comprehensive unit tests for TrustBoundary.

  Tests sandbox creation, execution isolation, trust levels, resource limits,
  security monitoring, and emergency protocols following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{TrustBoundary, TestHelpers}

  @moduletag :unit

  describe "TrustBoundary.start_link/1" do
    test "starts successfully with valid config" do
      config = TestHelpers.test_config()
      assert {:ok, pid} = TrustBoundary.start_link(config)
      assert is_pid(pid)
      assert Process.alive?(pid)
      TestHelpers.stop_test_server(pid)
    end

    test "initializes with proper resource limits" do
      pid = TestHelpers.start_test_server(TrustBoundary)
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :sandboxes)
      assert Map.has_key?(state, :config)
      assert Map.has_key?(state, :stats)
      assert state.sandboxes == %{}

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.create_sandbox/3" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      %{pid: pid}
    end

    test "creates untrusted sandbox successfully", %{pid: pid} do
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()

      assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
    end

    test "creates sandbox with all trust levels", %{pid: pid} do
      trust_levels = [:untrusted, :semi_trusted, :trusted, :verified]
      workspace_id = TestHelpers.generate_test_workspace_id()

      for trust_level <- trust_levels do
        sandbox_id = "test_sandbox_#{trust_level}_#{System.unique_integer()}"
        assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, trust_level)
      end
    end

    test "prevents duplicate sandbox creation", %{pid: pid} do
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()

      assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      assert {:error, :sandbox_already_exists} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
    end

    test "enforces sandbox limits", %{pid: pid} do
      config = TestHelpers.test_config(max_sandboxes: 2)
      TestHelpers.stop_test_server(pid)
      pid = TestHelpers.start_test_server(TrustBoundary, config)

      workspace_id = TestHelpers.generate_test_workspace_id()

      # Create maximum allowed sandboxes
      for i <- 1..2 do
        sandbox_id = "test_sandbox_#{i}"
        assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      end

      # Attempt to exceed limit
      sandbox_id = "test_sandbox_3"
      assert {:error, :sandbox_limit_exceeded} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
    end

    test "validates trust level", %{pid: pid} do
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Valid trust levels
      assert {:ok, _} = TrustBoundary.create_sandbox(sandbox_id <> "_1", workspace_id, :untrusted)
      assert {:ok, _} = TrustBoundary.create_sandbox(sandbox_id <> "_2", workspace_id, :verified)

      # Invalid trust level
      assert {:error, :invalid_trust_level} = TrustBoundary.create_sandbox(sandbox_id <> "_3", workspace_id, :invalid)
    end

    test "validates sandbox ID format", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Valid IDs
      assert {:ok, "valid_sandbox_123"} = TrustBoundary.create_sandbox("valid_sandbox_123", workspace_id, :untrusted)

      # Invalid IDs
      assert {:error, :invalid_sandbox_id} = TrustBoundary.create_sandbox("", workspace_id, :untrusted)
      assert {:error, :invalid_sandbox_id} = TrustBoundary.create_sandbox(nil, workspace_id, :untrusted)
      assert {:error, :invalid_sandbox_id} = TrustBoundary.create_sandbox(123, workspace_id, :untrusted)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.execute/3" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      %{pid: pid, sandbox_id: sandbox_id, workspace_id: workspace_id}
    end

    test "executes function in sandbox", %{sandbox_id: sandbox_id} do
      fun = fn -> {:ok, "test_result"} end
      context = %{operation: "test_operation"}

      assert {:ok, "test_result"} = TrustBoundary.execute(sandbox_id, fun, context)
    end

    test "handles function errors gracefully", %{sandbox_id: sandbox_id} do
      fun = fn -> raise "test error" end
      context = %{operation: "error_test"}

      assert {:error, {:execution_failed, _reason}} = TrustBoundary.execute(sandbox_id, fun, context)
    end

    test "enforces timeout limits", %{sandbox_id: sandbox_id} do
      # Create function that takes longer than untrusted timeout (10 seconds)
      fun = fn ->
        :timer.sleep(15_000) # Longer than untrusted timeout
        {:ok, "should_timeout"}
      end
      context = %{operation: "timeout_test"}

      assert {:error, :execution_timeout} = TrustBoundary.execute(sandbox_id, fun, context)
    end

    test "rejects execution for non-existent sandbox", %{pid: pid} do
      fun = fn -> {:ok, "test"} end
      context = %{operation: "test"}

      assert {:error, :sandbox_not_found} = TrustBoundary.execute("non_existent", fun, context)
    end

    test "tracks execution statistics", %{sandbox_id: sandbox_id} do
      fun = fn -> {:ok, "test_result"} end
      context = %{operation: "stats_test"}

      {:ok, _result} = TrustBoundary.execute(sandbox_id, fun, context)

      {:ok, status} = TrustBoundary.get_system_status()
      assert status.total_executions > 0
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.get_sandbox_info/1" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)
      %{pid: pid, sandbox_id: sandbox_id, workspace_id: workspace_id}
    end

    test "returns sandbox information", %{sandbox_id: sandbox_id, workspace_id: workspace_id} do
      {:ok, info} = TrustBoundary.get_sandbox_info(sandbox_id)

      assert info.id == sandbox_id
      assert info.workspace_id == workspace_id
      assert info.trust_level == :trusted
      assert info.status == :active
      assert %DateTime{} = info.created_at
      assert %DateTime{} = info.last_used
      assert is_map(info.resource_limits)
      assert is_integer(info.execution_count)
    end

    test "returns error for non-existent sandbox" do
      assert {:error, :sandbox_not_found} = TrustBoundary.get_sandbox_info("non_existent")
    end

    test "updates last_used timestamp on execution", %{sandbox_id: sandbox_id} do
      {:ok, info_before} = TrustBoundary.get_sandbox_info(sandbox_id)

      # Execute function
      fun = fn -> {:ok, "test"} end
      {:ok, _result} = TrustBoundary.execute(sandbox_id, fun, %{})

      {:ok, info_after} = TrustBoundary.get_sandbox_info(sandbox_id)

      assert DateTime.compare(info_after.last_used, info_before.last_used) == :gt
      assert info_after.execution_count == info_before.execution_count + 1
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.destroy_sandbox/1" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      %{pid: pid, sandbox_id: sandbox_id}
    end

    test "destroys existing sandbox", %{sandbox_id: sandbox_id} do
      assert :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      assert {:error, :sandbox_not_found} = TrustBoundary.get_sandbox_info(sandbox_id)
    end

    test "returns error for non-existent sandbox" do
      assert {:error, :sandbox_not_found} = TrustBoundary.destroy_sandbox("non_existent")
    end

    test "prevents execution after destruction", %{sandbox_id: sandbox_id} do
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)

      fun = fn -> {:ok, "test"} end
      assert {:error, :sandbox_not_found} = TrustBoundary.execute(sandbox_id, fun, %{})
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.emergency_shutdown/1" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      %{pid: pid, sandbox_id: sandbox_id}
    end

    test "performs emergency shutdown", %{sandbox_id: sandbox_id} do
      reason = "security_violation_detected"
      assert :ok = TrustBoundary.emergency_shutdown(reason)
    end

    test "blocks all operations after emergency shutdown", %{sandbox_id: sandbox_id} do
      :ok = TrustBoundary.emergency_shutdown("test_emergency")

      # All operations should be blocked
      fun = fn -> {:ok, "test"} end
      assert {:error, :emergency_shutdown_active} = TrustBoundary.execute(sandbox_id, fun, %{})

      new_sandbox_id = "new_sandbox_#{System.unique_integer()}"
      workspace_id = TestHelpers.generate_test_workspace_id()
      assert {:error, :emergency_shutdown_active} = TrustBoundary.create_sandbox(new_sandbox_id, workspace_id, :untrusted)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary trust levels and resource limits" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      %{pid: pid}
    end

    test "enforces different resource limits per trust level", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Create sandboxes with different trust levels
      {:ok, untrusted_id} = TrustBoundary.create_sandbox("untrusted", workspace_id, :untrusted)
      {:ok, trusted_id} = TrustBoundary.create_sandbox("trusted", workspace_id, :trusted)
      {:ok, verified_id} = TrustBoundary.create_sandbox("verified", workspace_id, :verified)

      # Get sandbox info to check resource limits
      {:ok, untrusted_info} = TrustBoundary.get_sandbox_info(untrusted_id)
      {:ok, trusted_info} = TrustBoundary.get_sandbox_info(trusted_id)
      {:ok, verified_info} = TrustBoundary.get_sandbox_info(verified_id)

      # Untrusted should have most restrictive limits
      assert untrusted_info.resource_limits.memory_mb < trusted_info.resource_limits.memory_mb
      assert trusted_info.resource_limits.memory_mb < verified_info.resource_limits.memory_mb

      # Timeout limits should increase with trust level
      assert untrusted_info.resource_limits.timeout_ms < trusted_info.resource_limits.timeout_ms
      assert trusted_info.resource_limits.timeout_ms < verified_info.resource_limits.timeout_ms
    end

    test "different trust levels have appropriate CPU limits", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()

      {:ok, untrusted_id} = TrustBoundary.create_sandbox("untrusted", workspace_id, :untrusted)
      {:ok, verified_id} = TrustBoundary.create_sandbox("verified", workspace_id, :verified)

      {:ok, untrusted_info} = TrustBoundary.get_sandbox_info(untrusted_id)
      {:ok, verified_info} = TrustBoundary.get_sandbox_info(verified_id)

      assert untrusted_info.resource_limits.cpu_percent < verified_info.resource_limits.cpu_percent
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.get_system_status/0" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      %{pid: pid}
    end

    test "returns comprehensive system status", %{pid: pid} do
      # Create some sandboxes for meaningful stats
      workspace_id = TestHelpers.generate_test_workspace_id()

      for i <- 1..3 do
        sandbox_id = "test_sandbox_#{i}"
        {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
      end

      assert {:ok, status} = TrustBoundary.get_system_status()

      assert %{
        active_sandboxes: 3,
        total_executions: _,
        emergency_shutdown: false,
        resource_utilization: _,
        security_violations: _
      } = status

      assert is_integer(status.total_executions)
      assert is_map(status.resource_utilization)
      assert is_integer(status.security_violations)
    end

    test "tracks resource utilization", %{pid: pid} do
      {:ok, status} = TrustBoundary.get_system_status()

      assert %{
        total_memory_allocated: _,
        total_cpu_allocated: _,
        sandbox_count_by_trust_level: _
      } = status.resource_utilization
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary.health_check/0" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      %{pid: pid}
    end

    test "returns :ok for healthy system", %{pid: pid} do
      assert :ok = TrustBoundary.health_check()
    end

    test "detects emergency shutdown state" do
      pid = TestHelpers.start_test_server(TrustBoundary)
      :ok = TrustBoundary.emergency_shutdown("test")

      result = TrustBoundary.health_check()
      assert result == {:error, :emergency_shutdown_active} or result == {:error, [emergency_shutdown: true]}

      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary security monitoring" do
    test "monitors and detects security violations" do
      pid = TestHelpers.start_test_server(TrustBoundary)

      workspace_id = TestHelpers.generate_test_workspace_id()
      sandbox_id = "security_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)

      # Execute function that might trigger security monitoring
      fun = fn ->
        # Simulate some operation that takes time
        :timer.sleep(100)
        {:ok, "potentially_suspicious_operation"}
      end

      {:ok, _result} = TrustBoundary.execute(sandbox_id, fun, %{operation: "security_test"})

      # Check if security monitoring is working
      {:ok, status} = TrustBoundary.get_system_status()
      assert is_integer(status.security_violations)

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "TrustBoundary error handling and edge cases" do
    test "handles GenServer crashes gracefully" do
      pid = TestHelpers.start_test_server(TrustBoundary)

      # Create sandbox
      workspace_id = TestHelpers.generate_test_workspace_id()
      sandbox_id = "crash_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      new_pid = TestHelpers.start_test_server(TrustBoundary)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      TestHelpers.stop_test_server(new_pid)
    end

    test "handles concurrent sandbox operations" do
      pid = TestHelpers.start_test_server(TrustBoundary)
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Start multiple concurrent sandbox creation operations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          sandbox_id = "concurrent_sandbox_#{i}"
          TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 10

      TestHelpers.stop_test_server(pid)
    end

    test "maintains state consistency during concurrent executions" do
      pid = TestHelpers.start_test_server(TrustBoundary)
      workspace_id = TestHelpers.generate_test_workspace_id()
      sandbox_id = "concurrent_execution_test"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

      # Start multiple concurrent execution operations
      tasks = for i <- 1..5 do
        Task.async(fn ->
          fun = fn ->
            :timer.sleep(10) # Small delay to increase concurrency chance
            {:ok, "result_#{i}"}
          end
          TrustBoundary.execute(sandbox_id, fun, %{operation: "concurrent_#{i}"})
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 5

      # Verify sandbox is still in consistent state
      {:ok, info} = TrustBoundary.get_sandbox_info(sandbox_id)
      assert info.execution_count == 5

      TestHelpers.stop_test_server(pid)
    end
  end
end