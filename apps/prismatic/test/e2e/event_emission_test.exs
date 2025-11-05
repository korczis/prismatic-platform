defmodule Prismatic.EventEmissionTest do
  @moduledoc """
  Simplified E2E test for mycelial orchestrator event emission.

  Tests core event emission functionality without requiring full database setup.
  Focuses on verifying RuntimeAdapter integration and PubSub event flow.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Runtime.Topics

  setup do
    # DEBUG: Verify PubSub is available
    case Process.whereis(Prismatic.PubSub) do
      nil -> IO.puts("❌  PubSub NOT available at test setup")
      pid -> IO.puts("✅  PubSub available at test setup (PID: #{inspect(pid)})")
    end

    # Subscribe to all step topics (enqueued, started, finished, failed, timeout, retry)
    Topics.all_step_topics()
    |> Enum.each(fn topic ->
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
    end)

    on_exit(fn ->
      # Flush any remaining events
      flush_events()
      # Unsubscribe from all step topics
      Topics.all_step_topics()
      |> Enum.each(fn topic ->
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
      end)
    end)

    :ok
  end

  describe "RuntimeAdapter event emission" do
    test "emits step_enqueued event" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      # Emit event via RuntimeAdapter
      Prismatic.Runtime.Adapter.step_enqueued(
        run_id,
        step_id,
        %{test: "metadata"},
        :test_orchestrator,
        "test-agent"
      )

      # Assert event received with correct format: {:prismatic, topic, payload}
      assert_receive {:prismatic, topic, payload}, 5_000

      # Verify topic
      assert topic == Topics.step(:enqueued)
      assert topic == "prismatic:step:enqueued"

      # Verify versioned payload structure
      assert payload["v"] == 1
      assert is_binary(payload["t"])

      # Verify event data - run_id and step_id are at TOP level, not in data
      assert payload["run_id"] == run_id
      assert payload["step_id"] == step_id
      assert payload["data"]["agent"]["mod"] == "test_orchestrator"
      assert payload["data"]["agent"]["id"] == "test-agent"
      assert payload["data"]["event"] == "enqueued"
    end

    test "emits step_started event" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      Prismatic.Runtime.Adapter.step_started(
        run_id,
        step_id,
        %{test: "started"},
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:prismatic, topic, payload}, 5_000

      assert topic == Topics.step(:started)
      assert payload["v"] == 1
      assert payload["run_id"] == run_id
      assert payload["step_id"] == step_id
      assert payload["data"]["agent"]["mod"] == "test_orchestrator"
      assert payload["data"]["agent"]["id"] == "test-agent"
      assert payload["data"]["event"] == "started"
    end

    test "emits step_finished event" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      Prismatic.Runtime.Adapter.step_finished(
        run_id,
        step_id,
        "ok",
        %{result: "success"},
        100,
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:prismatic, topic, payload}, 5_000

      assert topic == Topics.step(:finished)
      assert payload["v"] == 1
      assert payload["run_id"] == run_id
      assert payload["step_id"] == step_id
      assert payload["data"]["status"] == "ok"
      assert payload["data"]["latency_ms"] == 100
      assert payload["data"]["agent"]["mod"] == "test_orchestrator"
      assert payload["data"]["agent"]["id"] == "test-agent"
      assert payload["data"]["event"] == "finished"
    end

    test "emits step_failed event" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      Prismatic.Runtime.Adapter.step_failed(
        run_id,
        step_id,
        "timeout error",
        %{reason: "timeout"},
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:prismatic, topic, payload}, 5_000

      assert topic == Topics.step(:failed)
      assert payload["v"] == 1
      assert payload["run_id"] == run_id
      assert payload["step_id"] == step_id
      assert payload["data"]["error"] == "timeout error"
      assert payload["data"]["agent"]["mod"] == "test_orchestrator"
      assert payload["data"]["agent"]["id"] == "test-agent"
      assert payload["data"]["event"] == "failed"
    end

    test "emits complete lifecycle event sequence" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      # Emit complete lifecycle
      Prismatic.Runtime.Adapter.step_enqueued(
        run_id,
        step_id,
        %{},
        :test_orchestrator,
        "test-agent"
      )

      Prismatic.Runtime.Adapter.step_started(
        run_id,
        step_id,
        %{},
        :test_orchestrator,
        "test-agent"
      )

      Prismatic.Runtime.Adapter.step_finished(
        run_id,
        step_id,
        "ok",
        %{},
        50,
        :test_orchestrator,
        "test-agent"
      )

      # Assert events received in order with correct format
      assert_receive {:prismatic, topic1, payload1}, 5_000
      assert topic1 == Topics.step(:enqueued)
      assert payload1["data"]["event"] == "enqueued"

      assert_receive {:prismatic, topic2, payload2}, 5_000
      assert topic2 == Topics.step(:started)
      assert payload2["data"]["event"] == "started"

      assert_receive {:prismatic, topic3, payload3}, 5_000
      assert topic3 == Topics.step(:finished)
      assert payload3["data"]["event"] == "finished"

      # Verify no more events
      refute_receive {:prismatic, _, _}, 100
    end
  end

  describe "Event data validation" do
    test "events have required fields" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      Prismatic.Runtime.Adapter.step_enqueued(
        run_id,
        step_id,
        # Use string keys, not atom keys
        %{"custom" => "data"},
        :test_orchestrator,
        "test-agent"
      )

      assert_receive {:prismatic, topic, payload}, 5_000

      # Verify topic
      assert topic == Topics.step(:enqueued)

      # Verify versioned payload structure
      assert Map.has_key?(payload, "v")
      assert Map.has_key?(payload, "t")
      assert Map.has_key?(payload, "data")

      # Verify payload version
      assert payload["v"] == 1
      assert is_binary(payload["t"])

      # Verify top-level fields (run_id, step_id are NOT in data, they're at top level)
      assert Map.has_key?(payload, "run_id")
      assert Map.has_key?(payload, "step_id")
      assert is_binary(payload["run_id"])
      assert is_binary(payload["step_id"])

      # Verify event data fields
      data = payload["data"]
      assert Map.has_key?(data, "agent")
      assert Map.has_key?(data, "event")

      # Verify types
      assert is_map(data["agent"])
      assert data["agent"]["mod"] == "test_orchestrator"
      assert data["agent"]["id"] == "test-agent"
      assert data["event"] == "enqueued"
      assert data["custom"] == "data"
    end
  end

  describe "Performance" do
    @tag :performance
    test "emits events with low latency" do
      run_id = "test-run-#{:rand.uniform(1_000_000)}"
      step_id = "test-step-#{:rand.uniform(1_000_000)}"

      # Measure event emission latency
      {duration_micros, _result} =
        :timer.tc(fn ->
          Prismatic.Runtime.Adapter.step_enqueued(
            run_id,
            step_id,
            %{},
            :test_orchestrator,
            "test-agent"
          )

          assert_receive {:prismatic, _topic, _payload}, 5_000
        end)

      duration_ms = duration_micros / 1000

      # Should emit and receive event within 100ms
      assert duration_ms < 100,
             "Event emission took #{duration_ms}ms (expected < 100ms)"
    end

    @tag :performance
    test "handles multiple concurrent events" do
      # Generate 10 concurrent events
      # Note: Each task must subscribe to PubSub in its own process
      # and filter events to only process its own run_id
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            # Subscribe in this task's process
            Topics.all_step_topics()
            |> Enum.each(fn topic ->
              :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
            end)

            run_id = "test-run-#{i}"
            step_id = "test-step-#{i}"

            Prismatic.Runtime.Adapter.step_enqueued(
              run_id,
              step_id,
              %{"index" => i},
              :test_orchestrator,
              "test-agent-#{i}"
            )

            # Wait for OUR event (filter by run_id)
            # We may receive other tasks' events first, so loop until we get ours
            our_payload =
              receive_our_event(run_id, 5_000)

            # Unsubscribe
            Topics.all_step_topics()
            |> Enum.each(fn topic ->
              Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
            end)

            # Return run_id from top level
            our_payload["run_id"]
          end)
        end

      # All tasks should complete successfully
      run_ids = Task.await_many(tasks, 10_000)

      assert length(run_ids) == 10

      # Verify each event has unique run_id
      assert Enum.uniq(run_ids) == run_ids
    end
  end

  # Helper functions

  # Receive events until we find one matching our run_id
  defp receive_our_event(expected_run_id, timeout) do
    receive do
      {:prismatic, _topic, payload} ->
        if payload["run_id"] == expected_run_id do
          payload
        else
          # Not our event, keep waiting
          receive_our_event(expected_run_id, timeout)
        end
    after
      timeout ->
        raise ExUnit.AssertionError,
          message: "Timeout waiting for event with run_id: #{expected_run_id}"
    end
  end

  defp flush_events do
    receive do
      {:prismatic, _, _} -> flush_events()
    after
      0 -> :ok
    end
  end
end
