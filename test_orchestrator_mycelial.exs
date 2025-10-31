# Test script to verify mycelial integration with PrismaticAgents.Orchestrator
require Logger

defmodule OrchstratorMycelialTest do
  def run do
    Logger.info("Starting Orchestrator Mycelial Integration Test")
    Logger.info("=" |> String.duplicate(60))

    # Subscribe to all mycelial events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:enqueued")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:started")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:step:finished")

    Logger.info("✓ Subscribed to mycelial event topics")

    # Wait for initial heartbeat
    Logger.info("\n⏳ Waiting for initial heartbeat (max 2s)...")
    _initial_heartbeat = receive do
      {:prismatic, "prismatic:heartbeat", payload} ->
        Logger.info("✓ Initial heartbeat received")
        Logger.info("  Inflight: #{payload["data"]["inflight"]}")
        Logger.info("  OK: #{payload["data"]["ok"]}")
        Logger.info("  Failed: #{payload["data"]["failed"]}")
        payload
    after
      2_000 ->
        Logger.warning("✗ No heartbeat received (coordinator may not be running)")
        nil
    end

    # Execute a simple task through orchestrator
    Logger.info("\n🚀 Executing test task through orchestrator...")

    # Register a test agent first
    test_agent_id = "test_mycelial_agent"
    agent_spec = %{
      id: test_agent_id,
      type: "test",
      capabilities: ["mycelial_test"],
      status: :idle,
      metadata: %{description: "Test agent for mycelial integration"}
    }

    Logger.info("📝 Registering test agent...")
    case PrismaticAgents.Registry.register_agent(self(), agent_spec) do
      :ok -> Logger.info("✓ Test agent registered")
      {:ok, _} -> Logger.info("✓ Test agent registered")
      {:error, reason} -> Logger.warning("⚠️  Agent registration: #{inspect(reason)}")
    end

    task_opts = [
      agent_id: test_agent_id,
      context: %{
        test: true,
        message: "Test mycelial integration",
        timestamp: DateTime.utc_now()
      },
      timeout: 5_000,
      priority: :normal
    ]

    # Start orchestrator if not running
    orchestrator_pid = case GenServer.whereis(PrismaticAgents.Orchestrator) do
      nil ->
        Logger.info("Starting orchestrator...")
        {:ok, pid} = PrismaticAgents.Orchestrator.start_link([])
        pid
      pid ->
        Logger.info("Orchestrator already running: #{inspect(pid)}")
        pid
    end

    Logger.info("✓ Orchestrator ready")

    # Execute task (will fail since agent doesn't exist, but events should still fire)
    Logger.info("\n📤 Enqueueing task...")
    task_result = GenServer.call(orchestrator_pid, {:execute_agent, task_opts}, 10_000)

    Logger.info("Task result: #{inspect(task_result)}")

    # Collect events for 3 seconds
    Logger.info("\n📊 Collecting mycelial events for 3 seconds...")
    events = collect_events(3_000)

    Logger.info("\n" <> ("=" |> String.duplicate(60)))
    Logger.info("EVENT SUMMARY")
    Logger.info("=" |> String.duplicate(60))

    Enum.each(events, fn event ->
      case event do
        {:heartbeat, payload} ->
          Logger.info("💓 HEARTBEAT")
          Logger.info("   Inflight: #{payload["data"]["inflight"]}")
          Logger.info("   OK: #{payload["data"]["ok"]}")
          Logger.info("   Failed: #{payload["data"]["failed"]}")
          Logger.info("   Avg Latency: #{payload["data"]["avg_latency_ms"]}ms")

        {:step_enqueued, payload} ->
          Logger.info("📥 STEP ENQUEUED")
          Logger.info("   Step ID: #{payload["step_id"]}")
          Logger.info("   Run ID: #{payload["run_id"]}")

        {:step_started, payload} ->
          Logger.info("▶️  STEP STARTED")
          Logger.info("   Step ID: #{payload["step_id"]}")

        {:step_finished, payload} ->
          Logger.info("✅ STEP FINISHED")
          Logger.info("   Step ID: #{payload["step_id"]}")
          Logger.info("   Status: #{payload["data"]["status"]}")

        {:step_failed, payload} ->
          Logger.info("❌ STEP FAILED")
          Logger.info("   Step ID: #{payload["step_id"]}")
          Logger.info("   Error: #{inspect(payload["data"]["error"])}")

        _ ->
          Logger.info("❓ UNKNOWN EVENT: #{inspect(event)}")
      end
    end)

    # Final verification
    Logger.info("\n" <> ("=" |> String.duplicate(60)))
    Logger.info("VERIFICATION RESULTS")
    Logger.info("=" |> String.duplicate(60))

    event_types = Enum.map(events, fn
      {:heartbeat, _} -> :heartbeat
      {:step_enqueued, _} -> :step_enqueued
      {:step_started, _} -> :step_started
      {:step_finished, _} -> :step_finished
      {:step_failed, _} -> :step_failed
      _ -> :unknown
    end)

    results = %{
      heartbeat_received: :heartbeat in event_types,
      step_enqueued_received: :step_enqueued in event_types,
      step_started_received: :step_started in event_types,
      task_completed: :step_finished in event_types or :step_failed in event_types
    }

    Enum.each(results, fn {check, passed} ->
      status = if passed, do: "✅ PASS", else: "❌ FAIL"
      Logger.info("#{status} - #{check}")
    end)

    all_passed = Enum.all?(Map.values(results))

    Logger.info("\n" <> ("=" |> String.duplicate(60)))
    if all_passed do
      Logger.info("🎉 MYCELIAL INTEGRATION TEST: SUCCESS")
      Logger.info("All events flowing correctly through the event spine!")
    else
      Logger.warning("⚠️  MYCELIAL INTEGRATION TEST: PARTIAL SUCCESS")
      Logger.warning("Some events may not be flowing correctly")
    end
    Logger.info("=" |> String.duplicate(60))
  end

  # Helper function to collect events
  defp collect_events(duration_ms) do
    end_time = System.monotonic_time(:millisecond) + duration_ms
    collect_events_loop(end_time, [])
  end

  defp collect_events_loop(end_time, acc) do
    remaining = end_time - System.monotonic_time(:millisecond)

    if remaining <= 0 do
      Enum.reverse(acc)
    else
      receive do
        {:prismatic, "prismatic:heartbeat", payload} ->
          collect_events_loop(end_time, [{:heartbeat, payload} | acc])

        {:prismatic, "prismatic:step:enqueued", payload} ->
          collect_events_loop(end_time, [{:step_enqueued, payload} | acc])

        {:prismatic, "prismatic:step:started", payload} ->
          collect_events_loop(end_time, [{:step_started, payload} | acc])

        {:prismatic, "prismatic:step:finished", payload} ->
          collect_events_loop(end_time, [{:step_finished, payload} | acc])

        {:prismatic, "prismatic:step:failed", payload} ->
          collect_events_loop(end_time, [{:step_failed, payload} | acc])

        other ->
          Logger.debug("Received other message: #{inspect(other)}")
          collect_events_loop(end_time, acc)
      after
        min(remaining, 100) ->
          collect_events_loop(end_time, acc)
      end
    end
  end
end

# Run the test
OrchstratorMycelialTest.run()
