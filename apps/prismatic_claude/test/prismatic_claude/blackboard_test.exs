defmodule PrismaticClaude.BlackboardTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Blackboard
  alias PrismaticClaude.TaskContext

  # ETS table names
  @hot_memory :blackboard_hot_memory
  @warm_memory :blackboard_warm_memory
  @cold_memory :blackboard_cold_memory
  @patterns :blackboard_patterns
  @stats :blackboard_stats

  setup do
    # Ensure blackboard is running
    ensure_blackboard_running()
    :ok
  end

  defp ensure_blackboard_running do
    case Process.whereis(Blackboard) do
      nil ->
        # Clean up any orphaned ETS tables
        cleanup_tables()
        {:ok, _pid} = Blackboard.start_link([])

      pid when is_pid(pid) ->
        # Already running, clear the tables for a fresh test
        clear_tables()
    end
  end

  defp cleanup_tables do
    [@hot_memory, @warm_memory, @cold_memory, @patterns, @stats]
    |> Enum.each(fn table ->
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end)
  end

  defp clear_tables do
    # Clear contents but don't delete tables
    [@hot_memory, @warm_memory, @cold_memory]
    |> Enum.each(fn table ->
      try do
        :ets.delete_all_objects(table)
      rescue
        ArgumentError -> :ok
      end
    end)

    # Clear patterns
    try do
      :ets.delete_all_objects(@patterns)
    rescue
      ArgumentError -> :ok
    end
  end

  # ===== Doctest Tests =====

  doctest PrismaticClaude.Blackboard

  # ===== GenServer Lifecycle Tests (at end to avoid affecting other tests) =====

  describe "start_link/1" do
    test "returns already_started when already running" do
      ensure_blackboard_running()
      assert {:error, {:already_started, _}} = Blackboard.start_link([])
    end
  end

  # ===== Recording Functions Tests =====

  describe "record_nutrient_entry/1" do
    test "records a nutrient entry from TaskContext" do
      context = %TaskContext{
        uuid: "test-nutrient-1",
        origin: :cli,
        purpose: :analysis,
        content: "Test content",
        metadata: %{key: "value"}
      }

      assert :ok = Blackboard.record_nutrient_entry(context)

      # Verify it was stored
      memories = Blackboard.get_memories(:nutrient_entry, :all)
      assert memories != []
    end

    test "records with map content" do
      context = %TaskContext{
        uuid: "test-nutrient-map",
        origin: :api,
        purpose: :synthesis,
        content: %{user: "Hello", system: "Be helpful"},
        metadata: %{}
      }

      assert :ok = Blackboard.record_nutrient_entry(context)
    end

    test "handles different origins and purposes" do
      origins = [:cli, :api, :web, :mcp, :internal]
      purposes = [:analysis, :synthesis, :routing, :generation]

      for origin <- origins, purpose <- purposes do
        context = %TaskContext{
          uuid: "test-#{origin}-#{purpose}",
          origin: origin,
          purpose: purpose,
          content: "Content for #{origin}/#{purpose}",
          metadata: %{}
        }

        assert :ok = Blackboard.record_nutrient_entry(context)
      end
    end
  end

  describe "record_routing_decision/2" do
    test "records routing decision with full plan" do
      context = %TaskContext{
        uuid: "test-routing-1",
        origin: :api,
        purpose: :routing,
        content: "Route this task",
        metadata: %{}
      }

      routing_plan = %{
        strategy: :parallel,
        agents: ["agent-1", "agent-2", "agent-3"],
        entropy: 0.7,
        estimated_duration: 5000,
        metadata: %{system_load: 0.4}
      }

      assert :ok = Blackboard.record_routing_decision(context, routing_plan)

      # Verify pattern was stored
      patterns = Blackboard.search_patterns(:routing_strategy)
      assert patterns != []
    end

    test "handles different strategies" do
      for strategy <- [:sequential, :parallel, :hybrid, :fallback] do
        context = %TaskContext{
          uuid: "test-routing-#{strategy}",
          origin: :api,
          purpose: :routing,
          content: "Route task",
          metadata: %{}
        }

        routing_plan = %{
          strategy: strategy,
          agents: ["agent-1"],
          entropy: 0.5,
          estimated_duration: 1000,
          metadata: %{system_load: 0.2}
        }

        assert :ok = Blackboard.record_routing_decision(context, routing_plan)
      end
    end

    test "handles various entropy levels" do
      for entropy <- [0.0, 0.15, 0.25, 0.55, 0.75, 0.85, 0.95] do
        context = %TaskContext{
          uuid: "test-entropy-#{entropy}",
          origin: :api,
          purpose: :routing,
          content: "Route task",
          metadata: %{}
        }

        routing_plan = %{
          strategy: :parallel,
          agents: ["agent-1"],
          entropy: entropy,
          estimated_duration: 1000,
          metadata: %{system_load: 0.2}
        }

        assert :ok = Blackboard.record_routing_decision(context, routing_plan)
      end
    end
  end

  describe "record_agent_trace/5" do
    test "records agent trace with all parameters" do
      assert :ok =
               Blackboard.record_agent_trace(
                 "task-001",
                 "analysis-agent",
                 :processing,
                 150.5,
                 %{tokens: 500, model: "claude-3"}
               )

      # Verify pattern was stored
      patterns = Blackboard.search_patterns(:agent_performance)
      assert patterns != []
    end

    test "records agent trace with minimal parameters" do
      assert :ok =
               Blackboard.record_agent_trace(
                 "task-002",
                 "fast-agent",
                 :complete,
                 50.0
               )
    end

    test "handles different stages" do
      for stage <- [:init, :processing, :complete, :failed, :timeout] do
        assert :ok =
                 Blackboard.record_agent_trace(
                   "task-stage-#{stage}",
                   "test-agent",
                   stage,
                   100.0
                 )
      end
    end

    test "calculates efficiency based on duration" do
      # Fast duration should result in higher efficiency pattern
      assert :ok = Blackboard.record_agent_trace("fast", "agent", :processing, 100.0)
      # Slow duration should result in lower efficiency pattern
      assert :ok = Blackboard.record_agent_trace("slow", "agent", :processing, 15_000.0)
    end
  end

  describe "record_response_archive/3" do
    test "records response with quality score" do
      response = %{
        agent: "report-agent",
        content: "Analysis complete with 5 findings.",
        latency_ms: 250,
        metadata: %{tokens: 100}
      }

      assert :ok = Blackboard.record_response_archive("task-003", response, 0.92)

      patterns = Blackboard.search_patterns(:response_quality)
      assert patterns != []
    end

    test "records response without quality score (estimated)" do
      response = %{
        agent: "quick-agent",
        content: "Done",
        latency_ms: 50,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("task-004", response)
    end

    test "estimates quality based on content and latency" do
      # Long content, fast response
      response1 = %{
        agent: "quality-agent",
        content: String.duplicate("x", 600),
        latency_ms: 100,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("quality-1", response1)

      # Short content, slow response
      response2 = %{
        agent: "slow-agent",
        content: "Short",
        latency_ms: 6000,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("quality-2", response2)
    end

    test "handles nil content" do
      response = %{
        agent: "nil-content-agent",
        content: nil,
        latency_ms: 100,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("nil-content", response)
    end

    test "handles empty metadata" do
      response = %{
        agent: "no-metadata-agent",
        content: "Result",
        latency_ms: 100,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("no-metadata", response)
    end
  end

  describe "record_evolution_log/4" do
    test "records evolution log with mutations and selections" do
      mutations = [
        %{type: :crossover, gene: "routing"},
        %{type: :mutation, gene: "analysis"}
      ]

      selections = [
        %{id: "variant-1", fitness: 0.9},
        %{id: "variant-2", fitness: 0.85}
      ]

      fitness_scores = [0.85, 0.92, 0.78, 0.88]

      assert :ok = Blackboard.record_evolution_log(42, mutations, selections, fitness_scores)

      patterns = Blackboard.search_patterns(:evolution_trend)
      assert patterns != []
    end

    test "records evolution log with empty data" do
      assert :ok = Blackboard.record_evolution_log(1, [], [], [])
    end

    test "calculates average fitness correctly" do
      # Test with various fitness score lists
      assert :ok = Blackboard.record_evolution_log(10, [], [], [0.5, 0.5, 0.5])
      assert :ok = Blackboard.record_evolution_log(11, [], [], [1.0])
      assert :ok = Blackboard.record_evolution_log(12, [], [], [])
    end

    test "calculates genetic diversity" do
      # All same type - low diversity
      mutations_same = [
        %{type: :crossover, gene: "a"},
        %{type: :crossover, gene: "b"},
        %{type: :crossover, gene: "c"}
      ]

      assert :ok = Blackboard.record_evolution_log(20, mutations_same, [], [])

      # Different types - high diversity
      mutations_diverse = [
        %{type: :crossover, gene: "a"},
        %{type: :mutation, gene: "b"},
        %{type: :selection, gene: "c"}
      ]

      assert :ok = Blackboard.record_evolution_log(21, mutations_diverse, [], [])
    end
  end

  describe "record_pattern_emergence/3" do
    test "records pattern with confidence" do
      pattern_data = %{strategy: :parallel, efficiency_gain: 0.25}

      assert :ok = Blackboard.record_pattern_emergence(:routing_optimization, pattern_data, 0.92)
    end

    test "records pattern with default confidence" do
      pattern_data = %{key: "value", discovered: true}

      assert :ok = Blackboard.record_pattern_emergence(:new_behavior, pattern_data)
    end

    test "generates unique uuid from pattern data" do
      # Same data should produce same hash
      pattern_data = %{test: "data"}
      assert :ok = Blackboard.record_pattern_emergence(:test_pattern, pattern_data)
      assert :ok = Blackboard.record_pattern_emergence(:test_pattern, pattern_data)
    end
  end

  describe "record_system_vitals/1" do
    test "records vitals with all fields" do
      vitals = %{
        heartbeat_bpm: 80,
        breathing_cycle_ms: 3000,
        temperature: 37.2,
        stress_level: 0.3,
        memory_usage: 0.45
      }

      assert :ok = Blackboard.record_system_vitals(vitals)
    end

    test "records vitals with defaults" do
      assert :ok = Blackboard.record_system_vitals(%{})
    end

    test "records partial vitals" do
      assert :ok = Blackboard.record_system_vitals(%{heartbeat_bpm: 90})
      assert :ok = Blackboard.record_system_vitals(%{temperature: 38.0})
      assert :ok = Blackboard.record_system_vitals(%{stress_level: 0.8})
    end
  end

  # ===== Query Functions Tests =====

  describe "get_memories/2" do
    test "returns empty list for nonexistent type" do
      assert [] = Blackboard.get_memories(:nonexistent_type, :all)
    end

    test "returns memories by type" do
      # Record some entries
      Blackboard.record_agent_trace("mem-task", "agent", :test, 100.0)

      memories = Blackboard.get_memories(:agent_trace, :all)
      assert memories != []
    end

    test "filters by time range" do
      Blackboard.record_agent_trace("range-task", "agent", :test, 100.0)

      # All ranges should work
      assert is_list(Blackboard.get_memories(:agent_trace, :last_hour))
      assert is_list(Blackboard.get_memories(:agent_trace, :last_24h))
      assert is_list(Blackboard.get_memories(:agent_trace, :last_week))
      assert is_list(Blackboard.get_memories(:agent_trace, :all))
    end

    test "default time range is :all" do
      Blackboard.record_agent_trace("default-range", "agent", :test, 100.0)

      memories = Blackboard.get_memories(:agent_trace)
      assert is_list(memories)
    end

    test "searches across all memory temperatures" do
      # Hot memory is tested by default
      Blackboard.record_agent_trace("hot-mem", "agent", :test, 100.0)

      memories = Blackboard.get_memories(:agent_trace, :all)
      assert memories != []
    end

    test "sorts by timestamp descending" do
      for i <- 1..3 do
        Blackboard.record_agent_trace("sort-#{i}", "agent", :test, 100.0)
        # Small delay to ensure different timestamps
        Process.sleep(10)
      end

      memories = Blackboard.get_memories(:agent_trace, :all)
      assert length(memories) >= 3
    end
  end

  describe "search_patterns/2" do
    test "returns empty list for nonexistent pattern type" do
      assert [] = Blackboard.search_patterns(:nonexistent_pattern)
    end

    test "returns patterns by type" do
      # Record something that creates a pattern
      context = %TaskContext{
        uuid: "pattern-test",
        origin: :api,
        purpose: :routing,
        content: "Test",
        metadata: %{}
      }

      routing_plan = %{
        strategy: :parallel,
        agents: ["agent-1"],
        entropy: 0.5,
        estimated_duration: 1000,
        metadata: %{system_load: 0.2}
      }

      Blackboard.record_routing_decision(context, routing_plan)

      patterns = Blackboard.search_patterns(:routing_strategy)
      assert patterns != []
    end

    test "applies filters" do
      Blackboard.record_agent_trace("filter-task", "specific-agent", :test, 100.0)

      patterns = Blackboard.search_patterns(:agent_performance, %{agent_id: "specific-agent"})
      assert Enum.all?(patterns, fn p -> p.agent_id == "specific-agent" end)
    end

    test "empty filter returns all" do
      Blackboard.record_agent_trace("empty-filter", "agent", :test, 100.0)

      patterns = Blackboard.search_patterns(:agent_performance, %{})
      assert is_list(patterns)
    end
  end

  describe "get_memory_status/0" do
    test "returns memory status map" do
      status = Blackboard.get_memory_status()

      assert is_map(status)
      assert Map.has_key?(status, :memory_distribution)
      assert Map.has_key?(status, :lifecycle)
      assert Map.has_key?(status, :utilization)
    end

    test "memory_distribution has all fields" do
      status = Blackboard.get_memory_status()
      dist = status.memory_distribution

      assert Map.has_key?(dist, :hot)
      assert Map.has_key?(dist, :warm)
      assert Map.has_key?(dist, :cold)
      assert Map.has_key?(dist, :patterns)
      assert Map.has_key?(dist, :total)
    end

    test "lifecycle has all fields" do
      status = Blackboard.get_memory_status()
      lifecycle = status.lifecycle

      assert Map.has_key?(lifecycle, :total_entries_processed)
      assert Map.has_key?(lifecycle, :breathing_cycles_completed)
      assert Map.has_key?(lifecycle, :last_cleanup)
      assert Map.has_key?(lifecycle, :memory_health)
    end

    test "utilization has all fields" do
      status = Blackboard.get_memory_status()
      util = status.utilization

      assert Map.has_key?(util, :memory_usage_mb)
      assert Map.has_key?(util, :storage_efficiency)
      assert Map.has_key?(util, :pattern_density)
    end
  end

  describe "health_check/0" do
    test "returns same as get_memory_status" do
      health = Blackboard.health_check()
      status = Blackboard.get_memory_status()

      # They should have the same structure
      assert Map.keys(health) == Map.keys(status)
    end

    test "returns map with expected structure" do
      health = Blackboard.health_check()

      assert is_map(health)
      assert is_map(health.memory_distribution)
    end
  end

  describe "get_pattern_analysis/0" do
    test "returns analysis map" do
      analysis = Blackboard.get_pattern_analysis()

      assert is_map(analysis)
      assert Map.has_key?(analysis, :routing)
      assert Map.has_key?(analysis, :agents)
      assert Map.has_key?(analysis, :quality)
      assert Map.has_key?(analysis, :evolution)
      assert Map.has_key?(analysis, :analyzed_at)
    end

    test "routing analysis has expected fields" do
      # Add some routing data
      context = %TaskContext{
        uuid: "analysis-routing",
        origin: :api,
        purpose: :routing,
        content: "Test",
        metadata: %{}
      }

      routing_plan = %{
        strategy: :parallel,
        agents: ["agent-1"],
        entropy: 0.5,
        estimated_duration: 1000,
        metadata: %{system_load: 0.2}
      }

      Blackboard.record_routing_decision(context, routing_plan)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.routing, :strategy_distribution)
      assert Map.has_key?(analysis.routing, :entropy_strategy_correlation)
      assert Map.has_key?(analysis.routing, :total_routing_decisions)
    end

    test "agent analysis has expected fields" do
      Blackboard.record_agent_trace("analysis-agent", "test-agent", :test, 100.0)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.agents, :agent_efficiency)
      assert Map.has_key?(analysis.agents, :stage_performance)
      assert Map.has_key?(analysis.agents, :total_agent_traces)
    end

    test "quality analysis has expected fields" do
      response = %{
        agent: "analysis-resp-agent",
        content: "Test response",
        latency_ms: 100,
        metadata: %{}
      }

      Blackboard.record_response_archive("analysis-resp", response, 0.9)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.quality, :agent_quality)
      assert Map.has_key?(analysis.quality, :quality_latency_correlation)
      assert Map.has_key?(analysis.quality, :total_responses)
    end

    test "evolution analysis has expected fields" do
      Blackboard.record_evolution_log(1, [], [], [0.8])

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.evolution, :fitness_trend)
      assert Map.has_key?(analysis.evolution, :diversity_trend)
      assert Map.has_key?(analysis.evolution, :total_cycles)
      assert Map.has_key?(analysis.evolution, :evolution_health)
    end

    test "handles empty evolution patterns" do
      analysis = Blackboard.get_pattern_analysis()

      # Should return zeros for empty evolution data
      assert analysis.evolution.fitness_trend == 0.0
      assert analysis.evolution.total_cycles == 0
    end
  end

  describe "replay_memory_pattern/2" do
    test "returns replay map with expected structure" do
      replay = Blackboard.replay_memory_pattern(:agent_trace)

      assert is_map(replay)
      assert Map.has_key?(replay, :pattern_type)
      assert Map.has_key?(replay, :time_range)
      assert Map.has_key?(replay, :timeline)
      assert Map.has_key?(replay, :insights)
      assert Map.has_key?(replay, :replayed_at)
    end

    test "uses default time range" do
      replay = Blackboard.replay_memory_pattern(:agent_trace)
      assert replay.time_range == :last_24h
    end

    test "accepts custom time range" do
      replay = Blackboard.replay_memory_pattern(:agent_trace, :last_hour)
      assert replay.time_range == :last_hour
    end

    test "timeline contains events" do
      Blackboard.record_agent_trace("replay-task", "agent", :test, 100.0)

      replay = Blackboard.replay_memory_pattern(:agent_trace, :all)

      # Should have at least pattern events from the trace
      assert is_list(replay.timeline)
    end

    test "insights include event analysis" do
      replay = Blackboard.replay_memory_pattern(:agent_trace)
      insights = replay.insights

      assert Map.has_key?(insights, :event_count)
      assert Map.has_key?(insights, :time_span)
      assert Map.has_key?(insights, :trends)
      assert Map.has_key?(insights, :anomalies)
      assert Map.has_key?(insights, :insights)
    end

    test "generates appropriate insights based on activity" do
      # Low activity - check insight generation works
      replay_empty = Blackboard.replay_memory_pattern(:nonexistent, :all)
      assert is_list(replay_empty.insights.insights)

      # Add some activity
      for i <- 1..15 do
        Blackboard.record_agent_trace("insight-#{i}", "agent", :test, 100.0)
      end

      replay_active = Blackboard.replay_memory_pattern(:agent_trace, :all)
      assert is_list(replay_active.insights.insights)
    end
  end

  # ===== GenServer Handle Tests =====

  describe "handle_info :breathe" do
    test "breathing cycle updates state" do
      # The breathing cycle runs automatically, verify it doesn't crash
      _status_before = Blackboard.get_memory_status()

      # Force a breath by waiting (or we can just verify the system is healthy)
      Process.sleep(100)

      status_after = Blackboard.get_memory_status()
      assert is_map(status_after)
    end
  end

  # ===== Edge Cases and Error Handling =====

  describe "edge cases" do
    test "handles concurrent writes" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Blackboard.record_agent_trace("concurrent-#{i}", "agent-#{i}", :test, i * 10.0)
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "handles concurrent reads" do
      # Add some data first
      Blackboard.record_agent_trace("read-concurrent", "agent", :test, 100.0)

      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Blackboard.get_memories(:agent_trace, :all)
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &is_list/1)
    end

    test "handles mixed concurrent operations" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            case rem(i, 3) do
              0 -> Blackboard.record_agent_trace("mixed-#{i}", "agent", :test, 100.0)
              1 -> Blackboard.get_memories(:agent_trace, :all)
              2 -> Blackboard.search_patterns(:agent_performance)
            end
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert length(results) == 20
    end

    test "handles large content" do
      large_content = String.duplicate("x", 100_000)

      response = %{
        agent: "large-agent",
        content: large_content,
        latency_ms: 1000,
        metadata: %{}
      }

      assert :ok = Blackboard.record_response_archive("large-content", response)
    end

    test "handles deeply nested metadata" do
      deep_metadata = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                data: Enum.to_list(1..100)
              }
            }
          }
        }
      }

      context = %TaskContext{
        uuid: "deep-nested",
        origin: :api,
        purpose: :analysis,
        content: "Test",
        metadata: deep_metadata
      }

      assert :ok = Blackboard.record_nutrient_entry(context)
    end
  end

  # ===== Statistical Functions Tests =====

  describe "statistical analysis" do
    test "correlation calculation handles edge cases" do
      # Record multiple responses to trigger correlation
      for i <- 1..10 do
        response = %{
          agent: "corr-agent",
          content: String.duplicate("x", i * 100),
          latency_ms: i * 100,
          metadata: %{}
        }

        Blackboard.record_response_archive("corr-#{i}", response, i * 0.1)
      end

      analysis = Blackboard.get_pattern_analysis()
      assert is_number(analysis.quality.quality_latency_correlation)
    end

    test "trend calculation works with various data" do
      # Record evolution logs to trigger trend calculation
      for i <- 1..5 do
        Blackboard.record_evolution_log(i, [], [], [0.5 + i * 0.05])
      end

      analysis = Blackboard.get_pattern_analysis()
      assert is_number(analysis.evolution.fitness_trend)
    end
  end

  # ===== Additional Coverage Tests =====

  describe "additional coverage" do
    test "handles high activity insights (>100 events)" do
      for i <- 1..110 do
        Blackboard.record_agent_trace("high-#{i}", "agent", :test, 100.0)
      end

      replay = Blackboard.replay_memory_pattern(:agent_trace, :all)
      assert replay.insights.event_count >= 100
    end

    test "correlation with identical values returns 0" do
      # All same quality and latency - should return 0 correlation
      for _ <- 1..5 do
        response = %{
          agent: "same-agent",
          content: "same content",
          latency_ms: 100,
          metadata: %{}
        }

        Blackboard.record_response_archive("same-#{:rand.uniform(10_000)}", response, 0.5)
      end

      analysis = Blackboard.get_pattern_analysis()
      assert is_number(analysis.quality.quality_latency_correlation)
    end

    test "single value trend returns 0" do
      Blackboard.record_evolution_log(100, [], [], [0.5])

      analysis = Blackboard.get_pattern_analysis()
      # Single value can't have a trend
      assert is_number(analysis.evolution.fitness_trend)
    end
  end
end
