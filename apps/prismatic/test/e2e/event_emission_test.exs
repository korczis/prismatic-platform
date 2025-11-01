defmodule Prismatic.EventEmissionTest do
  @moduledoc """
  Simplified E2E test for mycelial orchestrator event emission.

  Tests core event emission functionality without requiring full database setup.
  Focuses on verifying RuntimeAdapter integration and PubSub event flow.
  """

  use ExUnit.Case, async: false

  @runtime_topic "runtime:events"

  setup do
    # Subscribe to runtime events
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, @runtime_topic)

    on_exit(fn ->
      # Flush any remaining events
      flush_events()
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @runtime_topic)
    end)

    :ok
  end

  describe "RuntimeAdapter event emission" do
    test "emits step_enqueued event" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      # Emit event via RuntimeAdapter
      Prismatic.Runtime.Adapter.step_enqueued(
        run_id,
        step_id,
        %{test: "metadata"},
        :test_orchestrator,
        "test-agent"
      )

      # Assert event received
      assert_receive {:runtime_event, :step_enqueued, event_data}, 5_000

      assert event_data.run_id == run_id
      assert event_data.step_id == step_id
      assert event_data.agent_module == :test_orchestrator
      assert event_data.agent_id == "test-agent"
      assert is_map(event_data.metadata)
    end

    test "emits step_started event" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      Prismatic.Runtime.Adapter.step_started(
        run_id,
        step_id,
        %{test: "started"},
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:runtime_event, :step_started, event_data}, 5_000

      assert event_data.run_id == run_id
      assert event_data.step_id == step_id
      assert event_data.agent_module == :test_orchestrator
      assert event_data.agent_id == "test-agent"
    end

    test "emits step_finished event" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      Prismatic.Runtime.Adapter.step_finished(
        run_id,
        step_id,
        "ok",
        %{result: "success"},
        100,
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:runtime_event, :step_finished, event_data}, 5_000

      assert event_data.run_id == run_id
      assert event_data.step_id == step_id
      assert event_data.status == "ok"
      assert event_data.latency_ms == 100
      assert event_data.agent_module == :test_orchestrator
      assert event_data.agent_id == "test-agent"
    end

    test "emits step_failed event" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      Prismatic.Runtime.Adapter.step_failed(
        run_id,
        step_id,
        "timeout error",
        %{reason: "timeout"},
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:runtime_event, :step_failed, event_data}, 5_000

      assert event_data.run_id == run_id
      assert event_data.step_id == step_id
      assert event_data.error == "timeout error"
      assert event_data.agent_module == :test_orchestrator
      assert event_data.agent_id == "test-agent"
    end

    test "emits complete lifecycle event sequence" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      # Emit complete lifecycle
      Prismatic.Runtime.Adapter.step_enqueued(
        run_id, step_id, %{}, :test_orchestrator, "test-agent"
      )

      Prismatic.Runtime.Adapter.step_started(
        run_id, step_id, %{}, :test_orchestrator, "test-agent"
      )

      Prismatic.Runtime.Adapter.step_finished(
        run_id, step_id, "ok", %{}, 50, :test_orchestrator, "test-agent"
      )

      # Assert events received in order
      assert_receive {:runtime_event, :step_enqueued, _}, 5_000
      assert_receive {:runtime_event, :step_started, _}, 5_000
      assert_receive {:runtime_event, :step_finished, _}, 5_000

      # Verify no more events
      refute_receive {:runtime_event, _, _}, 100
    end
  end

  describe "Event data validation" do
    test "events have required fields" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      Prismatic.Runtime.Adapter.step_enqueued(
        run_id, step_id, %{custom: "data"}, :test_orchestrator, "test-agent"
      )

      assert_receive {:runtime_event, :step_enqueued, event_data}, 5_000

      # Verify required fields
      assert Map.has_key?(event_data, :run_id)
      assert Map.has_key?(event_data, :step_id)
      assert Map.has_key?(event_data, :agent_module)
      assert Map.has_key?(event_data, :agent_id)
      assert Map.has_key?(event_data, :metadata)

      # Verify types
      assert is_binary(event_data.run_id)
      assert is_binary(event_data.step_id)
      assert is_atom(event_data.agent_module)
      assert is_binary(event_data.agent_id)
      assert is_map(event_data.metadata)
    end
  end

  describe "Performance" do
    @tag :performance
    test "emits events with low latency" do
      run_id = "test-run-#{:rand.uniform(1000000)}"
      step_id = "test-step-#{:rand.uniform(1000000)}"

      # Measure event emission latency
      {duration_micros, _result} = :timer.tc(fn ->
        Prismatic.Runtime.Adapter.step_enqueued(
          run_id, step_id, %{}, :test_orchestrator, "test-agent"
        )

        assert_receive {:runtime_event, :step_enqueued, _}, 5_000
      end)

      duration_ms = duration_micros / 1000

      # Should emit and receive event within 100ms
      assert duration_ms < 100,
        "Event emission took #{duration_ms}ms (expected < 100ms)"
    end

    @tag :performance
    test "handles multiple concurrent events" do
      # Generate 10 concurrent events
      tasks = for i <- 1..10 do
        Task.async(fn ->
          run_id = "test-run-#{i}"
          step_id = "test-step-#{i}"

          Prismatic.Runtime.Adapter.step_enqueued(
            run_id, step_id, %{index: i}, :test_orchestrator, "test-agent-#{i}"
          )

          assert_receive {:runtime_event, :step_enqueued, event_data}, 5_000
          event_data
        end)
      end

      # All tasks should complete successfully
      results = Task.await_many(tasks, 10_000)

      assert length(results) == 10

      # Verify each event has unique run_id
      run_ids = Enum.map(results, & &1.run_id)
      assert Enum.uniq(run_ids) == run_ids
    end
  end

  # Helper functions

  defp flush_events do
    receive do
      {:runtime_event, _, _} -> flush_events()
    after
      0 -> :ok
    end
  end
end
