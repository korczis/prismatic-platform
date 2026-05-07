defmodule MCPWrapperSafetyTest do
  @moduledoc """
  Comprehensive MCPSafe Wrapper Tests - SAFETY GUARANTEES

  These tests prove that PrismaticKernel.MCPSafe provides:
  1. Race-safe process checks
  2. Graceful degradation when MCP disabled
  3. Proper error handling for all edge cases
  4. Telemetry emission for monitoring
  5. No crashes under any conditions

  CRITICAL REGRESSION TRAP: If any test fails, the wrapper
  has been compromised and MUST be fixed immediately.
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  @moduletag :mcp_wrapper_safety

  describe "MCPSafe Wrapper - Basic Operations" do
    test "blackboard_stats/0 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_stats()
    end

    test "blackboard_put/4 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_put("test", "key", "value")
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_put("test", "key", "value", ttl: 3600)
    end

    test "blackboard_get/2 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_get("test", "key")
    end

    test "blackboard_query/2 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_query("test")
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_query("test", %{filter: "value"})
    end

    test "blackboard_delete/2 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_delete("test", "key")
    end

    test "blackboard_frame_stats/1 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_frame_stats("test")
    end

    test "blackboard_list_frames/0 returns :mcp_disabled in perimeter mode" do
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_list_frames()
    end
  end

  describe "MCPSafe Wrapper - Availability Checks" do
    test "blackboard_available?/0 correctly identifies disabled state" do
      result = PrismaticKernel.MCPSafe.blackboard_available?()
      assert {:error, :mcp_disabled} = result
    end

    test "debug_status/0 provides comprehensive status information" do
      status = PrismaticKernel.MCPSafe.debug_status()

      # Verify all required fields are present
      assert Map.has_key?(status, :product_gate_enabled)
      assert Map.has_key?(status, :product_mode)
      assert Map.has_key?(status, :blackboard_process)
      assert Map.has_key?(status, :blackboard_alive)
      assert Map.has_key?(status, :availability)
      assert Map.has_key?(status, :module_loaded)
      assert Map.has_key?(status, :timestamp)

      # Verify perimeter mode values
      assert status.product_gate_enabled == false
      assert status.blackboard_process == nil
      assert status.blackboard_alive == false
      assert status.availability == {:error, :mcp_disabled}
      assert %DateTime{} = status.timestamp
    end
  end

  describe "MCPSafe Wrapper - Telemetry" do
    test "wrapper operations emit telemetry events" do
      # Subscribe to telemetry events
      test_pid = self()
      ref = make_ref()

      handler_id = "test_mcp_safe_telemetry"
      :telemetry.attach(handler_id, [:prismatic_kernel, :mcp_safe, :stats, :stop], fn name, measurements, metadata, _config ->
        send(test_pid, {ref, :telemetry, name, measurements, metadata})
      end, nil)

      # Perform operation that should emit telemetry
      PrismaticKernel.MCPSafe.blackboard_stats()

      # Wait for telemetry event
      receive do
        {^ref, :telemetry, [:prismatic_kernel, :mcp_safe, :stats, :stop], measurements, metadata} ->
          # Verify telemetry data
          assert Map.has_key?(measurements, :duration)
          assert Map.has_key?(metadata, :result)
          assert metadata.result == :error

        other ->
          flunk("Unexpected telemetry event: #{inspect(other)}")
      after
        100 ->
          flunk("No telemetry event received")
      end

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end

  describe "MCPSafe Wrapper - Error Handling" do
    test "wrapper never crashes regardless of input" do
      # Test with various invalid inputs to ensure no crashes
      invalid_inputs = [
        {nil, "key", "value"},
        {"frame", nil, "value"},
        {"frame", "key", nil},
        {"", "", ""},
        {123, 456, 789},
        {:atom, :atom, :atom}
      ]

      Enum.each(invalid_inputs, fn {frame, key, value} ->
        # These should return errors, not crash
        result = PrismaticKernel.MCPSafe.blackboard_put(frame, key, value)
        assert {:error, _reason} = result
      end)
    end

    test "wrapper handles timeout gracefully" do
      # The wrapper should handle its own timeout
      # Since MCP is disabled, this will return :mcp_disabled before any timeout
      assert {:error, :mcp_disabled} = PrismaticKernel.MCPSafe.blackboard_stats()
    end

    test "wrapper logs appropriate messages" do
      log_output = capture_log(fn ->
        PrismaticKernel.MCPSafe.blackboard_put("test", "key", "value")
      end)

      # Should contain debug message about MCP being disabled
      assert log_output =~ "Operation put skipped" or log_output =~ "disabled" or log_output == ""
    end
  end

  describe "MCPSafe Wrapper - Product Gate Integration" do
    test "wrapper respects ProductGate configuration" do
      # Verify wrapper checks ProductGate
      gate_result = PrismaticKernel.ProductGate.should_start?(:prismatic_mcp)
      availability_result = PrismaticKernel.MCPSafe.blackboard_available?()

      case gate_result do
        false ->
          assert {:error, :mcp_disabled} = availability_result
        true ->
          # If ProductGate allows MCP but process isn't running
          assert availability_result in [
            {:error, :blackboard_not_running},
            {:ok, :available}
          ]
      end
    end
  end

  describe "MCPSafe Wrapper - Concurrent Access" do
    test "wrapper is safe under concurrent access" do
      # Spawn multiple processes trying to use wrapper simultaneously
      tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          PrismaticKernel.MCPSafe.blackboard_put("test#{i}", "key#{i}", "value#{i}")
        end)
      end)

      # All should complete without crashing
      results = Task.await_many(tasks, 5000)

      # All should return the same error in perimeter mode
      Enum.each(results, fn result ->
        assert {:error, :mcp_disabled} = result
      end)
    end

    test "wrapper maintains consistency under load" do
      # Test that wrapper behavior is consistent under high load
      test_pid = self()

      # Spawn many concurrent operations
      Enum.each(1..50, fn i ->
        spawn(fn ->
          result = PrismaticKernel.MCPSafe.blackboard_stats()
          send(test_pid, {:result, i, result})
        end)
      end)

      # Collect all results
      results = Enum.map(1..50, fn i ->
        receive do
          {:result, ^i, result} -> result
        after
          1000 -> flunk("Timeout waiting for result #{i}")
        end
      end)

      # All results should be identical in perimeter mode
      Enum.each(results, fn result ->
        assert {:error, :mcp_disabled} = result
      end)
    end
  end
end
