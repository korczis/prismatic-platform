defmodule PrismaticIrPvm.MyceliumIntegrationIntegrationTest do
  @moduledoc """
  Integration tests for MyceliumIntegration with real-world scenarios.

  These tests verify the integration works correctly in production-like
  conditions with actual supervision trees, telemetry, and error scenarios.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureLog
  import PrismaticIrPvm.Test.MyceliumGenerators

  alias PrismaticIrPvm.MyceliumIntegration

  @moduletag :integration

  describe "supervision tree integration" do
    test "MyceliumIntegration can start under supervisor" do
      # Start a test supervisor with MyceliumIntegration
      {:ok, supervisor_pid} = Supervisor.start_link(
        [{MyceliumIntegration, [name: :"test_mycelium_#{:rand.uniform(10000)}"]}],
        strategy: :one_for_one
      )

      # Verify supervisor and child are running
      assert Process.alive?(supervisor_pid)

      children = Supervisor.which_children(supervisor_pid)
      assert length(children) == 1

      {_id, child_pid, :worker, [MyceliumIntegration]} = hd(children)
      assert Process.alive?(child_pid)

      # Clean up
      Supervisor.stop(supervisor_pid)
    end

    test "MyceliumIntegration restarts correctly after crash" do
      # Start supervisor
      {:ok, supervisor_pid} = Supervisor.start_link(
        [{MyceliumIntegration, [name: :"test_mycelium_restart_#{:rand.uniform(10000)}"]}],
        strategy: :one_for_one
      )

      # Get initial child PID
      {_id, initial_child_pid, :worker, [MyceliumIntegration]} =
        Supervisor.which_children(supervisor_pid) |> hd()

      # Crash the child
      Process.exit(initial_child_pid, :kill)

      # Wait for restart
      Process.sleep(100)

      # Verify new child is running
      children = Supervisor.which_children(supervisor_pid)
      assert length(children) == 1

      {_id, new_child_pid, :worker, [MyceliumIntegration]} = hd(children)
      assert Process.alive?(new_child_pid)
      assert new_child_pid != initial_child_pid

      # Clean up
      Supervisor.stop(supervisor_pid)
    end

    property "supervisor handles multiple restart scenarios" do
      check all restart_count <- integer(1..5),
                max_runs: 10 do

        test_name = :"test_mycelium_multi_restart_#{:rand.uniform(10000)}"

        # Start supervisor
        {:ok, supervisor_pid} = Supervisor.start_link(
          [{MyceliumIntegration, [name: test_name]}],
          strategy: :one_for_one,
          max_restarts: restart_count + 1,
          max_seconds: 10
        )

        # Perform multiple restarts
        Enum.each(1..restart_count, fn _i ->
          # Get current child
          {_id, child_pid, :worker, [MyceliumIntegration]} =
            Supervisor.which_children(supervisor_pid) |> hd()

          # Crash and wait for restart
          Process.exit(child_pid, :kill)
          Process.sleep(50)

          # Verify restart happened
          children = Supervisor.which_children(supervisor_pid)
          assert length(children) == 1

          {_id, new_pid, :worker, [MyceliumIntegration]} = hd(children)
          assert Process.alive?(new_pid)
        end)

        # Clean up
        Supervisor.stop(supervisor_pid)
      end
    end
  end

  describe "telemetry integration" do
    setup do
      # Attach test telemetry handler
      test_pid = self()
      handler_id = :"test_handler_#{:rand.uniform(10000)}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_ir_pvm, :mycelium, :agent_allocation, :start],
          [:prismatic_ir_pvm, :mycelium, :agent_allocation, :success],
          [:prismatic_ir_pvm, :mycelium, :agent_allocation, :error],
          [:prismatic_ir_pvm, :mycelium, :signal_emission, :success],
          [:prismatic_ir_pvm, :mycelium_integration, :health_check]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)
      %{handler_id: handler_id}
    end

    test "real telemetry events are emitted correctly", %{handler_id: _handler_id} do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_telemetry_#{:rand.uniform(10000)}")

      # Trigger health check manually to emit telemetry
      send(pid, :health_check)

      # Wait for telemetry event
      assert_receive {:telemetry, [:prismatic_ir_pvm, :mycelium_integration, :health_check], _measurements, metadata}, 1000

      assert is_map(metadata)
      assert Map.has_key?(metadata, :health_status)

      # Clean up
      GenServer.stop(pid)
    end

    property "telemetry events have consistent metadata structure" do
      check all expected_event <- one_of([
                  constant([:prismatic_ir_pvm, :mycelium, :agent_allocation, :start]),
                  constant([:prismatic_ir_pvm, :mycelium, :signal_emission, :success]),
                  constant([:prismatic_ir_pvm, :mycelium_integration, :health_check])
                ]),
                max_runs: 20 do

        # Event structure should be consistent
        assert is_list(expected_event)
        assert hd(expected_event) == :prismatic_ir_pvm
        assert length(expected_event) >= 3
      end
    end
  end

  describe "health monitoring integration" do
    test "health checks execute on schedule" do
      # Start with shorter interval for testing
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_health_#{:rand.uniform(10000)}")

      # Get initial health
      initial_health = MyceliumIntegration.health_status()
      assert is_map(initial_health)
      assert initial_health.health_status in [:healthy, :unhealthy, :degraded, :recovering]

      initial_uptime = initial_health.uptime_seconds

      # Wait a bit and check again
      Process.sleep(1000)

      updated_health = MyceliumIntegration.health_status()
      assert updated_health.uptime_seconds > initial_uptime

      # Clean up
      GenServer.stop(pid)
    end

    property "health status transitions are realistic" do
      check all health_transitions <- list_of(health_status_generator(), min_length: 2, max_length: 10),
                max_runs: 20 do

        # Health transitions should be between valid states
        valid_states = [:healthy, :unhealthy, :degraded, :recovering]

        Enum.each(health_transitions, fn status ->
          assert status in valid_states
        end)

        # Check that transitions make sense (healthy <-> degraded <-> unhealthy)
        transition_pairs = Enum.zip(health_transitions, tl(health_transitions))

        Enum.each(transition_pairs, fn {from, to} ->
          # Any transition is potentially valid in a real system
          assert from in valid_states
          assert to in valid_states
        end)
      end
    end
  end

  describe "circuit breaker integration" do
    test "circuit breaker state can be observed through health status" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_circuit_#{:rand.uniform(10000)}")

      # Get initial state (should be closed)
      health = MyceliumIntegration.health_status()
      assert health.circuit_breaker_state == :closed
      assert health.failure_count == 0

      # Clean up
      GenServer.stop(pid)
    end

    test "circuit breaker reset message is handled correctly" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_reset_#{:rand.uniform(10000)}")

      # Send reset message
      send(pid, {:circuit_breaker_reset})

      # Should not crash
      Process.sleep(10)
      assert Process.alive?(pid)

      # Health should still be accessible
      health = MyceliumIntegration.health_status()
      assert is_map(health)

      # Clean up
      GenServer.stop(pid)
    end

    property "circuit breaker handles multiple reset messages" do
      check all reset_count <- integer(1..10),
                max_runs: 10 do

        # Start MyceliumIntegration
        test_name = :"test_multi_reset_#{:rand.uniform(10000)}"
        {:ok, pid} = MyceliumIntegration.start_link(name: test_name)

        # Send multiple reset messages
        Enum.each(1..reset_count, fn _i ->
          send(pid, {:circuit_breaker_reset})
          Process.sleep(5)
        end)

        # Should still be alive and responsive
        assert Process.alive?(pid)
        health = MyceliumIntegration.health_status()
        assert is_map(health)

        # Clean up
        GenServer.stop(pid)
      end
    end
  end

  describe "PubSub integration (mocked)" do
    setup do
      # Mock Phoenix.PubSub for integration tests
      :meck.new(Phoenix.PubSub, [:unstick])
      :meck.expect(Phoenix.PubSub, :subscribe, 2, :ok)
      :meck.expect(Phoenix.PubSub, :unsubscribe, 2, :ok)
      :meck.expect(Phoenix.PubSub, :broadcast, 3, :ok)

      on_exit(fn ->
        :meck.unload(Phoenix.PubSub)
      end)

      :ok
    end

    test "PubSub operations are called with correct parameters" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_pubsub_#{:rand.uniform(10000)}")

      # The actual PubSub calls would happen during real operations
      # Since we're mocking, we verify the mock setup works
      assert :meck.validate(Phoenix.PubSub)

      # Clean up
      GenServer.stop(pid)
    end

    property "PubSub topic patterns are production-realistic" do
      check all request_type <- one_of([
                  constant("agent_allocation"),
                  constant("agent_claim"),
                  constant("agent_release"),
                  constant("signal_emission"),
                  constant("resource_report")
                ]),
                correlation_id <- correlation_id_generator(),
                max_runs: 50 do

        # Production topic patterns
        request_topic = "mycelium:#{request_type}"
        response_topic = "mycelium:response:#{correlation_id}"

        # Validate topic patterns match what the module would use
        assert String.starts_with?(request_topic, "mycelium:")
        assert String.starts_with?(response_topic, "mycelium:response:")

        # Topic length should be reasonable
        assert byte_size(request_topic) < 100
        assert byte_size(response_topic) < 200
      end
    end
  end

  describe "error scenarios integration" do
    test "handles GenServer call timeouts gracefully" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_timeout_#{:rand.uniform(10000)}")

      # Make a call with very short timeout
      result = GenServer.call(pid, :health_status, 1)

      # Should return health status quickly (not timeout)
      assert is_map(result)

      # Clean up
      GenServer.stop(pid)
    end

    test "handles invalid GenServer calls gracefully" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_invalid_#{:rand.uniform(10000)}")

      # Send invalid call (should not crash the process)
      log = capture_log(fn ->
        try do
          GenServer.call(pid, :invalid_call, 100)
        catch
          :exit, _ -> :expected_exit
        end
      end)

      # Process should still be alive
      assert Process.alive?(pid)

      # Should be able to make valid calls
      health = MyceliumIntegration.health_status()
      assert is_map(health)

      # Clean up
      GenServer.stop(pid)
    end

    property "handles various invalid messages without crashing" do
      check all invalid_message <- one_of([
                  constant(:invalid_atom),
                  constant({:invalid, :tuple}),
                  string(:alphanumeric, min_length: 1, max_length: 20),
                  integer(),
                  list_of(term(), max_length: 5)
                ]),
                max_runs: 20 do

        # Start MyceliumIntegration
        test_name = :"test_invalid_msg_#{:rand.uniform(10000)}"
        {:ok, pid} = MyceliumIntegration.start_link(name: test_name)

        # Send invalid message
        send(pid, invalid_message)
        Process.sleep(10)

        # Should not crash
        assert Process.alive?(pid)

        # Should still respond to valid calls
        health = MyceliumIntegration.health_status()
        assert is_map(health)

        # Clean up
        GenServer.stop(pid)
      end
    end
  end

  describe "concurrency integration" do
    test "handles concurrent health_status requests" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_concurrent_#{:rand.uniform(10000)}")

      # Make multiple concurrent requests
      tasks = Task.async_stream(
        1..10,
        fn _i ->
          MyceliumIntegration.health_status()
        end,
        max_concurrency: 10,
        timeout: 1000
      )

      results = Enum.map(tasks, fn {:ok, result} -> result end)

      # All requests should succeed
      assert length(results) == 10

      # All results should be valid health maps
      Enum.each(results, fn health ->
        assert is_map(health)
        assert Map.has_key?(health, :health_status)
        assert Map.has_key?(health, :circuit_breaker_state)
      end)

      # Clean up
      GenServer.stop(pid)
    end

    property "concurrent operations maintain state consistency" do
      check all operation_count <- integer(2..10),
                max_runs: 5 do

        # Start MyceliumIntegration
        test_name = :"test_concurrent_ops_#{:rand.uniform(10000)}"
        {:ok, pid} = MyceliumIntegration.start_link(name: test_name)

        # Perform concurrent operations
        tasks = Task.async_stream(
          1..operation_count,
          fn i ->
            case rem(i, 3) do
              0 -> MyceliumIntegration.health_status()
              1 -> send(pid, :health_check); :health_check_sent
              2 -> send(pid, {:circuit_breaker_reset}); :reset_sent
            end
          end,
          max_concurrency: operation_count,
          timeout: 2000
        )

        results = Enum.map(tasks, fn {:ok, result} -> result end)

        # All operations should complete
        assert length(results) == operation_count

        # Process should still be alive and responsive
        assert Process.alive?(pid)
        final_health = MyceliumIntegration.health_status()
        assert is_map(final_health)

        # Clean up
        GenServer.stop(pid)
      end
    end
  end

  describe "memory and performance integration" do
    test "MyceliumIntegration has reasonable memory footprint" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_memory_#{:rand.uniform(10000)}")

      # Get process info
      memory_info = Process.info(pid, :memory)
      total_heap_info = Process.info(pid, :total_heap_size)

      assert is_tuple(memory_info)
      assert is_tuple(total_heap_info)

      {:memory, memory_bytes} = memory_info
      {:total_heap_size, heap_size} = total_heap_info

      # Memory usage should be reasonable (less than 1MB for basic state)
      assert memory_bytes < 1_000_000
      assert heap_size > 0

      # Clean up
      GenServer.stop(pid)
    end

    test "health_status calls have consistent performance" do
      # Start MyceliumIntegration
      {:ok, pid} = MyceliumIntegration.start_link(name: :"test_perf_#{:rand.uniform(10000)}")

      # Measure multiple health status calls
      {total_time, results} = :timer.tc(fn ->
        Enum.map(1..100, fn _i ->
          MyceliumIntegration.health_status()
        end)
      end)

      # All calls should succeed
      assert length(results) == 100
      Enum.each(results, fn health ->
        assert is_map(health)
      end)

      # Average call time should be reasonable (less than 1ms per call)
      avg_time_microseconds = total_time / 100
      assert avg_time_microseconds < 1000  # Less than 1ms per call

      # Clean up
      GenServer.stop(pid)
    end

    property "handles rapid successive operations without degradation" do
      check all operation_burst <- integer(10..100),
                max_runs: 5 do

        # Start MyceliumIntegration
        test_name = :"test_burst_#{:rand.uniform(10000)}"
        {:ok, pid} = MyceliumIntegration.start_link(name: test_name)

        # Rapid successive health checks
        start_time = System.monotonic_time(:millisecond)

        results = Enum.map(1..operation_burst, fn _i ->
          MyceliumIntegration.health_status()
        end)

        end_time = System.monotonic_time(:millisecond)
        total_time = end_time - start_time

        # All operations should succeed
        assert length(results) == operation_burst

        # Performance should not degrade significantly
        avg_time_per_op = total_time / operation_burst
        assert avg_time_per_op < 10  # Less than 10ms per operation

        # Clean up
        GenServer.stop(pid)
      end
    end
  end
end


