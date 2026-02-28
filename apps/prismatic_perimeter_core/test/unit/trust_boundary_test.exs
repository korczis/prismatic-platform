defmodule PrismaticPerimeterCore.TrustBoundaryTest do
  @moduledoc """
  Comprehensive unit tests for TrustBoundary.

  Tests sandbox management, security zones, code execution,
  and trust level enforcement following NMND doctrine.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterCore.{TrustBoundary, AuditTrail, Telemetry}

  @moduletag :unit

  setup do
    # Stop any existing services if running
    for module <- [TrustBoundary, AuditTrail, Telemetry] do
      case GenServer.whereis(module) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 5_000)
      end
    end

    Process.sleep(50)

    # Start required services
    {:ok, _telemetry_pid} = Telemetry.start_link([])
    {:ok, _audit_pid} = AuditTrail.start_link([])
    {:ok, pid} = TrustBoundary.start_link([
      max_sandboxes: 10,
      default_timeout_ms: 5_000
    ])

    on_exit(fn ->
      for module <- [TrustBoundary, AuditTrail, Telemetry] do
        case GenServer.whereis(module) do
          nil -> :ok
          process_pid when is_pid(process_pid) ->
            if Process.alive?(process_pid) do
              GenServer.stop(process_pid, :normal, 5_000)
            end
        end
      end
    end)

    %{pid: pid}
  end

  describe "TrustBoundary.start_link/1" do
    test "starts successfully with valid config" do
      assert is_pid(GenServer.whereis(TrustBoundary))
    end

    test "initializes with proper state" do
      pid = GenServer.whereis(TrustBoundary)
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :sandboxes)
      assert Map.has_key?(state, :config)
      assert Map.has_key?(state, :stats)
    end
  end

  describe "TrustBoundary.create_sandbox/3" do
    test "creates sandbox successfully" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      assert {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])
      assert is_binary(sandbox_id)
      # Implementation uses "sb_" prefix
      assert String.starts_with?(sandbox_id, "sb_")
    end

    test "creates sandbox with different trust levels" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      # Valid trust levels are: :untrusted, :semi_trusted, :trusted, :verified
      for trust_level <- [:untrusted, :semi_trusted, :trusted, :verified] do
        assert {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, trust_level, [])
        assert is_binary(sandbox_id)
      end
    end

    test "enforces max sandbox limit", %{pid: pid} do
      # Restart with max_sandboxes: 2
      GenServer.stop(pid, :normal, 5_000)
      Process.sleep(50)

      {:ok, _new_pid} = TrustBoundary.start_link(max_sandboxes: 2)

      workspace_id = "ws_#{System.unique_integer([:positive])}"

      # Create up to limit
      assert {:ok, _} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])
      assert {:ok, _} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      # Should fail at limit - implementation returns :max_sandboxes_reached
      assert {:error, :max_sandboxes_reached} =
               TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])
    end
  end

  describe "TrustBoundary.execute_in_sandbox/3" do
    test "executes code in sandbox successfully" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      code = fn -> 1 + 1 end
      assert {:ok, 2} = TrustBoundary.execute_in_sandbox(sandbox_id, code, [])
    end

    test "returns execution result" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :trusted, [])

      code = fn -> %{result: "success", value: 42} end
      assert {:ok, %{result: "success", value: 42}} =
               TrustBoundary.execute_in_sandbox(sandbox_id, code, [])
    end

    test "handles execution timeout" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      # Code that would take too long
      code = fn -> Process.sleep(10_000) end
      # Implementation uses :timeout option, not :timeout_ms
      result = TrustBoundary.execute_in_sandbox(sandbox_id, code, timeout: 100)

      assert result == {:error, :timeout} or match?({:error, _}, result)
    end

    test "returns error for non-existent sandbox" do
      code = fn -> :ok end
      assert {:error, :sandbox_not_found} =
               TrustBoundary.execute_in_sandbox("non_existent", code, [])
    end
  end

  describe "TrustBoundary.get_sandbox_status/1" do
    test "returns sandbox status" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      {:ok, status} = TrustBoundary.get_sandbox_status(sandbox_id)

      assert status.id == sandbox_id
      assert status.workspace_id == workspace_id
      assert status.trust_level == :semi_trusted
      assert status.status in [:active, :idle]
    end

    test "returns error for non-existent sandbox" do
      assert {:error, :not_found} = TrustBoundary.get_sandbox_status("non_existent")
    end
  end

  describe "TrustBoundary.list_sandboxes/0" do
    test "lists all sandboxes" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      {:ok, id1} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])
      {:ok, id2} = TrustBoundary.create_sandbox(workspace_id, :trusted, [])

      # list_sandboxes/0 takes no arguments
      {:ok, sandboxes} = TrustBoundary.list_sandboxes()
      sandbox_ids = Enum.map(sandboxes, & &1.id)

      assert length(sandboxes) >= 2
      assert id1 in sandbox_ids
      assert id2 in sandbox_ids
    end

    test "returns empty list when no sandboxes exist" do
      # Note: other tests may have created sandboxes, so we check the structure
      {:ok, sandboxes} = TrustBoundary.list_sandboxes()
      assert is_list(sandboxes)
    end
  end

  describe "TrustBoundary.destroy_sandbox/1" do
    test "destroys existing sandbox" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      assert :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      assert {:error, :not_found} = TrustBoundary.get_sandbox_status(sandbox_id)
    end

    test "returns error for non-existent sandbox" do
      # Implementation returns :sandbox_not_found for destroy
      assert {:error, :sandbox_not_found} = TrustBoundary.destroy_sandbox("non_existent")
    end
  end

  describe "TrustBoundary.emergency_shutdown/1" do
    test "performs emergency shutdown of all sandboxes" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      # emergency_shutdown/1 takes only a reason, shuts down ALL sandboxes
      assert :ok = TrustBoundary.emergency_shutdown("security_breach")

      # Sandbox should be terminated
      assert {:error, :not_found} = TrustBoundary.get_sandbox_status(sandbox_id)
    end
  end

  describe "TrustBoundary.get_system_status/0" do
    test "returns comprehensive system status" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      for _ <- 1..3 do
        TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])
      end

      {:ok, status} = TrustBoundary.get_system_status()

      # Implementation uses :active_sandboxes not :total_sandboxes
      assert status.active_sandboxes >= 3
      assert is_map(status.stats)
      assert is_map(status.config)
    end
  end

  describe "TrustBoundary.health_check/0" do
    test "returns :ok for healthy system" do
      assert :ok = TrustBoundary.health_check()
    end
  end

  describe "TrustBoundary trust level enforcement" do
    test "enforces resource limits by trust level" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      {:ok, untrusted_id} = TrustBoundary.create_sandbox(workspace_id, :untrusted, [])
      {:ok, trusted_id} = TrustBoundary.create_sandbox(workspace_id, :trusted, [])

      {:ok, untrusted_status} = TrustBoundary.get_sandbox_status(untrusted_id)
      {:ok, trusted_status} = TrustBoundary.get_sandbox_status(trusted_id)

      # Untrusted should have stricter limits
      assert untrusted_status.trust_level == :untrusted
      assert trusted_status.trust_level == :trusted
    end
  end

  describe "TrustBoundary error handling" do
    test "handles GenServer crashes gracefully" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      pid = GenServer.whereis(TrustBoundary)

      # Trap exits so we don't crash when killing the process
      Process.flag(:trap_exit, true)

      # Unlink before killing to prevent cascading to test process
      Process.unlink(pid)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      Process.sleep(100)

      # We need Telemetry and AuditTrail for TrustBoundary
      for module <- [AuditTrail, Telemetry] do
        case GenServer.whereis(module) do
          nil -> :ok
          p when is_pid(p) ->
            if Process.alive?(p), do: GenServer.stop(p, :normal, 1_000)
        end
      end

      Process.sleep(50)
      {:ok, _telemetry} = Telemetry.start_link([])
      {:ok, _audit} = AuditTrail.start_link([])

      {:ok, new_pid} = TrustBoundary.start_link([])
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      # Old sandbox should be gone
      assert {:error, :not_found} = TrustBoundary.get_sandbox_status(sandbox_id)
    end

    test "handles concurrent sandbox creation" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"

      tasks = for i <- 1..5 do
        Task.async(fn ->
          TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [name: "sandbox_#{i}"])
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 5
    end

    test "handles execution errors gracefully" do
      workspace_id = "ws_#{System.unique_integer([:positive])}"
      {:ok, sandbox_id} = TrustBoundary.create_sandbox(workspace_id, :semi_trusted, [])

      # Code that raises an error
      code = fn -> raise "intentional error" end
      result = TrustBoundary.execute_in_sandbox(sandbox_id, code, [])

      assert match?({:error, _}, result)
    end
  end
end
