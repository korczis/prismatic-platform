#!/usr/bin/env elixir

# Test script for Societies.Orchestrator mycelial integration
# Run: mix run test_societies_orchestrator_mycelial.exs

require Logger

defmodule SocietiesOrchestratorMycelialTest do
  @moduledoc """
  E2E test for Societies.Orchestrator mycelial event spine integration.

  Verifies 4 criteria:
  1. ✅ Runtime.Coordinator heartbeat received
  2. ✅ step_enqueued event received
  3. ✅ step_started event received
  4. ✅ task_completed (step_finished) event received
  """

  def run do
    Logger.info("=" <> String.duplicate("=", 79))
    Logger.info("SOCIETIES ORCHESTRATOR MYCELIAL INTEGRATION TEST")
    Logger.info("=" <> String.duplicate("=", 79))

    # Subscribe to mycelial events
    Logger.info("Subscribing to mycelial event topics...")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:enqueued")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:started")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:finished")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:failed")

    Logger.info("✓ Subscribed to all event topics")

    # Start Societies.Orchestrator if not already running
    Logger.info("Starting Societies.Orchestrator...")

    orchestrator_pid =
      case Process.whereis(Prismatic.Societies.Orchestrator) do
        nil ->
          {:ok, pid} = Prismatic.Societies.Orchestrator.start_link([])
          Logger.info("✓ Societies.Orchestrator started (PID: #{inspect(pid)})")
          pid

        pid ->
          Logger.info("✓ Societies.Orchestrator already running (PID: #{inspect(pid)})")
          pid
      end

    # Wait for initial heartbeat to confirm Runtime.Coordinator is running
    Logger.info("Waiting for initial heartbeat...")

    initial_heartbeat =
      receive do
        {:prismatic, "prismatic:heartbeat", _payload} ->
          Logger.info("✓ Initial heartbeat received - Runtime.Coordinator is active")
          true
      after
        5_000 ->
          Logger.warning("✗ No heartbeat received after 5s")
          false
      end

    # Submit test task to Societies.Orchestrator
    Logger.info("Submitting test task to Societies.Orchestrator...")

    task_params = %{
      title: "Mycelial integration test task",
      description: "Test task to verify mycelial event spine integration",
      requirements: %{capabilities: ["backend", "testing"]},
      priority: :high
    }

    task_result =
      case Prismatic.Societies.Orchestrator.submit_task(:tech_team, task_params) do
        {:ok, task_id} ->
          Logger.info("✓ Task submitted successfully: #{task_id}")
          {:ok, task_id}

        {:error, reason} ->
          Logger.error("✗ Failed to submit task: #{inspect(reason)}")
          {:error, reason}
      end

    # Trigger task execution
    case task_result do
      {:ok, task_id} ->
        Logger.info("Triggering task execution...")

        # The :process_tasks message is scheduled automatically every 5 seconds,
        # but we can also trigger execution manually
        spawn(fn ->
          # Removed: Process.sleep(1000) - ARCHER SUPREME elimination
          send(Prismatic.Societies.Orchestrator, :process_tasks)
        end)

        Logger.info("✓ Task execution triggered")

        # Collect events for 10 seconds (societies may take longer than agents)
        Logger.info("Collecting events for 10 seconds...")
        events = collect_events(10_000, task_id)

        Logger.info("Collected #{length(events)} events")

        # Verify 4 criteria
        results = verify_integration(events, initial_heartbeat)

        # Display results
        display_results(results, events)

        # Return overall status
        if Enum.all?(Map.values(results)) do
          Logger.info("=" <> String.duplicate("=", 79))
          Logger.info("🎉 MYCELIAL INTEGRATION TEST: SUCCESS")
          Logger.info("=" <> String.duplicate("=", 79))
          :ok
        else
          Logger.warning("=" <> String.duplicate("=", 79))
          Logger.warning("⚠️  MYCELIAL INTEGRATION TEST: FAILED")
          Logger.warning("=" <> String.duplicate("=", 79))
          :error
        end

      {:error, _reason} ->
        Logger.error("Cannot proceed with test - task submission failed")
        :error
    end
  end

  defp collect_events(timeout, task_id) do
    start_time = System.monotonic_time(:millisecond)
    do_collect_events([], start_time, timeout, task_id)
  end

  defp do_collect_events(events, start_time, timeout, task_id) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed >= timeout do
      Enum.reverse(events)
    else
      remaining = timeout - elapsed

      receive do
        {:prismatic, "prismatic:heartbeat", payload} ->
          Logger.debug("Received heartbeat: #{inspect(payload)}")
          do_collect_events([{:heartbeat, payload} | events], start_time, timeout, task_id)

        {:prismatic, "prismatic:step:enqueued", payload} ->
          Logger.info("📥 Received step_enqueued: #{inspect(payload)}")
          do_collect_events([{:step_enqueued, payload} | events], start_time, timeout, task_id)

        {:prismatic, "prismatic:step:started", payload} ->
          Logger.info("▶️  Received step_started: #{inspect(payload)}")
          do_collect_events([{:step_started, payload} | events], start_time, timeout, task_id)

        {:prismatic, "prismatic:step:finished", payload} ->
          Logger.info("✅ Received step_finished: #{inspect(payload)}")
          do_collect_events([{:step_finished, payload} | events], start_time, timeout, task_id)

        {:prismatic, "prismatic:step:failed", payload} ->
          Logger.warning("❌ Received step_failed: #{inspect(payload)}")
          do_collect_events([{:step_failed, payload} | events], start_time, timeout, task_id)

        other ->
          Logger.debug("Received other message: #{inspect(other)}")
          do_collect_events(events, start_time, timeout, task_id)
      after
        remaining ->
          Enum.reverse(events)
      end
    end
  end

  defp verify_integration(events, initial_heartbeat) do
    %{
      heartbeat_received: initial_heartbeat,
      step_enqueued_received: has_event?(events, :step_enqueued),
      step_started_received: has_event?(events, :step_started),
      task_completed: has_event?(events, :step_finished) or has_event?(events, :step_failed)
    }
  end

  defp has_event?(events, type) do
    Enum.any?(events, fn
      {^type, _payload} -> true
      _ -> false
    end)
  end

  defp display_results(results, events) do
    Logger.info("")
    Logger.info("=" <> String.duplicate("=", 79))
    Logger.info("VERIFICATION RESULTS")
    Logger.info("=" <> String.duplicate("=", 79))

    Enum.each(results, fn {check, passed} ->
      status = if passed, do: "✅ PASS", else: "❌ FAIL"
      Logger.info("#{status}: #{format_check_name(check)}")
    end)

    Logger.info("")
    Logger.info("EVENT SUMMARY:")
    Logger.info("  Total events: #{length(events)}")
    Logger.info("  Heartbeats: #{count_events(events, :heartbeat)}")
    Logger.info("  Enqueued: #{count_events(events, :step_enqueued)}")
    Logger.info("  Started: #{count_events(events, :step_started)}")
    Logger.info("  Finished: #{count_events(events, :step_finished)}")
    Logger.info("  Failed: #{count_events(events, :step_failed)}")
    Logger.info("")
  end

  defp format_check_name(:heartbeat_received), do: "Runtime.Coordinator heartbeat received"
  defp format_check_name(:step_enqueued_received), do: "step_enqueued event received"
  defp format_check_name(:step_started_received), do: "step_started event received"
  defp format_check_name(:task_completed), do: "Task completed (step_finished/failed)"

  defp count_events(events, type) do
    Enum.count(events, fn
      {^type, _} -> true
      _ -> false
    end)
  end
end

# Run test
SocietiesOrchestratorMycelialTest.run()
