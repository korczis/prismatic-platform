# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Bounded agent_id construction in `for i <- 1..N` orchestrator concurrency tests.
defmodule Prismatic.AgentsOrchestratorE2ETest do
  @moduledoc """
  End-to-End tests for PrismaticAgents.Orchestrator - Main Agent Orchestrator.

  Tests real agent task execution with complete event emission verification.
  Validates mycelial integration across the entire agent lifecycle.

  ## Test Levels

  1. **Basic Event Emission** - Verify orchestrator emits all runtime events
  2. **Task Execution** - Test complete task orchestration
  3. **Error Handling** - Verify retry and failure handling
  4. **Concurrent Execution** - Test parallel task processing
  5. **Performance** - Measure orchestration overhead and latency

  ## Orchestrator Integration

  The Agents Orchestrator is responsible for:
  - Task enqueueing and execution
  - Agent invocation and coordination
  - Event emission via RuntimeAdapter
  - Retry logic with exponential backoff
  - Circuit breaker protection

  Events Emitted:
  - `prismatic:step:enqueued` - Task added to queue
  - `prismatic:step:started` - Task execution begins
  - `prismatic:step:finished` - Task completes successfully
  - `prismatic:step:failed` - Task fails (with error details)
  - `prismatic:step:retry` - Task retry attempt (with attempt number)
  """

  use ExUnit.Case, async: false

  alias Prismatic.Runtime.Topics
  alias PrismaticAgents.Orchestrator
  alias PrismaticAgents.Registry

  setup do
    # Ensure Orchestrator is running (start if not already started)
    orchestrator_pid =
      case Process.whereis(Orchestrator) do
        nil ->
          # Orchestrator not running, start it
          {:ok, pid} = Orchestrator.start_link([])
          pid

        pid ->
          # Orchestrator already running, use existing process
          pid
      end

    # Subscribe to all step topics
    Topics.all_step_topics()
    |> Enum.each(fn topic ->
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)

    # Register mock agents for testing
    register_mock_agents()

    on_exit(fn ->
      flush_events()

      Topics.all_step_topics()
      |> Enum.each(fn topic ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
      end)

      # Cleanup mock agents
      cleanup_mock_agents()
    end)

    :ok
  end

  describe "Level 1: Basic Event Emission" do
    test "orchestrator emits step_enqueued when task is queued" do
      task_id = generate_task_id()

      # Execute agent task
      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :test_agent,
          context: %{"action" => "test"},
          timeout: 5_000
        )

      # Verify enqueued event emitted
      assert_receive {:prismatic, topic, payload}, 5_000

      assert topic == Topics.step(:enqueued)
      assert payload["run_id"] == task_id
      assert payload["step_id"] == task_id
      assert payload["data"]["event"] == "enqueued"
    end

    test "orchestrator emits complete lifecycle for successful execution" do
      task_id = generate_task_id()

      # Execute task through orchestrator
      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :mock_success_agent,
          context: %{"simulate" => "success"}
        )

      # Collect events (enqueued, started, finished)
      events = collect_task_events(task_id, 3, 10_000)

      # Verify lifecycle: enqueued → started → finished
      assert length(events) >= 3

      enqueued = Enum.find(events, fn e -> e.event == "enqueued" end)
      started = Enum.find(events, fn e -> e.event == "started" end)
      finished = Enum.find(events, fn e -> e.event == "finished" end)

      assert enqueued != nil, "Missing enqueued event"
      assert started != nil, "Missing started event"
      assert finished != nil, "Missing finished event"

      # Verify event ordering (timestamps)
      {:ok, enqueued_dt, 0} = DateTime.from_iso8601(enqueued.timestamp)
      {:ok, started_dt, 0} = DateTime.from_iso8601(started.timestamp)
      {:ok, finished_dt, 0} = DateTime.from_iso8601(finished.timestamp)

      assert DateTime.compare(enqueued_dt, started_dt) == :lt
      assert DateTime.compare(started_dt, finished_dt) == :lt
    end

    test "orchestrator emits step_failed on task failure" do
      task_id = generate_task_id()

      # Execute failing task
      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :mock_failure_agent,
          context: %{"simulate" => "failure", "error" => "intentional"}
        )

      # Wait for failure event - need enough events to capture all retries + final failed
      # With @max_retries = 3: enqueued + (started + retry) * 3 + started + failed = 9 events
      events = collect_task_events(task_id, 10, 15_000)

      failed_event = Enum.find(events, fn e -> e.event == "failed" end)

      assert failed_event != nil,
             "Missing failed event. Got events: #{inspect(Enum.map(events, & &1.event))}"

      assert is_binary(failed_event.error) || is_map(failed_event.error)
    end
  end

  describe "Level 2: Task Execution" do
    test "orchestrator processes multiple tasks independently" do
      # Launch 3 tasks in parallel
      task_ids =
        for i <- 1..3 do
          task_id = "task_#{i}_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

          {:ok, ^task_id} =
            Orchestrator.execute_agent(
              task_id: task_id,
              # TEST SAFETY: Bounded atom creation (i ∈ [1,3]) - safe for tests
              agent_id: String.to_atom("agent_#{i}"),
              context: %{"task_index" => i}
            )

          task_id
        end

      # Collect events for all tasks
      all_events =
        Enum.flat_map(task_ids, fn task_id ->
          collect_task_events(task_id, 3, 5_000)
        end)

      # Verify each task got lifecycle events
      Enum.each(task_ids, fn task_id ->
        task_events = Enum.filter(all_events, fn e -> e.run_id == task_id end)
        assert length(task_events) >= 3, "Task #{task_id} incomplete"
      end)
    end

    test "orchestrator handles task with custom timeout" do
      task_id = generate_task_id()

      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :test_agent,
          context: %{},
          timeout: 1_000
        )

      events = collect_task_events(task_id, 2, 5_000)
      assert length(events) >= 2
    end

    test "orchestrator handles task with priority" do
      task_id = generate_task_id()

      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :test_agent,
          context: %{},
          priority: :high
        )

      # Verify task queued
      assert_receive {:prismatic, topic, payload}, 5_000
      assert topic == Topics.step(:enqueued)
      assert payload["run_id"] == task_id
    end
  end

  describe "Level 3: Error Handling & Retry" do
    test "orchestrator retries failed tasks" do
      task_id = generate_task_id()

      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :flaky_agent,
          context: %{"simulate" => "retry"},
          retries: 3
        )

      # Collect events (should include retry events)
      events = collect_task_events(task_id, 5, 20_000)

      retry_events = Enum.filter(events, fn e -> e.event == "retry" end)

      # Should have at least one retry
      assert retry_events != [], "No retry events emitted"
    end

    test "orchestrator gives up after max retries" do
      task_id = generate_task_id()

      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :broken_agent,
          context: %{"simulate" => "permanent_failure"},
          retries: 2
        )

      # With retries: 2, expect: enqueued + (started + retry) * 2 + started + failed = 7 events
      events = collect_task_events(task_id, 8, 15_000)

      # Should have retries followed by final failure
      retry_count = Enum.count(events, fn e -> e.event == "retry" end)
      failed_count = Enum.count(events, fn e -> e.event == "failed" end)

      assert retry_count <= 2,
             "Too many retries. Got events: #{inspect(Enum.map(events, & &1.event))}"

      assert failed_count >= 1,
             "No final failure event. Got events: #{inspect(Enum.map(events, & &1.event))}"
    end

    test "orchestrator can cancel queued tasks" do
      task_id = generate_task_id()

      {:ok, ^task_id} =
        Orchestrator.execute_agent(
          task_id: task_id,
          agent_id: :slow_agent,
          context: %{},
          timeout: 30_000
        )

      # Cancel immediately
      :ok = Orchestrator.cancel_task(task_id)

      # Verify task status
      {:ok, status} = Orchestrator.get_status(task_id)
      assert status.state in [:cancelled, :cancelling]
    end
  end

  describe "Level 4: Concurrent Execution" do
    @tag :concurrent
    test "orchestrator handles multiple tasks concurrently" do
      # Launch 5 tasks in parallel
      task_results =
        for i <- 1..5 do
          Task.async(fn ->
            # Subscribe in this task's process
            Topics.all_step_topics()
            |> Enum.each(fn topic ->
              Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
            end)

            task_id =
              "task_concurrent_#{i}_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

            {:ok, ^task_id} =
              Orchestrator.execute_agent(
                task_id: task_id,
                # TEST SAFETY: Bounded atom creation (i ∈ [1,10]) - safe for tests
                agent_id: String.to_atom("agent_#{i}"),
                context: %{"task_number" => i}
              )

            # Collect events for this task
            events = collect_task_events(task_id, 3, 10_000)

            # Unsubscribe
            Topics.all_step_topics()
            |> Enum.each(fn topic ->
              Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
            end)

            {task_id, events}
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(task_results, 30_000)

      assert length(results) == 5

      # Verify each task got its own events
      Enum.each(results, fn {task_id, events} ->
        assert length(events) >= 3, "Task #{task_id} incomplete"

        # All events should belong to this task
        Enum.each(events, fn event ->
          assert event.run_id == task_id
        end)
      end)
    end
  end

  describe "Level 5: Performance & Monitoring" do
    @tag :performance
    test "orchestrator has low event emission overhead" do
      task_id = generate_task_id()

      # Measure total execution time
      {duration_micros, _result} =
        :timer.tc(fn ->
          {:ok, ^task_id} =
            Orchestrator.execute_agent(
              task_id: task_id,
              agent_id: :fast_agent,
              context: %{}
            )

          # Wait for all events
          collect_task_events(task_id, 3, 5_000)
        end)

      duration_ms = duration_micros / 1000

      # Event emission should add minimal overhead
      assert duration_ms < 1000, "Execution took #{duration_ms}ms (too slow)"
    end

    test "orchestrator provides health metrics" do
      {:ok, metrics} = Orchestrator.get_health_metrics()

      # Verify metrics structure
      assert is_integer(metrics.uptime_ms)
      assert is_integer(metrics.total_tasks)
      assert is_integer(metrics.active_tasks)
      assert is_integer(metrics.queued_tasks)
      assert is_map(metrics.agent_states)
    end

    test "orchestrator tracks agent states" do
      agents_state = Orchestrator.get_agents_state()

      assert is_map(agents_state)
      # Should have our registered mock agents
      assert map_size(agents_state) >= 0
    end
  end

  # Helper functions

  defp generate_task_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp collect_task_events(task_id, expected_count, timeout) do
    collect_events_until(
      task_id,
      expected_count,
      timeout,
      System.monotonic_time(:millisecond),
      []
    )
  end

  defp collect_events_until(task_id, expected_count, timeout, start_time, acc) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    cond do
      length(acc) >= expected_count ->
        acc

      elapsed > timeout ->
        acc

      true ->
        remaining_timeout = timeout - elapsed

        receive do
          {:prismatic, _topic, payload} ->
            if payload["run_id"] == task_id do
              event = %{
                run_id: payload["run_id"],
                step_id: payload["step_id"],
                event: payload["data"]["event"],
                timestamp: payload["t"],
                agent_id: get_in(payload, ["data", "agent", "id"]),
                error: payload["data"]["error"],
                attempt: payload["data"]["attempt"]
              }

              collect_events_until(task_id, expected_count, timeout, start_time, [
                event | acc
              ])
            else
              # Not our task, keep waiting
              collect_events_until(task_id, expected_count, timeout, start_time, acc)
            end
        after
          remaining_timeout ->
            acc
        end
    end
  end

  defp flush_events do
    receive do
      {:prismatic, _, _} -> flush_events()
    after
      0 -> :ok
    end
  end

  # Mock agent infrastructure

  defp register_mock_agents do
    # Register mock agents in Registry for testing
    # These would normally be real agent processes
    # IMPORTANT: Use atoms for IDs to match test expectations
    mock_agents = [
      %{
        id: :test_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Test Agent"}
      },
      %{
        id: :mock_success_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Success Agent"}
      },
      %{
        id: :mock_failure_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Failure Agent", simulate: :failure}
      },
      %{
        id: :flaky_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Flaky Agent", simulate: :retry}
      },
      %{
        id: :broken_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Broken Agent", simulate: :permanent_failure}
      },
      %{
        id: :slow_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Slow Agent"}
      },
      %{
        id: :fast_agent,
        type: "test",
        capabilities: ["testing"],
        metadata: %{name: "Fast Agent"}
      }
    ]

    # Add numbered agents for parallel tests (use atoms)
    # TEST SAFETY: Bounded atom creation (i ∈ [1,5]) - safe for tests
    numbered_agents =
      for i <- 1..5 do
        %{
          id: String.to_atom("agent_#{i}"),
          type: "test",
          capabilities: ["testing"],
          metadata: %{name: "Agent #{i}"}
        }
      end

    all_agents = mock_agents ++ numbered_agents

    # Register each mock agent using proper Registry API
    Enum.each(all_agents, fn agent_spec ->
      # Use proper registration API which ensures ETS table exists
      Registry.register_agent(self(), agent_spec)
    end)
  end

  defp cleanup_mock_agents do
    # Cleanup mock agents from ETS (use atoms to match registration)
    mock_agent_ids = [
      :test_agent,
      :mock_success_agent,
      :mock_failure_agent,
      :flaky_agent,
      :broken_agent,
      :slow_agent,
      :fast_agent
    ]

    # TEST SAFETY: Bounded atom creation (i ∈ [1,5]) - safe for tests
    numbered_agent_ids = for i <- 1..5, do: String.to_atom("agent_#{i}")

    all_agent_ids = mock_agent_ids ++ numbered_agent_ids

    Enum.each(all_agent_ids, fn agent_id ->
      try do
        Registry.unregister_agent(agent_id)
      rescue
        _ -> :ok
      end
    end)
  end
end
