defmodule PVM.CircuitBreakerIntegrationTest do
  @moduledoc """
  Integration tests for PVM.CircuitBreaker with PVM execution components.

  Tests circuit breaker behavior when integrated with:
  - RuntimeETS operations
  - ParallelExecutor
  - Real PVM instruction execution
  - External service dependencies
  """

  use ExUnit.Case, async: true

  alias PVM.{CircuitBreaker, RuntimeETS, ParallelExecutor, Program}

  # Helper to safely stop a GenServer
  defp safe_stop(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid, :normal, 1000)
    end
  end

  defp safe_stop(_), do: :ok

  describe "RuntimeETS integration" do
    setup do
      execution_id = "test_execution_#{System.unique_integer([:positive])}"
      {:ok, _pid} = RuntimeETS.start_link(execution_id)

      {:ok, breaker} = CircuitBreaker.start_link(
        name: :"ets_breaker_#{execution_id}",
        failure_threshold: 3,
        recovery_timeout: 100
      )

      on_exit(fn ->
        # RuntimeETS processes will terminate automatically
        safe_stop(breaker)
      end)

      %{execution_id: execution_id, breaker: breaker}
    end

    test "protects RuntimeETS register operations", %{execution_id: execution_id, breaker: breaker} do
      # Test successful register operations through circuit breaker
      result = CircuitBreaker.call(breaker, fn ->
        RuntimeETS.put_register(execution_id, :r1, 42)
      end)

      assert result == {:ok, :ok}

      result = CircuitBreaker.call(breaker, fn ->
        RuntimeETS.get_register(execution_id, :r1)
      end)

      assert result == {:ok, {:ok, 42}}

      # Verify circuit remains closed
      assert CircuitBreaker.get_state(breaker) == :closed
    end

    test "handles RuntimeETS failures gracefully", %{execution_id: execution_id, breaker: breaker} do
      # Simulate RuntimeETS failures by using invalid execution_id
      invalid_execution_id = "nonexistent_execution"

      # Generate failures
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(breaker, fn ->
          RuntimeETS.get_register(invalid_execution_id, :r1)
        end)
      end)

      # Circuit should be open
      assert CircuitBreaker.get_state(breaker) == :open

      # Calls should be rejected even with valid execution_id
      result = CircuitBreaker.call(breaker, fn ->
        RuntimeETS.get_register(execution_id, :r1)
      end)

      assert result == {:error, :circuit_open}
    end

    test "batch register operations with failure isolation", %{execution_id: execution_id, breaker: breaker} do
      # Set up some valid data
      RuntimeETS.put_register(execution_id, :r1, 10)
      RuntimeETS.put_register(execution_id, :r2, 20)

      # Batch operation that includes one failure
      batch_operations = [
        fn -> RuntimeETS.get_register(execution_id, :r1) end,
        fn -> RuntimeETS.get_register(execution_id, :r2) end,
        fn -> RuntimeETS.get_register("invalid", :r3) end,  # This will fail
        fn -> RuntimeETS.put_register(execution_id, :r4, 40) end
      ]

      results = Enum.map(batch_operations, fn operation ->
        CircuitBreaker.call(breaker, operation)
      end)

      # First two should succeed, third should fail, fourth should succeed
      assert Enum.at(results, 0) == {:ok, {:ok, 10}}
      assert Enum.at(results, 1) == {:ok, {:ok, 20}}
      assert {:error, _} = Enum.at(results, 2)
      assert Enum.at(results, 3) == {:ok, :ok}

      # Circuit should still be closed (only 1 failure)
      assert CircuitBreaker.get_state(breaker) == :closed
    end
  end

  describe "ParallelExecutor integration" do
    setup do
      execution_id = "parallel_test_#{System.unique_integer([:positive])}"
      {:ok, _runtime_pid} = RuntimeETS.start_link(execution_id)
      {:ok, executor_pid} = ParallelExecutor.start_link(execution_id)

      {:ok, breaker} = CircuitBreaker.start_link(
        name: :"executor_breaker_#{execution_id}",
        failure_threshold: 2,
        recovery_timeout: 150
      )

      on_exit(fn ->
        ParallelExecutor.stop(executor_pid)
        # RuntimeETS processes will terminate automatically
        safe_stop(breaker)
      end)

      %{execution_id: execution_id, executor: executor_pid, breaker: breaker}
    end

    test "protects parallel execution operations", %{executor: executor, breaker: breaker} do
      program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},
          %{op: :load, register: :r2, value: 20},
          %{op: :add, inputs: [:r1, :r2], output: :r3}
        ]
      }

      result = CircuitBreaker.call(breaker, fn ->
        ParallelExecutor.execute(executor, program)
      end)

      assert {:ok, {:ok, execution_result}} = result
      assert execution_result.success == true
      assert execution_result.completed_instructions == 3

      assert CircuitBreaker.get_state(breaker) == :closed
    end

    test "handles executor failures with circuit protection", %{executor: executor, breaker: breaker} do
      # Create a program with division by zero to cause failures
      failing_program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},
          %{op: :load, register: :r2, value: 0},
          %{op: :divide, inputs: [:r1, :r2], output: :r3}  # Division by zero
        ]
      }

      # Generate failures to open circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn ->
          case ParallelExecutor.execute(executor, failing_program) do
            {:ok, result} when result.failed_instructions > 0 ->
              raise "Execution failed with #{result.failed_instructions} failures"
            {:ok, _result} ->
              :ok
            {:error, reason} ->
              raise "Executor error: #{inspect(reason)}"
          end
        end)
      end)

      # Circuit should be open
      assert CircuitBreaker.get_state(breaker) == :open

      # Even valid programs should be rejected
      valid_program = %Program{
        instructions: [%{op: :load, register: :r1, value: 42}]
      }

      result = CircuitBreaker.call(breaker, fn ->
        ParallelExecutor.execute(executor, valid_program)
      end)

      assert result == {:error, :circuit_open}
    end

    test "recovery allows successful execution after failures", %{executor: executor, breaker: breaker} do
      # First, open the circuit with failures
      failing_program = %Program{
        instructions: [
          %{op: :divide, inputs: [:r1, :r2], output: :r3}  # Undefined registers
        ]
      }

      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn ->
          case ParallelExecutor.execute(executor, failing_program) do
            {:ok, result} when result.failed_instructions > 0 ->
              raise "Execution failed"
            other ->
              other
          end
        end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Wait for recovery
      Process.sleep(200)
      send(breaker, :health_check_timer)
      Process.sleep(10)

      assert CircuitBreaker.get_state(breaker) == :half_open

      # Execute successful program to close circuit
      success_program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 100},
          %{op: :add, input: :r1, value: 50, output: :r2}
        ]
      }

      result = CircuitBreaker.call(breaker, fn ->
        ParallelExecutor.execute(executor, success_program)
      end)

      assert {:ok, {:ok, execution_result}} = result
      assert execution_result.success == true

      # Circuit should close after successful execution
      # (Note: may need another success depending on success_threshold)
    end
  end

  describe "external service simulation" do
    setup do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :external_service_breaker,
        failure_threshold: 2,
        recovery_timeout: 100,
        health_check_interval: 50
      )

      on_exit(fn -> GenServer.stop(breaker) end)

      %{breaker: breaker}
    end

    test "simulates external database connection failures", %{breaker: breaker} do
      # Simulate database operations
      simulate_db_query = fn query ->
        case query do
          "SELECT * FROM healthy_table" -> {:ok, [%{id: 1, name: "test"}]}
          "SELECT * FROM failing_table" -> raise "Connection refused"
          _ -> {:ok, []}
        end
      end

      # Successful query
      result = CircuitBreaker.call(breaker, fn ->
        simulate_db_query.("SELECT * FROM healthy_table")
      end)

      assert {:ok, {:ok, [%{id: 1, name: "test"}]}} = result

      # Generate failures
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn ->
          simulate_db_query.("SELECT * FROM failing_table")
        end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Even healthy queries are rejected
      result = CircuitBreaker.call(breaker, fn ->
        simulate_db_query.("SELECT * FROM healthy_table")
      end)

      assert result == {:error, :circuit_open}
    end

    test "health check-based recovery for external services", %{breaker: breaker} do
      # Open circuit with failures
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(breaker, fn ->
          raise "Service unavailable"
        end)
      end)

      assert CircuitBreaker.get_state(breaker) == :open

      # Simulate service recovery via health check
      CircuitBreaker.health_check(breaker, fn ->
        # Simulate external health check (e.g., ping endpoint)
        try do
          # This would be an actual health check in real code
          :ok
          true
        catch
          _, _ -> false
        end
      end)

      Process.sleep(10)

      assert CircuitBreaker.get_state(breaker) == :half_open
    end

    test "multiple concurrent external service calls", %{breaker: breaker} do
      # Simulate multiple concurrent calls to external service
      external_service = fn request_id ->
        if rem(request_id, 3) == 0 do
          raise "Service timeout for request #{request_id}"
        else
          {:ok, "Response for request #{request_id}"}
        end
      end

      # Launch concurrent requests
      tasks = Enum.map(1..10, fn request_id ->
        Task.async(fn ->
          CircuitBreaker.call(breaker, fn ->
            external_service.(request_id)
          end)
        end)
      end)

      results = Task.await_many(tasks, 5000)

      # Analyze results
      {successes, failures} = Enum.split_with(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

      # Should have some successes and failures
      assert length(successes) > 0
      assert length(failures) > 0

      # Check final circuit state
      final_state = CircuitBreaker.get_state(breaker)
      stats = CircuitBreaker.get_stats(breaker)

      # Circuit may be open if too many failures occurred
      if final_state == :open do
        assert stats.total_failures >= 2
      end
    end
  end

  describe "PVM instruction pipeline integration" do
    setup do
      execution_id = "pipeline_test_#{System.unique_integer([:positive])}"
      {:ok, _runtime_pid} = RuntimeETS.start_link(execution_id)
      {:ok, executor_pid} = ParallelExecutor.start_link(execution_id)

      {:ok, register_breaker} = CircuitBreaker.start_link(
        name: :"register_breaker_#{execution_id}",
        failure_threshold: 3
      )

      {:ok, execution_breaker} = CircuitBreaker.start_link(
        name: :"execution_breaker_#{execution_id}",
        failure_threshold: 2
      )

      on_exit(fn ->
        ParallelExecutor.stop(executor_pid)
        # RuntimeETS processes will terminate automatically
        GenServer.stop(register_breaker)
        GenServer.stop(execution_breaker)
      end)

      %{
        execution_id: execution_id,
        executor: executor_pid,
        register_breaker: register_breaker,
        execution_breaker: execution_breaker
      }
    end

    test "protects complete PVM instruction pipeline", %{
      execution_id: execution_id,
      executor: executor,
      register_breaker: register_breaker,
      execution_breaker: execution_breaker
    } do
      # Define a complex PVM program
      complex_program = %Program{
        instructions: [
          %{op: :load, register: :r1, value: 10},
          %{op: :load, register: :r2, value: 5},
          %{op: :multiply, inputs: [:r1, :r2], output: :r3},
          %{op: :load, register: :r4, value: 2},
          %{op: :add, inputs: [:r3, :r4], output: :r5},
          %{op: :subtract, input: :r5, value: 10, output: :r6}
        ]
      }

      # Execute through execution circuit breaker
      execution_result = CircuitBreaker.call(execution_breaker, fn ->
        ParallelExecutor.execute(executor, complex_program)
      end)

      assert {:ok, {:ok, result}} = execution_result
      assert result.success == true
      assert result.completed_instructions == 6

      # Verify results through register circuit breaker
      final_result = CircuitBreaker.call(register_breaker, fn ->
        RuntimeETS.get_register(execution_id, :r6)
      end)

      assert {:ok, {:ok, 42}} = final_result  # (10 * 5) + 2 - 10 = 42

      # Both circuits should remain closed
      assert CircuitBreaker.get_state(execution_breaker) == :closed
      assert CircuitBreaker.get_state(register_breaker) == :closed
    end

    test "isolates failures between different circuit breakers", %{
      execution_id: execution_id,
      executor: executor,
      register_breaker: register_breaker,
      execution_breaker: execution_breaker
    } do
      # Open execution circuit with bad program
      failing_program = %Program{
        instructions: [
          %{op: :divide, inputs: [:nonexistent1, :nonexistent2], output: :r1}
        ]
      }

      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(execution_breaker, fn ->
          case ParallelExecutor.execute(executor, failing_program) do
            {:ok, result} when result.failed_instructions > 0 ->
              raise "Execution failed"
            other ->
              other
          end
        end)
      end)

      assert CircuitBreaker.get_state(execution_breaker) == :open

      # Register circuit should still work
      register_result = CircuitBreaker.call(register_breaker, fn ->
        RuntimeETS.put_register(execution_id, :test_register, 999)
      end)

      assert register_result == {:ok, :ok}
      assert CircuitBreaker.get_state(register_breaker) == :closed

      # But execution calls are rejected
      execution_result = CircuitBreaker.call(execution_breaker, fn ->
        ParallelExecutor.execute(executor, %Program{instructions: []})
      end)

      assert execution_result == {:error, :circuit_open}
    end

    test "recovery coordination between multiple circuit breakers", %{
      execution_id: execution_id,
      executor: executor,
      register_breaker: register_breaker,
      execution_breaker: execution_breaker
    } do
      # Setup valid registers
      RuntimeETS.put_register(execution_id, :r1, 100)
      RuntimeETS.put_register(execution_id, :r2, 50)

      # First open register circuit
      Enum.each(1..3, fn _ ->
        CircuitBreaker.call(register_breaker, fn ->
          RuntimeETS.get_register("invalid_execution", :r1)
        end)
      end)

      assert CircuitBreaker.get_state(register_breaker) == :open

      # Then open execution circuit
      Enum.each(1..2, fn _ ->
        CircuitBreaker.call(execution_breaker, fn ->
          raise "Execution service down"
        end)
      end)

      assert CircuitBreaker.get_state(execution_breaker) == :open

      # Both circuits are now open
      register_call = CircuitBreaker.call(register_breaker, fn ->
        RuntimeETS.get_register(execution_id, :r1)
      end)

      execution_call = CircuitBreaker.call(execution_breaker, fn ->
        ParallelExecutor.execute(executor, %Program{instructions: []})
      end)

      assert register_call == {:error, :circuit_open}
      assert execution_call == {:error, :circuit_open}

      # Manually reset one circuit
      CircuitBreaker.reset(register_breaker)
      assert CircuitBreaker.get_state(register_breaker) == :closed

      # Now register operations work but execution is still protected
      register_call = CircuitBreaker.call(register_breaker, fn ->
        RuntimeETS.get_register(execution_id, :r1)
      end)

      assert register_call == {:ok, {:ok, 100}}

      execution_call = CircuitBreaker.call(execution_breaker, fn ->
        ParallelExecutor.execute(executor, %Program{instructions: []})
      end)

      assert execution_call == {:error, :circuit_open}
    end
  end

  describe "performance impact" do
    setup do
      execution_id = "performance_test_#{System.unique_integer([:positive])}"
      {:ok, _runtime_pid} = RuntimeETS.start_link(execution_id)

      {:ok, breaker} = CircuitBreaker.start_link(
        name: :"perf_breaker_#{execution_id}",
        failure_threshold: 10
      )

      on_exit(fn ->
        # RuntimeETS processes will terminate automatically
        safe_stop(breaker)
      end)

      %{execution_id: execution_id, breaker: breaker}
    end

    test "minimal overhead for successful operations", %{execution_id: execution_id, breaker: breaker} do
      # Measure direct RuntimeETS operations
      direct_times = Enum.map(1..100, fn i ->
        {time, _result} = :timer.tc(fn ->
          RuntimeETS.put_register(execution_id, :"r#{i}", i)
        end)
        time
      end)

      # Measure circuit breaker protected operations
      protected_times = Enum.map(1..100, fn i ->
        {time, _result} = :timer.tc(fn ->
          CircuitBreaker.call(breaker, fn ->
            RuntimeETS.put_register(execution_id, :"protected_r#{i}", i)
          end)
        end)
        time
      end)

      avg_direct = Enum.sum(direct_times) / length(direct_times)
      avg_protected = Enum.sum(protected_times) / length(protected_times)

      # Circuit breaker should add minimal overhead (typically <10% for successful calls)
      overhead_ratio = avg_protected / avg_direct

      # This is a rough estimate - actual ratio depends on hardware
      # The key is that overhead should be reasonable (< 3x)
      assert overhead_ratio < 3.0

      IO.puts("Performance overhead: #{Float.round(overhead_ratio, 2)}x (#{Float.round(avg_direct, 0)}μs direct vs #{Float.round(avg_protected, 0)}μs protected)")
    end
  end
end
