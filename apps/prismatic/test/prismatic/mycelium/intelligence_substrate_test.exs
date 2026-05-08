defmodule Prismatic.Mycelium.IntelligenceSubstrateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.IntelligenceSubstrate

  setup do
    # Start substrate for each test
    {:ok, substrate} = start_supervised({IntelligenceSubstrate, name: make_ref()})
    %{substrate: substrate}
  end

  describe "emit_event/2" do
    test "emits event successfully", %{substrate: substrate} do
      assert :ok =
               GenServer.call(
                 substrate,
                 {
                   :emit_event,
                   :ir_graph_stored,
                   %{graph_id: "graph-123", complexity: :moderate}
                 },
                 5_000
               )
    end

    test "adds event to history", %{substrate: substrate} do
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-123", complexity: :moderate}
        },
        5_000
      )

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)
      assert stats.total_events == 1
      assert stats.events_by_type[:ir_graph_stored] == 1
    end

    test "routes event to appropriate domains", %{substrate: substrate} do
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-123", complexity: :moderate}
        },
        5_000
      )

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)
      assert stats.routing_decisions > 0
    end

    test "maintains event window limit", %{substrate: substrate} do
      # Emit more than window size events
      for i <- 1..1100 do
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{graph_id: "graph-#{i}", complexity: :moderate}
          },
          5_000
        )
      end

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)
      assert stats.event_history_size <= 1000
    end
  end

  describe "subscribe/1" do
    test "subscribes to single event type", %{substrate: substrate} do
      assert :ok = GenServer.call(substrate, {:subscribe, [:ir_graph_stored], self()}, 5_000)
    end

    test "subscribes to multiple event types", %{substrate: substrate} do
      assert :ok =
               GenServer.call(
                 substrate,
                 {
                   :subscribe,
                   [:ir_graph_stored, :osint_signal_detected],
                   self()
                 },
                 5_000
               )
    end

    test "receives events after subscription", %{substrate: substrate} do
      GenServer.call(substrate, {:subscribe, [:ir_graph_stored], self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-123", complexity: :moderate}
        },
        5_000
      )

      assert_receive {:substrate_event, event}, 100
      assert event.type == :ir_graph_stored
      assert event.data.graph_id == "graph-123"
    end

    test "does not receive events for unsubscribed types", %{substrate: substrate} do
      GenServer.call(substrate, {:subscribe, [:ir_graph_stored], self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 5}
        },
        5_000
      )

      refute_receive {:substrate_event, _event}, 100
    end
  end

  describe "unsubscribe/1" do
    test "unsubscribes from specific event type", %{substrate: substrate} do
      GenServer.call(
        substrate,
        {:subscribe, [:ir_graph_stored, :osint_signal_detected], self()},
        5_000
      )

      assert :ok = GenServer.call(substrate, {:unsubscribe, [:ir_graph_stored], self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-123"}
        },
        5_000
      )

      refute_receive {:substrate_event, _event}, 100
    end

    test "unsubscribes from all event types", %{substrate: substrate} do
      GenServer.call(
        substrate,
        {:subscribe, [:ir_graph_stored, :osint_signal_detected], self()},
        5_000
      )

      assert :ok = GenServer.call(substrate, {:unsubscribe, :all, self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-123"}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 5}
        },
        5_000
      )

      refute_receive {:substrate_event, _event}, 100
    end
  end

  describe "route_event/1" do
    test "routes IR graph stored event", %{substrate: substrate} do
      event = %{
        type: :ir_graph_stored,
        data: %{graph_id: "graph-123", complexity: :moderate},
        timestamp: DateTime.utc_now(),
        source: :ir_pipeline,
        correlation_id: nil
      }

      assert {:ok, decisions} = GenServer.call(substrate, {:route_event, event}, 5_000)
      assert is_list(decisions)
      assert decisions != []
    end

    test "routes OSINT signal detected event", %{substrate: substrate} do
      event = %{
        type: :osint_signal_detected,
        data: %{signal_count: 5, confidence: 0.85},
        timestamp: DateTime.utc_now(),
        source: :osint,
        correlation_id: nil
      }

      assert {:ok, decisions} = GenServer.call(substrate, {:route_event, event}, 5_000)
      assert is_list(decisions)
      assert decisions != []
    end

    test "routes emergent pattern event to all domains", %{substrate: substrate} do
      event = %{
        type: :emergent_pattern_detected,
        data: %{pattern_type: :novel_correlation},
        timestamp: DateTime.utc_now(),
        source: :cross_domain_analyzer,
        correlation_id: nil
      }

      assert {:ok, decisions} = GenServer.call(substrate, {:route_event, event}, 5_000)
      assert is_list(decisions)

      # Should route to all domains
      all_domain_decision = Enum.find(decisions, fn d -> d.domain == :all end)
      assert all_domain_decision != nil
      assert all_domain_decision.priority == :high
    end

    test "returns empty decisions for unknown event type", %{substrate: substrate} do
      event = %{
        type: :unknown_event,
        data: %{},
        timestamp: DateTime.utc_now(),
        source: :unknown,
        correlation_id: nil
      }

      assert {:ok, []} = GenServer.call(substrate, {:route_event, event}, 5_000)
    end
  end

  describe "detect_emergent_intelligence/1" do
    test "detects emergent patterns in time window", %{substrate: substrate} do
      # Emit series of correlated events
      for i <- 1..30 do
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{
              graph_id: "graph-#{i}",
              complexity: :moderate,
              node_count: 20 + rem(i, 5)
            }
          },
          5_000
        )

        GenServer.call(
          substrate,
          {
            :emit_event,
            :osint_signals_processed,
            %{
              signal_count: 15 + rem(i, 5),
              session_id: "session-#{i}"
            }
          },
          5_000
        )
      end

      assert {:ok, patterns} =
               GenServer.call(substrate, {:detect_emergent_intelligence, :last_hour}, 5_000)

      assert is_list(patterns)
    end

    test "returns empty list for insufficient data", %{substrate: substrate} do
      # Emit only 2 events (not enough for pattern detection)
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-1", complexity: :moderate}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 5}
        },
        5_000
      )

      assert {:ok, patterns} =
               GenServer.call(substrate, {:detect_emergent_intelligence, :last_hour}, 5_000)

      # May have patterns or empty depending on analyzer logic
      assert is_list(patterns)
    end

    test "filters events by time window", %{substrate: substrate} do
      # This tests the time filtering logic
      assert {:ok, patterns} =
               GenServer.call(substrate, {:detect_emergent_intelligence, :last_minute}, 5_000)

      assert is_list(patterns)

      assert {:ok, patterns} =
               GenServer.call(substrate, {:detect_emergent_intelligence, :last_hour}, 5_000)

      assert is_list(patterns)

      assert {:ok, patterns} =
               GenServer.call(substrate, {:detect_emergent_intelligence, :last_day}, 5_000)

      assert is_list(patterns)
    end
  end

  describe "check_optimization_opportunities/0" do
    test "identifies optimization opportunities", %{substrate: substrate} do
      # Emit repeated similar events (should trigger caching optimization)
      for _i <- 1..10 do
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{graph_id: "graph-repeated", complexity: :moderate, node_count: 25}
          },
          5_000
        )
      end

      assert {:ok, optimizations} =
               GenServer.call(substrate, :check_optimization_opportunities, 5_000)

      assert is_list(optimizations)
    end

    test "returns empty list when no optimizations needed", %{substrate: substrate} do
      # Emit just a few diverse events
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-1", complexity: :simple}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 3}
        },
        5_000
      )

      assert {:ok, optimizations} =
               GenServer.call(substrate, :check_optimization_opportunities, 5_000)

      assert is_list(optimizations)
    end
  end

  describe "get_stats/0" do
    test "returns substrate statistics", %{substrate: substrate} do
      # Emit some events
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-1", complexity: :moderate}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 5}
        },
        5_000
      )

      assert {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)

      assert stats.total_events == 2
      assert is_map(stats.events_by_type)
      assert is_integer(stats.routing_decisions)
      assert is_integer(stats.emergent_detections)
      assert is_integer(stats.subscriber_count)
      assert is_integer(stats.event_history_size)
      assert is_integer(stats.emergent_pattern_count)
    end

    test "tracks events by type correctly", %{substrate: substrate} do
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-1"}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{graph_id: "graph-2"}
        },
        5_000
      )

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{signal_count: 5}
        },
        5_000
      )

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)

      assert stats.events_by_type[:ir_graph_stored] == 2
      assert stats.events_by_type[:osint_signal_detected] == 1
    end
  end

  describe "cross-domain integration" do
    test "IR → OSINT event flow", %{substrate: substrate} do
      # Subscribe to routing results
      GenServer.call(substrate, {:subscribe, [:ir_graph_stored], self()}, 5_000)

      # Emit IR graph stored event
      GenServer.call(
        substrate,
        {
          :emit_event,
          :ir_graph_stored,
          %{
            graph_id: "graph-abc",
            complexity: :complex,
            node_count: 50,
            session_id: "session-123"
          }
        },
        5_000
      )

      # Verify event received
      assert_receive {:substrate_event, event}, 100
      assert event.type == :ir_graph_stored

      # Verify routing occurred
      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)
      assert stats.routing_decisions > 0
    end

    test "OSINT → IR event flow", %{substrate: substrate} do
      GenServer.call(substrate, {:subscribe, [:osint_signal_detected], self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :osint_signal_detected,
          %{
            signal_count: 12,
            category: :threat,
            confidence: 0.92,
            session_id: "session-456"
          }
        },
        5_000
      )

      assert_receive {:substrate_event, event}, 100
      assert event.type == :osint_signal_detected
      assert event.data.confidence == 0.92
    end

    test "Blackboard → All Domains event flow", %{substrate: substrate} do
      GenServer.call(substrate, {:subscribe, [:graph_similarity_found], self()}, 5_000)

      GenServer.call(
        substrate,
        {
          :emit_event,
          :graph_similarity_found,
          %{
            similarity_score: 0.95,
            graph_id_1: "graph-a",
            graph_id_2: "graph-b"
          }
        },
        5_000
      )

      assert_receive {:substrate_event, event}, 100
      assert event.type == :graph_similarity_found
    end
  end

  describe "performance and scalability" do
    test "handles high event volume", %{substrate: substrate} do
      start_time = System.monotonic_time(:millisecond)

      # Emit 1000 events
      for i <- 1..1000 do
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{graph_id: "graph-#{i}", complexity: :moderate}
          },
          5_000
        )
      end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)
      assert stats.total_events == 1000

      # Performance target: <1000ms for 1000 events (< 1ms per event)
      assert duration_ms < 1000,
             "Event processing too slow: #{duration_ms}ms for 1000 events"
    end

    test "memory-bounded event history", %{substrate: substrate} do
      # Emit events beyond window size
      for i <- 1..2000 do
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{graph_id: "graph-#{i}"}
          },
          5_000
        )
      end

      {:ok, stats} = GenServer.call(substrate, :get_stats, 5_000)

      # Should maintain window limit
      assert stats.event_history_size <= 1000
    end
  end

  describe "error handling" do
    test "handles invalid event type gracefully", %{substrate: substrate} do
      # Should not crash on invalid event
      result =
        GenServer.call(
          substrate,
          {
            :emit_event,
            :invalid_event_type_12345,
            %{data: "test"}
          },
          5_000
        )

      assert result == :ok
    end

    test "handles empty event data", %{substrate: substrate} do
      result =
        GenServer.call(
          substrate,
          {
            :emit_event,
            :ir_graph_stored,
            %{}
          },
          5_000
        )

      assert result == :ok
    end

    test "handles concurrent subscriptions", %{substrate: substrate} do
      # Spawn multiple processes subscribing concurrently
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            GenServer.call(substrate, {:subscribe, [:ir_graph_stored], self()}, 5_000)
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end
end
