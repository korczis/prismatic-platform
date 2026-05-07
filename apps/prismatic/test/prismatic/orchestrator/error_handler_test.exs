defmodule Prismatic.Orchestrator.ErrorHandlerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{ErrorHandler, EventWriter, SnapshotManager}

  setup do
    # Ensure ETS table exists
    case :ets.whereis(:orchestrator_circuit_breakers) do
      :undefined ->
        :ets.new(:orchestrator_circuit_breakers, [:set, :public, :named_table])

      _ ->
        :ets.delete_all_objects(:orchestrator_circuit_breakers)
    end

    # Start required services
    start_supervised!(SnapshotManager)
    start_supervised!(EventWriter)

    :ok
  end

  describe "with_retry/2" do
    test "succeeds on first attempt" do
      result =
        ErrorHandler.with_retry(fn ->
          {:ok, "success"}
        end)

      assert {:ok, "success"} == result
    end

    test "retries on failure and eventually succeeds" do
      agent = Agent.start_link(fn -> 0 end)
      {:ok, pid} = agent

      result =
        ErrorHandler.with_retry(
          fn ->
            count = Agent.get_and_update(pid, fn c -> {c, c + 1} end)

            if count < 2 do
              raise "temporary failure"
            else
              {:ok, "success after retry"}
            end
          end,
          max_retries: 3,
          retry_delay_ms: 10
        )

      assert {:ok, "success after retry"} == result

      Agent.stop(pid)
    end

    test "returns error after max retries exceeded" do
      result =
        ErrorHandler.with_retry(
          fn ->
            raise "persistent failure"
          end,
          max_retries: 2,
          retry_delay_ms: 5
        )

      assert {:error, _} = result
    end

    test "uses exponential backoff strategy" do
      start_time = System.monotonic_time(:millisecond)

      ErrorHandler.with_retry(
        fn ->
          raise "failure"
        end,
        max_retries: 3,
        retry_delay_ms: 100,
        backoff_strategy: :exponential
      )

      elapsed = System.monotonic_time(:millisecond) - start_time

      # With exponential backoff: 100ms, 200ms, 400ms = 700ms total
      # Allow some margin for execution overhead
      assert elapsed >= 600 and elapsed < 1000
    end

    test "uses linear backoff strategy" do
      start_time = System.monotonic_time(:millisecond)

      ErrorHandler.with_retry(
        fn ->
          raise "failure"
        end,
        max_retries: 3,
        retry_delay_ms: 100,
        backoff_strategy: :linear
      )

      elapsed = System.monotonic_time(:millisecond) - start_time

      # With linear backoff: 100ms, 200ms, 300ms = 600ms total
      assert elapsed >= 500 and elapsed < 900
    end

    test "respects retriable_errors filter" do
      result =
        ErrorHandler.with_retry(
          fn ->
            {:error, :network_error}
          end,
          max_retries: 2,
          retry_delay_ms: 5,
          retriable_errors: [{:error, :timeout}]
        )

      # Should not retry since :network_error is not in retriable list
      assert {:error, {:error, :network_error}} == result
    end

    test "retries all errors when retriable_errors is :all" do
      agent = Agent.start_link(fn -> 0 end)
      {:ok, pid} = agent

      result =
        ErrorHandler.with_retry(
          fn ->
            count = Agent.get_and_update(pid, fn c -> {c, c + 1} end)

            if count < 2 do
              {:error, :any_error}
            else
              {:ok, "success"}
            end
          end,
          max_retries: 3,
          retry_delay_ms: 5,
          retriable_errors: :all
        )

      assert {:ok, "success"} == result

      Agent.stop(pid)
    end
  end

  describe "with_circuit_breaker/3" do
    test "executes successfully when circuit is closed" do
      result =
        ErrorHandler.with_circuit_breaker("test_service", fn ->
          {:ok, "success"}
        end)

      assert {:ok, "success"} == result
    end

    test "opens circuit after failure threshold" do
      # Cause 5 failures to open circuit
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "failing_service",
          fn ->
            raise "failure"
          end,
          failure_threshold: 5,
          timeout_ms: 1000
        )
      end

      # Circuit should now be open
      result =
        ErrorHandler.with_circuit_breaker("failing_service", fn ->
          {:ok, "should not execute"}
        end)

      assert {:error, :circuit_open} == result
    end

    test "transitions to half-open after recovery time" do
      # Open circuit
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "recovery_service",
          fn -> raise "failure" end,
          failure_threshold: 5,
          recovery_time_ms: 100,
          timeout_ms: 100
        )
      end

      # Verify circuit is open
      [{_, circuit_before}] = :ets.lookup(:orchestrator_circuit_breakers, "recovery_service")
      assert circuit_before.state == :open

      # Wait for recovery time
      receive do
        _ -> :ok
      after
        150 -> :ok
      end

      # Should attempt half-open and succeed
      result =
        ErrorHandler.with_circuit_breaker(
          "recovery_service",
          fn ->
            {:ok, "success"}
          end,
          recovery_time_ms: 100,
          timeout_ms: 1000
        )

      assert {:ok, "success"} == result

      # Circuit should be closed now
      [{_, circuit}] = :ets.lookup(:orchestrator_circuit_breakers, "recovery_service")
      assert circuit.state == :closed
      assert circuit.failures == 0
    end

    test "resets failure count on successful execution" do
      # Cause some failures
      for _ <- 1..3 do
        ErrorHandler.with_circuit_breaker(
          "reset_service",
          fn -> raise "failure" end,
          failure_threshold: 10
        )
      end

      # Successful execution should reset counter
      ErrorHandler.with_circuit_breaker("reset_service", fn ->
        {:ok, "success"}
      end)

      [{_, circuit}] = :ets.lookup(:orchestrator_circuit_breakers, "reset_service")
      assert circuit.failures == 0
      assert circuit.state == :closed
    end

    test "respects timeout configuration" do
      result =
        ErrorHandler.with_circuit_breaker(
          "timeout_service",
          fn ->
            receive do
              _ -> :ok
            after
              5000 -> {:ok, "should timeout before this"}
            end
          end,
          timeout_ms: 100
        )

      assert {:error, :timeout} == result
    end

    test "isolates circuit breakers by name" do
      # Fail service1
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "service1",
          fn -> raise "failure" end,
          failure_threshold: 5
        )
      end

      # service1 circuit should be open
      result1 = ErrorHandler.with_circuit_breaker("service1", fn -> {:ok, "test"} end)
      assert {:error, :circuit_open} == result1

      # service2 circuit should still be closed
      result2 = ErrorHandler.with_circuit_breaker("service2", fn -> {:ok, "success"} end)
      assert {:ok, "success"} == result2
    end
  end

  describe "rollback_to_snapshot/2" do
    test "successfully loads and returns snapshot state" do
      session_id = "test-session-#{:rand.uniform(10000)}"

      # Create a snapshot
      snapshot_state = %{
        session: %{id: session_id, status: :active},
        jobs: %{"job-1" => %{status: :completed}},
        artifacts: %{"artifact-1" => %{data: %{}}},
        metadata: %{created_at: DateTime.utc_now()}
      }

      {:ok, _snapshot_id} = SnapshotManager.create_snapshot(session_id, snapshot_state, 25)

      # Perform rollback
      {:ok, restored_state} = ErrorHandler.rollback_to_snapshot(session_id, "test rollback")

      assert restored_state.session.id == session_id
      assert restored_state.jobs == snapshot_state.jobs
      assert restored_state.artifacts == snapshot_state.artifacts
      assert restored_state.restored_from_sequence == 25
    end

    test "returns error when no snapshot exists" do
      session_id = "nonexistent-session-#{:rand.uniform(10000)}"

      result = ErrorHandler.rollback_to_snapshot(session_id, "test rollback")

      assert {:error, {:rollback_failed, :not_found}} == result
    end

    test "logs rollback event" do
      session_id = "rollback-event-test-#{:rand.uniform(10000)}"

      # Create snapshot
      snapshot_state = %{
        session: %{id: session_id},
        jobs: %{},
        artifacts: %{},
        metadata: %{}
      }

      {:ok, _} = SnapshotManager.create_snapshot(session_id, snapshot_state, 25)

      # Perform rollback
      {:ok, _} = ErrorHandler.rollback_to_snapshot(session_id, "critical failure")

      # Give event writer time to flush
      receive do
        _ -> :ok
      after
        100 -> :ok
      end

      # Force flush
      :ok = EventWriter.flush()

      # Verify event was written
      {:ok, events} = EventWriter.get_events(session_id)

      rollback_event =
        Enum.find(events, fn event ->
          case event.metadata[:event_data] do
            %{type: "rollback_event"} -> true
            _ -> false
          end
        end)

      assert rollback_event != nil,
             "Expected rollback event in events: #{inspect(events, pretty: true)}"

      assert rollback_event.metadata[:event_data][:rollback_reason] == "critical failure"
      assert rollback_event.metadata[:event_data][:rolled_back_to_sequence] == 25
    end
  end

  describe "handle_error/3" do
    test "classifies network errors as transient with retry" do
      result =
        ErrorHandler.handle_error({:error, :econnrefused}, %{session_id: "test"}, [])

      assert {:retry, delay} = result
      assert delay == 2000
    end

    test "classifies timeout errors with custom retry delay" do
      result = ErrorHandler.handle_error({:error, :timeout}, %{session_id: "test"}, [])

      assert {:retry, 5000} = result
    end

    test "classifies critical errors for rollback" do
      result =
        ErrorHandler.handle_error({:error, :out_of_memory}, %{session_id: "test"}, [])

      assert {:rollback, "Critical error requiring rollback"} = result
    end

    test "classifies permanent errors as fail" do
      result =
        ErrorHandler.handle_error({:error, :invalid_input}, %{session_id: "test"}, [])

      assert {:fail, {:error, :invalid_input}} = result
    end

    test "classifies resource errors with rollback option" do
      result =
        ErrorHandler.handle_error(
          {:error, :resource_exhausted},
          %{session_id: "test"},
          rollback_on_resource_error: true
        )

      assert {:rollback, "Resource exhaustion detected"} = result
    end

    test "allows resource errors to retry without rollback" do
      result =
        ErrorHandler.handle_error(
          {:error, :resource_exhausted},
          %{session_id: "test"},
          rollback_on_resource_error: false
        )

      assert {:retry, 10_000} = result
    end

    test "retries unknown errors once then fails" do
      # First attempt
      result1 =
        ErrorHandler.handle_error(
          {:error, :unknown_error},
          %{session_id: "test", retry_count: 0},
          []
        )

      assert {:retry, 5000} = result1

      # Second attempt (after retry)
      result2 =
        ErrorHandler.handle_error(
          {:error, :unknown_error},
          %{session_id: "test", retry_count: 1},
          []
        )

      assert {:fail, {:error, :unknown_error}} = result2
    end

    test "writes error event to event log" do
      session_id = "error-event-test-#{:rand.uniform(10000)}"

      ErrorHandler.handle_error({:error, :timeout}, %{session_id: session_id}, [])

      {:ok, events} = EventWriter.get_events(session_id)

      error_event =
        Enum.find(events, fn event ->
          event.metadata[:event_type] == :error_occurred
        end)

      assert error_event != nil
      assert error_event.metadata[:event_data][:error_type] == :timeout
    end
  end

  describe "error classification" do
    test "classifies network errors" do
      assert {:retry, _} =
               ErrorHandler.handle_error({:error, :econnrefused}, %{session_id: "test"}, [])

      assert {:retry, _} =
               ErrorHandler.handle_error({:error, :nxdomain}, %{session_id: "test"}, [])

      assert {:retry, _} =
               ErrorHandler.handle_error({:error, :network_error}, %{session_id: "test"}, [])
    end

    test "classifies transient errors" do
      assert {:retry, _} =
               ErrorHandler.handle_error(
                 {:error, :temporary_failure},
                 %{session_id: "test"},
                 []
               )

      assert {:retry, _} =
               ErrorHandler.handle_error({:error, :rate_limited}, %{session_id: "test"}, [])
    end

    test "classifies critical errors" do
      assert {:rollback, _} =
               ErrorHandler.handle_error({:error, :out_of_memory}, %{session_id: "test"}, [])

      assert {:rollback, _} =
               ErrorHandler.handle_error({:error, :disk_full}, %{session_id: "test"}, [])

      assert {:rollback, _} =
               ErrorHandler.handle_error(%RuntimeError{}, %{session_id: "test"}, [])
    end

    test "classifies permanent errors" do
      assert {:fail, _} =
               ErrorHandler.handle_error({:error, :invalid_input}, %{session_id: "test"}, [])

      assert {:fail, _} =
               ErrorHandler.handle_error({:error, :not_found}, %{session_id: "test"}, [])

      assert {:fail, _} =
               ErrorHandler.handle_error(%ArgumentError{}, %{session_id: "test"}, [])
    end
  end

  describe "integration scenarios" do
    test "retry with circuit breaker - success path" do
      result =
        ErrorHandler.with_circuit_breaker("integration_service", fn ->
          ErrorHandler.with_retry(fn ->
            {:ok, "success"}
          end)
        end)

      assert {:ok, "success"} == result
    end

    test "retry with circuit breaker - failure isolation" do
      # Multiple failures should open circuit
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "isolated_service",
          fn ->
            ErrorHandler.with_retry(
              fn -> raise "persistent failure" end,
              max_retries: 1,
              retry_delay_ms: 5
            )
          end,
          failure_threshold: 5,
          timeout_ms: 1000
        )
      end

      # Verify circuit is open
      [{_, circuit}] = :ets.lookup(:orchestrator_circuit_breakers, "isolated_service")
      assert circuit.state == :open

      # Circuit should prevent further retry attempts
      result =
        ErrorHandler.with_circuit_breaker("isolated_service", fn ->
          ErrorHandler.with_retry(fn -> {:ok, "should not execute"} end)
        end)

      assert {:error, :circuit_open} == result
    end

    test "rollback after circuit breaker failure" do
      session_id = "rollback-circuit-test-#{:rand.uniform(10000)}"

      # Create snapshot
      snapshot_state = %{
        session: %{id: session_id},
        jobs: %{},
        artifacts: %{},
        metadata: %{}
      }

      {:ok, _} = SnapshotManager.create_snapshot(session_id, snapshot_state, 25)

      # Simulate circuit breaker failure
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "rollback_test_service",
          fn -> raise "failure" end,
          failure_threshold: 5
        )
      end

      # Perform rollback
      {:ok, restored_state} =
        ErrorHandler.rollback_to_snapshot(session_id, "circuit breaker opened")

      assert restored_state.session.id == session_id
      assert restored_state.restored_from_sequence == 25
    end

    test "complete error handling workflow" do
      session_id = "workflow-test-#{:rand.uniform(10000)}"

      # 1. Create snapshot
      snapshot_state = %{
        session: %{id: session_id, status: :active},
        jobs: %{"job-1" => %{status: :running}},
        artifacts: %{},
        metadata: %{}
      }

      {:ok, _} = SnapshotManager.create_snapshot(session_id, snapshot_state, 25)

      # 2. Attempt risky operation with retry
      agent = Agent.start_link(fn -> 0 end)
      {:ok, pid} = agent

      result =
        ErrorHandler.with_retry(
          fn ->
            count = Agent.get_and_update(pid, fn c -> {c, c + 1} end)

            if count < 2 do
              raise "transient failure"
            else
              {:ok, "operation succeeded"}
            end
          end,
          max_retries: 3,
          retry_delay_ms: 10
        )

      # 3. Verify success after retry
      assert {:ok, "operation succeeded"} == result

      # 4. Simulate critical failure requiring rollback
      critical_error = {:error, :out_of_memory}
      {:rollback, reason} = ErrorHandler.handle_error(critical_error, %{session_id: session_id})

      # 5. Perform rollback
      {:ok, restored_state} = ErrorHandler.rollback_to_snapshot(session_id, reason)

      # 6. Verify restoration
      assert restored_state.session.status == :active
      assert restored_state.jobs["job-1"].status == :running
      assert restored_state.restored_from_sequence == 25

      Agent.stop(pid)
    end
  end

  describe "circuit breaker state persistence" do
    test "circuit breaker state survives across function calls" do
      # Create failures to open circuit
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "persistent_service",
          fn -> raise "failure" end,
          failure_threshold: 5
        )
      end

      # Retrieve circuit state from ETS
      [{_, circuit}] = :ets.lookup(:orchestrator_circuit_breakers, "persistent_service")

      assert circuit.state == :open
      assert circuit.failures >= 5

      # State should persist for subsequent calls
      result =
        ErrorHandler.with_circuit_breaker("persistent_service", fn ->
          {:ok, "should not execute"}
        end)

      assert {:error, :circuit_open} == result
    end

    test "multiple circuit breakers maintain independent state" do
      # Open circuit for service_a
      for _ <- 1..5 do
        ErrorHandler.with_circuit_breaker(
          "service_a",
          fn -> raise "failure" end,
          failure_threshold: 5
        )
      end

      # Keep service_b healthy
      ErrorHandler.with_circuit_breaker("service_b", fn -> {:ok, "success"} end)

      # Verify independent states
      [{_, circuit_a}] = :ets.lookup(:orchestrator_circuit_breakers, "service_a")
      [{_, circuit_b}] = :ets.lookup(:orchestrator_circuit_breakers, "service_b")

      assert circuit_a.state == :open
      assert circuit_b.state == :closed
      assert circuit_b.failures == 0
    end
  end
end
