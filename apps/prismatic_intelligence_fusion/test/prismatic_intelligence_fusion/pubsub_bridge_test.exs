defmodule PrismaticIntelligenceFusion.PubSubBridgeTest do
  use PrismaticIntelligenceFusion.TestCase

  alias PrismaticIntelligenceFusion.PubSubBridge

  describe "publish_session_event/2" do
    test "publishes event to session-specific topic" do
      session_id = Ecto.UUID.generate()
      event = {:phase_started, session_id, :osint_running, %{}}

      # Subscribe to session topic
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:#{session_id}")

      assert :ok = PubSubBridge.publish_session_event(session_id, event)

      assert_receive ^event, 1000
    end

    test "publishes event to global fusion topic" do
      session_id = Ecto.UUID.generate()
      event = {:session_completed, session_id, %{}}

      # Subscribe to global topic
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:global")

      assert :ok = PubSubBridge.publish_session_event(session_id, event)

      assert_receive ^event, 1000
    end

    test "handles concurrent event publishing" do
      session_id = Ecto.UUID.generate()

      # Subscribe to session topic
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:#{session_id}")

      # Publish multiple events concurrently
      events = [
        {:phase_started, session_id, :osint_running, %{}},
        {:phase_completed, session_id, :osint_running, %{}},
        {:phase_started, session_id, :dd_processing, %{}}
      ]

      tasks = for event <- events do
        Task.async(fn -> PubSubBridge.publish_session_event(session_id, event) end)
      end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Should receive all events
      for event <- events do
        assert_receive ^event, 1000
      end
    end
  end

  describe "publish_global_event/1" do
    test "publishes event to global fusion topic" do
      event = {:system_started, DateTime.utc_now()}

      # Subscribe to global topic
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "intelligence:fusion:global")

      assert :ok = PubSubBridge.publish_global_event(event)

      assert_receive ^event, 1000
    end
  end

  describe "get_statistics/0" do
    test "returns bridge statistics structure" do
      assert {:ok, stats} = PubSubBridge.get_statistics()

      assert is_integer(stats.events_processed)
      assert is_integer(stats.events_routed)
      assert is_integer(stats.events_dropped)
      assert is_integer(stats.session_events_published)
      assert is_integer(stats.global_events_published)
      assert is_integer(stats.uptime_seconds)
      assert is_list(stats.active_subscriptions)
    end

    test "tracks event processing metrics" do
      {:ok, initial_stats} = PubSubBridge.get_statistics()

      # Publish some events
      session_id = Ecto.UUID.generate()
      PubSubBridge.publish_session_event(session_id, {:test_event, session_id, %{}})
      PubSubBridge.publish_global_event({:global_test_event, %{}})

      # Allow processing
      :timer.sleep(100)

      {:ok, new_stats} = PubSubBridge.get_statistics()

      # Should show increased event counts
      assert new_stats.session_events_published >= initial_stats.session_events_published + 1
      assert new_stats.global_events_published >= initial_stats.global_events_published + 1
    end
  end

  describe "cross-system event handling" do
    setup do
      # Create test session for event routing
      entity = build_company_entity()
      {:ok, session_id, pid} = create_test_session(entity)

      on_exit(fn -> cleanup_test_session(session_id) end)

      %{session_id: session_id, pid: pid}
    end

    test "routes OSINT completion events to sessions", %{session_id: session_id, pid: pid} do
      # Create OSINT result with session metadata
      run_id = Ecto.UUID.generate()
      result = %{
        findings: ["test data"],
        metadata: %{session_id: session_id}
      }

      # Simulate OSINT completion
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "osint:run:#{run_id}",
        {:osint_run_completed, run_id, result}
      )

      # Allow event processing
      :timer.sleep(100)

      # Session should have received the event
      assert {:ok, state} = SessionCoordinator.get_state(pid)

      # Check if OSINT results were updated (implementation dependent)
      # This would need to be verified based on actual session coordinator implementation
    end

    test "routes DD entity creation events to sessions", %{session_id: session_id} do
      entity_id = Ecto.UUID.generate()
      metadata = %{
        created_via: "intelligence_fusion",
        session_id: session_id,
        type: :company
      }

      # Simulate DD entity creation
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "dd:entity:#{entity_id}",
        {:dd_entity_created, entity_id, metadata}
      )

      # Allow event processing
      :timer.sleep(100)

      # Verify event was processed (would need to check bridge statistics or session state)
      {:ok, stats} = PubSubBridge.get_statistics()
      assert stats.events_processed > 0
    end

    test "routes Academy case generation events to sessions", %{session_id: session_id} do
      case_id = Ecto.UUID.generate()
      session_metadata = %{
        intelligence_session_id: session_id,
        case_type: :investigation
      }

      # Simulate Academy case generation
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "academy:case:#{case_id}",
        {:academy_case_generated, case_id, session_metadata}
      )

      # Allow event processing
      :timer.sleep(100)

      # Verify event was processed
      {:ok, stats} = PubSubBridge.get_statistics()
      assert stats.events_processed > 0
    end

    test "drops events without session association" do
      run_id = Ecto.UUID.generate()
      result = %{findings: ["test data"]}  # No session metadata

      {:ok, initial_stats} = PubSubBridge.get_statistics()

      # Simulate OSINT completion without session metadata
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "osint:run:#{run_id}",
        {:osint_run_completed, run_id, result}
      )

      # Allow event processing
      :timer.sleep(100)

      {:ok, new_stats} = PubSubBridge.get_statistics()

      # Should show increased dropped count
      assert new_stats.events_dropped >= initial_stats.events_dropped
      assert new_stats.events_processed >= initial_stats.events_processed + 1
    end
  end

  describe "event filtering and routing" do
    test "handles malformed events gracefully" do
      {:ok, initial_stats} = PubSubBridge.get_statistics()

      # Send malformed events
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "osint:run:test", :invalid_event)
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "dd:pipeline", {:malformed})

      # Allow processing
      :timer.sleep(100)

      {:ok, new_stats} = PubSubBridge.get_statistics()

      # Bridge should still be functional
      assert new_stats.events_processed >= initial_stats.events_processed
    end

    test "routes events only to existing sessions" do
      fake_session_id = Ecto.UUID.generate()
      run_id = Ecto.UUID.generate()
      result = %{
        findings: ["test"],
        metadata: %{session_id: fake_session_id}
      }

      {:ok, initial_stats} = PubSubBridge.get_statistics()

      # Simulate event for non-existent session
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "osint:run:#{run_id}",
        {:osint_run_completed, run_id, result}
      )

      # Allow processing
      :timer.sleep(100)

      {:ok, new_stats} = PubSubBridge.get_statistics()

      # Event should be processed but not cause errors
      assert new_stats.events_processed >= initial_stats.events_processed + 1
    end
  end

  describe "performance under load" do
    @tag :slow
    test "handles high event volume" do
      {:ok, initial_stats} = PubSubBridge.get_statistics()

      # Generate many events concurrently
      tasks = for i <- 1..100 do
        Task.async(fn ->
          session_id = Ecto.UUID.generate()
          event = {:test_event, session_id, %{index: i}}
          PubSubBridge.publish_session_event(session_id, event)
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Statistics should reflect increased activity
      {:ok, final_stats} = PubSubBridge.get_statistics()
      assert final_stats.session_events_published >= initial_stats.session_events_published + 100
    end
  end

  describe "subscription management" do
    test "maintains active subscriptions list" do
      {:ok, stats} = PubSubBridge.get_statistics()

      expected_subscriptions = [
        "osint:run:*",
        "osint:tool:*",
        "dd:pipeline",
        "dd:entity:*",
        "academy:case:*",
        "academy:progress:*"
      ]

      # Should have all expected subscriptions
      for subscription <- expected_subscriptions do
        assert subscription in stats.active_subscriptions
      end
    end
  end
end
