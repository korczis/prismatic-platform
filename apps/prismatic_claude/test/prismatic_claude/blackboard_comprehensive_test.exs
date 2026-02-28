defmodule PrismaticClaude.BlackboardComprehensiveTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticClaude.Blackboard.

  Tests cover all public API functions, GenServer lifecycle, memory management,
  pattern analysis, and edge cases.

  ## Test Coverage
  - GenServer lifecycle (start_link, init)
  - All record_* functions with valid and edge case inputs
  - Query functions (get_memories, search_patterns)
  - Status functions (get_memory_status, health_check, get_pattern_analysis)
  - Memory replay functionality
  - Concurrent access patterns
  - Error handling and edge cases
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.Blackboard
  alias PrismaticClaude.TaskContext

  # ETS table names (must match the module)
  @hot_memory :blackboard_hot_memory
  @warm_memory :blackboard_warm_memory
  @cold_memory :blackboard_cold_memory
  @patterns :blackboard_patterns
  @stats :blackboard_stats

  setup do
    # Stop any existing Blackboard process to get a clean slate
    case Process.whereis(Blackboard) do
      nil -> :ok
      pid ->
        try do
          GenServer.stop(pid, :normal, 1000)
        catch
          :exit, _ -> :ok
        end
        # Wait for process to terminate and ETS tables to be cleaned up
        ref = Process.monitor(pid)
        receive do
          {:DOWN, ^ref, :process, ^pid, _} -> :ok
        after
          1000 -> :ok
        end
    end

    # Clean up any existing ETS tables before each test
    cleanup_ets_tables()

    # Start the blackboard GenServer with fresh state
    pid = case Blackboard.start_link([]) do
      {:ok, p} -> p
      {:error, {:already_started, p}} ->
        # If already started, restart it for a clean state
        GenServer.stop(p, :normal, 1000)
        Process.sleep(100)
        cleanup_ets_tables()
        {:ok, new_pid} = Blackboard.start_link([])
        new_pid
    end

    on_exit(fn ->
      # Cleanup on test exit - don't delete tables here as other tests may be using them
      :ok
    end)

    %{blackboard: pid}
  end

  defp cleanup_ets_tables do
    tables = [@hot_memory, @warm_memory, @cold_memory, @patterns, @stats]

    Enum.each(tables, fn table ->
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end)
  end

  # ===== GenServer Lifecycle Tests =====

  describe "start_link/1" do
    test "starts the GenServer successfully" do
      # Already started in setup, verify it's running
      assert Process.whereis(Blackboard) != nil
    end

    test "creates all required ETS tables" do
      assert :ets.whereis(@hot_memory) != :undefined
      assert :ets.whereis(@warm_memory) != :undefined
      assert :ets.whereis(@cold_memory) != :undefined
      assert :ets.whereis(@patterns) != :undefined
      assert :ets.whereis(@stats) != :undefined
    end

    test "initializes statistics correctly" do
      assert :ets.lookup(@stats, :total_entries) == [{:total_entries, 0}]
      assert :ets.lookup(@stats, :breathing_cycles) == [{:breathing_cycles, 0}]
    end
  end

  # ===== record_nutrient_entry/1 Tests =====

  describe "record_nutrient_entry/1" do
    test "records nutrient entry from TaskContext successfully" do
      context = build_task_context()

      assert :ok = Blackboard.record_nutrient_entry(context)

      # Verify stored in hot memory
      entries = :ets.tab2list(@hot_memory)
      assert length(entries) >= 1

      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :nutrient_entry end)
      assert entry.uuid == context.uuid
      assert entry.origin == context.origin
      assert entry.purpose == context.purpose
    end

    test "increments nutrient_entries stat" do
      context = build_task_context()
      initial_count = get_stat(:nutrient_entries)

      Blackboard.record_nutrient_entry(context)

      assert get_stat(:nutrient_entries) == initial_count + 1
    end

    test "stores suggested agents from context" do
      context = build_task_context()
      Blackboard.record_nutrient_entry(context)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :nutrient_entry end)

      assert is_list(entry.suggested_agents)
    end

    test "sets TTL for nutrient entry" do
      context = build_task_context()
      Blackboard.record_nutrient_entry(context)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :nutrient_entry end)

      assert %DateTime{} = entry.ttl
      assert DateTime.compare(entry.ttl, entry.absorbed_at) == :gt
    end
  end

  # ===== record_routing_decision/2 Tests =====

  describe "record_routing_decision/2" do
    test "records routing decision successfully" do
      context = build_task_context()
      routing_plan = build_routing_plan()

      assert :ok = Blackboard.record_routing_decision(context, routing_plan)

      # Verify stored
      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :routing_decision end)

      assert entry.strategy == routing_plan.strategy
      assert entry.agents == routing_plan.agents
      assert entry.entropy == routing_plan.entropy
    end

    test "stores routing strategy pattern" do
      context = build_task_context()
      routing_plan = build_routing_plan()

      Blackboard.record_routing_decision(context, routing_plan)

      patterns = :ets.lookup(@patterns, :routing_strategy)
      assert length(patterns) >= 1
    end

    test "increments routing_decisions stat" do
      initial_count = get_stat(:routing_decisions)
      context = build_task_context()
      routing_plan = build_routing_plan()

      Blackboard.record_routing_decision(context, routing_plan)

      assert get_stat(:routing_decisions) == initial_count + 1
    end
  end

  # ===== record_agent_trace/5 Tests =====

  describe "record_agent_trace/5" do
    test "records agent trace with all parameters" do
      task_uuid = "task-#{System.unique_integer([:positive])}"
      agent_id = "agent-001"
      stage = :processing
      duration_ms = 150.5
      metadata = %{model: "claude-3", tokens: 500}

      assert :ok = Blackboard.record_agent_trace(task_uuid, agent_id, stage, duration_ms, metadata)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :agent_trace end)

      assert entry.task_uuid == task_uuid
      assert entry.agent_id == agent_id
      assert entry.stage == stage
      assert entry.duration_ms == duration_ms
      assert entry.metadata == metadata
    end

    test "records agent trace without optional metadata" do
      task_uuid = "task-#{System.unique_integer([:positive])}"
      agent_id = "agent-002"
      stage = :complete
      duration_ms = 200.0

      assert :ok = Blackboard.record_agent_trace(task_uuid, agent_id, stage, duration_ms)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} ->
        e.type == :agent_trace and e.agent_id == agent_id
      end)

      assert entry.metadata == %{}
    end

    test "stores agent performance pattern" do
      Blackboard.record_agent_trace("task-1", "agent-x", :init, 50.0)

      patterns = :ets.lookup(@patterns, :agent_performance)
      assert length(patterns) >= 1
    end

    test "increments agent_traces stat" do
      initial_count = get_stat(:agent_traces)

      Blackboard.record_agent_trace("task-1", "agent-1", :start, 10.0)

      assert get_stat(:agent_traces) == initial_count + 1
    end
  end

  # ===== record_response_archive/3 Tests =====

  describe "record_response_archive/3" do
    test "records response archive with all parameters" do
      task_uuid = "task-#{System.unique_integer([:positive])}"
      response = build_response()
      quality_score = 0.85

      assert :ok = Blackboard.record_response_archive(task_uuid, response, quality_score)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :response_archive end)

      assert entry.task_uuid == task_uuid
      assert entry.agent == response.agent
      assert entry.quality_score == quality_score
    end

    test "estimates quality when not provided" do
      task_uuid = "task-#{System.unique_integer([:positive])}"
      response = build_response()

      Blackboard.record_response_archive(task_uuid, response)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :response_archive end)

      assert is_float(entry.quality_score)
      assert entry.quality_score >= 0.0 and entry.quality_score <= 1.0
    end

    test "stores response quality pattern" do
      Blackboard.record_response_archive("task-1", build_response(), 0.9)

      patterns = :ets.lookup(@patterns, :response_quality)
      assert length(patterns) >= 1
    end

    test "increments response_archives stat" do
      initial_count = get_stat(:response_archives)

      Blackboard.record_response_archive("task-1", build_response())

      assert get_stat(:response_archives) == initial_count + 1
    end
  end

  # ===== record_evolution_log/4 Tests =====

  describe "record_evolution_log/4" do
    test "records evolution log with all parameters" do
      cycle_number = 42
      mutations = [%{type: :crossover, gene: "routing"}, %{type: :mutation, gene: "timing"}]
      selections = [%{id: "variant-1"}, %{id: "variant-2"}]
      fitness_scores = [0.85, 0.92, 0.78]

      assert :ok = Blackboard.record_evolution_log(cycle_number, mutations, selections, fitness_scores)

      # Evolution logs go to warm memory
      entries = :ets.tab2list(@warm_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :evolution_log end)

      assert entry.cycle_number == cycle_number
      assert entry.mutations_applied == 2
      assert entry.selections_made == 2
      assert_in_delta entry.avg_fitness, 0.85, 0.01
    end

    test "calculates genetic diversity" do
      mutations = [
        %{type: :crossover},
        %{type: :mutation},
        %{type: :crossover}
      ]

      Blackboard.record_evolution_log(1, mutations, [], [0.5])

      entries = :ets.tab2list(@warm_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :evolution_log end)

      # 2 unique types / 3 total = 0.666...
      assert_in_delta entry.genetic_diversity, 0.666, 0.01
    end

    test "stores evolution trend pattern" do
      Blackboard.record_evolution_log(1, [], [], [0.5])

      patterns = :ets.lookup(@patterns, :evolution_trend)
      assert length(patterns) >= 1
    end

    test "increments evolution_logs stat" do
      initial_count = get_stat(:evolution_logs)

      Blackboard.record_evolution_log(1, [], [], [])

      assert get_stat(:evolution_logs) == initial_count + 1
    end

    test "handles empty fitness scores" do
      assert :ok = Blackboard.record_evolution_log(1, [], [], [])

      entries = :ets.tab2list(@warm_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :evolution_log end)

      assert entry.avg_fitness == 0.0
    end
  end

  # ===== record_pattern_emergence/3 Tests =====

  describe "record_pattern_emergence/3" do
    test "records pattern emergence with all parameters" do
      pattern_type = :routing_optimization
      pattern_data = %{strategy: :parallel, efficiency_gain: 0.25}
      confidence = 0.92

      assert :ok = Blackboard.record_pattern_emergence(pattern_type, pattern_data, confidence)

      entries = :ets.tab2list(@warm_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :pattern_emergence end)

      assert entry.pattern_type == pattern_type
      assert entry.confidence == confidence
      assert entry.data == pattern_data
    end

    test "uses default confidence when not provided" do
      Blackboard.record_pattern_emergence(:new_pattern, %{key: "value"})

      entries = :ets.tab2list(@warm_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :pattern_emergence end)

      assert entry.confidence == 0.5
    end

    test "generates deterministic UUID based on pattern data" do
      pattern_data = %{identical: "data"}

      Blackboard.record_pattern_emergence(:type1, pattern_data, 0.5)
      Blackboard.record_pattern_emergence(:type2, pattern_data, 0.7)

      entries = :ets.tab2list(@warm_memory)
      uuids = Enum.map(entries, fn {_k, e} -> e.uuid end) |> Enum.uniq()

      # Same pattern data should produce same UUID prefix
      assert Enum.all?(uuids, &String.starts_with?(&1, "pattern_"))
    end

    test "increments pattern_emergences stat" do
      initial_count = get_stat(:pattern_emergences)

      Blackboard.record_pattern_emergence(:test, %{}, 0.5)

      assert get_stat(:pattern_emergences) == initial_count + 1
    end
  end

  # ===== record_system_vitals/1 Tests =====

  describe "record_system_vitals/1" do
    test "records system vitals with all fields" do
      vitals = %{
        heartbeat_bpm: 80,
        breathing_cycle_ms: 3000,
        temperature: 37.2,
        stress_level: 0.3,
        memory_usage: 0.45
      }

      assert :ok = Blackboard.record_system_vitals(vitals)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :system_vitals end)

      assert entry.heartbeat_bpm == 80
      assert entry.breathing_cycle_ms == 3000
      assert entry.temperature == 37.2
      assert entry.stress_level == 0.3
      assert entry.memory_usage == 0.45
    end

    test "uses default values for missing fields" do
      vitals = %{}

      Blackboard.record_system_vitals(vitals)

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :system_vitals end)

      assert entry.heartbeat_bpm == 72
      assert entry.breathing_cycle_ms == 3000
      assert entry.temperature == 36.7
      assert entry.stress_level == 0.0
      assert entry.memory_usage == 0.0
    end

    test "sets short TTL for vitals (1 hour)" do
      Blackboard.record_system_vitals(%{})

      entries = :ets.tab2list(@hot_memory)
      {_key, entry} = Enum.find(entries, fn {_k, e} -> e.type == :system_vitals end)

      # TTL should be approximately 1 hour from recorded_at
      diff = DateTime.diff(entry.ttl, entry.recorded_at, :second)
      assert diff == 3600
    end

    test "increments vitals_records stat" do
      initial_count = get_stat(:vitals_records)

      Blackboard.record_system_vitals(%{})

      assert get_stat(:vitals_records) == initial_count + 1
    end
  end

  # ===== get_memories/2 Tests =====

  describe "get_memories/2" do
    test "returns empty list when no memories exist" do
      result = Blackboard.get_memories(:nonexistent_type)
      assert result == []
    end

    test "retrieves memories by type from hot memory" do
      context = build_task_context()
      Blackboard.record_nutrient_entry(context)

      result = Blackboard.get_memories(:nutrient_entry)

      assert length(result) >= 1
      {_key, entry} = hd(result)
      assert entry.type == :nutrient_entry
    end

    test "retrieves memories by type from warm memory" do
      Blackboard.record_evolution_log(1, [], [], [0.5])

      result = Blackboard.get_memories(:evolution_log)

      assert length(result) >= 1
      {_key, entry} = hd(result)
      assert entry.type == :evolution_log
    end

    test "filters by time range :last_hour" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 10.0)

      result = Blackboard.get_memories(:agent_trace, :last_hour)

      assert length(result) >= 1
    end

    test "filters by time range :last_24h" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 10.0)

      result = Blackboard.get_memories(:agent_trace, :last_24h)

      assert length(result) >= 1
    end

    test "filters by time range :last_week" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 10.0)

      result = Blackboard.get_memories(:agent_trace, :last_week)

      assert length(result) >= 1
    end

    test "returns memories sorted by timestamp descending" do
      # Record multiple entries
      for i <- 1..5 do
        Blackboard.record_agent_trace("task-#{i}", "agent-#{i}", :init, 10.0)
        Process.sleep(10)  # Small delay to ensure different timestamps
      end

      result = Blackboard.get_memories(:agent_trace)

      # Verify descending order (most recent first)
      timestamps = Enum.map(result, fn {_k, e} -> e.traced_at end)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end
  end

  # ===== search_patterns/2 Tests =====

  describe "search_patterns/2" do
    test "returns empty list when no patterns exist" do
      result = Blackboard.search_patterns(:nonexistent_pattern)
      assert result == []
    end

    test "retrieves patterns by type" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 100.0)

      result = Blackboard.search_patterns(:agent_performance)

      assert length(result) >= 1
      assert Enum.all?(result, &Map.has_key?(&1, :agent_id))
    end

    test "filters patterns with filters" do
      Blackboard.record_agent_trace("task-1", "agent-alpha", :init, 100.0)
      Blackboard.record_agent_trace("task-2", "agent-beta", :init, 200.0)

      result = Blackboard.search_patterns(:agent_performance, %{agent_id: "agent-alpha"})

      assert length(result) >= 1
      assert Enum.all?(result, &(&1.agent_id == "agent-alpha"))
    end

    test "returns all patterns when filter is empty" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 100.0)
      Blackboard.record_agent_trace("task-2", "agent-2", :process, 200.0)

      all_patterns = Blackboard.search_patterns(:agent_performance, %{})

      assert length(all_patterns) >= 2
    end
  end

  # ===== get_memory_status/0 Tests =====

  describe "get_memory_status/0" do
    test "returns memory distribution" do
      status = Blackboard.get_memory_status()

      assert Map.has_key?(status, :memory_distribution)
      assert Map.has_key?(status.memory_distribution, :hot)
      assert Map.has_key?(status.memory_distribution, :warm)
      assert Map.has_key?(status.memory_distribution, :cold)
      assert Map.has_key?(status.memory_distribution, :patterns)
      assert Map.has_key?(status.memory_distribution, :total)
    end

    test "returns lifecycle information" do
      status = Blackboard.get_memory_status()

      assert Map.has_key?(status, :lifecycle)
      assert Map.has_key?(status.lifecycle, :total_entries_processed)
      assert Map.has_key?(status.lifecycle, :breathing_cycles_completed)
      assert Map.has_key?(status.lifecycle, :last_cleanup)
      assert Map.has_key?(status.lifecycle, :memory_health)
    end

    test "returns utilization metrics" do
      status = Blackboard.get_memory_status()

      assert Map.has_key?(status, :utilization)
      assert Map.has_key?(status.utilization, :memory_usage_mb)
      assert Map.has_key?(status.utilization, :storage_efficiency)
      assert Map.has_key?(status.utilization, :pattern_density)
    end

    test "reflects stored entries in distribution" do
      # Store some entries
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 10.0)
      Blackboard.record_evolution_log(1, [], [], [0.5])

      status = Blackboard.get_memory_status()

      assert status.memory_distribution.hot >= 1
      assert status.memory_distribution.warm >= 1
    end
  end

  # ===== health_check/0 Tests =====

  describe "health_check/0" do
    test "returns same result as get_memory_status" do
      status = Blackboard.get_memory_status()
      health = Blackboard.health_check()

      assert status == health
    end

    test "returns valid health metrics" do
      health = Blackboard.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :memory_distribution)
      assert Map.has_key?(health, :lifecycle)
      assert Map.has_key?(health, :utilization)
    end
  end

  # ===== get_pattern_analysis/0 Tests =====

  describe "get_pattern_analysis/0" do
    test "returns pattern analysis structure" do
      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis, :routing)
      assert Map.has_key?(analysis, :agents)
      assert Map.has_key?(analysis, :quality)
      assert Map.has_key?(analysis, :evolution)
      assert Map.has_key?(analysis, :analyzed_at)
    end

    test "includes routing pattern analysis" do
      context = build_task_context()
      routing_plan = build_routing_plan()
      Blackboard.record_routing_decision(context, routing_plan)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.routing, :strategy_distribution)
      assert Map.has_key?(analysis.routing, :total_routing_decisions)
    end

    test "includes agent pattern analysis" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 100.0)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.agents, :agent_efficiency)
      assert Map.has_key?(analysis.agents, :stage_performance)
      assert Map.has_key?(analysis.agents, :total_agent_traces)
    end

    test "includes quality pattern analysis" do
      Blackboard.record_response_archive("task-1", build_response(), 0.85)

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.quality, :agent_quality)
      assert Map.has_key?(analysis.quality, :quality_latency_correlation)
      assert Map.has_key?(analysis.quality, :total_responses)
    end

    test "includes evolution pattern analysis" do
      Blackboard.record_evolution_log(1, [], [], [0.5])

      analysis = Blackboard.get_pattern_analysis()

      assert Map.has_key?(analysis.evolution, :fitness_trend)
      assert Map.has_key?(analysis.evolution, :diversity_trend)
      assert Map.has_key?(analysis.evolution, :evolution_health)
    end
  end

  # ===== replay_memory_pattern/2 Tests =====

  describe "replay_memory_pattern/2" do
    test "returns replay structure" do
      result = Blackboard.replay_memory_pattern(:agent_trace)

      assert Map.has_key?(result, :pattern_type)
      assert Map.has_key?(result, :time_range)
      assert Map.has_key?(result, :timeline)
      assert Map.has_key?(result, :insights)
      assert Map.has_key?(result, :replayed_at)
    end

    test "uses default time_range :last_24h" do
      result = Blackboard.replay_memory_pattern(:agent_trace)

      assert result.time_range == :last_24h
    end

    test "includes timeline with events" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 100.0)

      result = Blackboard.replay_memory_pattern(:agent_trace, :last_hour)

      assert length(result.timeline) >= 1
    end

    test "includes insights analysis" do
      Blackboard.record_agent_trace("task-1", "agent-1", :init, 100.0)

      result = Blackboard.replay_memory_pattern(:agent_trace)

      assert is_map(result.insights)
      assert Map.has_key?(result.insights, :event_count)
      assert Map.has_key?(result.insights, :trends)
    end
  end

  # ===== Concurrent Access Tests =====

  describe "concurrent access" do
    test "handles concurrent writes safely" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Blackboard.record_agent_trace("task-#{i}", "agent-#{i}", :init, i * 10.0)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, &(&1 == :ok))
      assert get_stat(:agent_traces) >= 50
    end

    test "handles concurrent reads safely" do
      # Setup data
      for i <- 1..20 do
        Blackboard.record_agent_trace("task-#{i}", "agent-#{i}", :init, 10.0)
      end

      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            Blackboard.get_memories(:agent_trace)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, &is_list/1)
    end

    test "handles concurrent mixed operations" do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            case rem(i, 3) do
              0 -> Blackboard.record_agent_trace("task-#{i}", "agent", :init, 10.0)
              1 -> Blackboard.get_memories(:agent_trace)
              2 -> Blackboard.search_patterns(:agent_performance)
            end
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All operations should complete without error
      assert length(results) == 100
    end
  end

  # ===== Edge Cases Tests =====

  describe "edge cases" do
    test "handles empty strings in agent trace" do
      assert :ok = Blackboard.record_agent_trace("", "", :unknown, 0.0, %{})
    end

    test "handles very large duration values" do
      assert :ok = Blackboard.record_agent_trace("task", "agent", :long, 999_999_999.0)
    end

    test "handles negative duration (edge case)" do
      # Should still record, efficiency calculation handles it
      assert :ok = Blackboard.record_agent_trace("task", "agent", :error, -100.0)
    end

    test "handles nil values in response metadata" do
      response = %{
        agent: "test-agent",
        content: nil,
        latency_ms: 100,
        metadata: nil
      }

      assert :ok = Blackboard.record_response_archive("task-1", response)
    end

    test "handles empty mutations and selections in evolution log" do
      assert :ok = Blackboard.record_evolution_log(0, [], [], [])
    end

    test "handles very high confidence values" do
      assert :ok = Blackboard.record_pattern_emergence(:test, %{}, 999.0)
    end

    test "handles unicode in pattern data" do
      pattern_data = %{
        name: "测试パターン 🧠",
        description: "Тест данные"
      }

      assert :ok = Blackboard.record_pattern_emergence(:unicode_test, pattern_data)
    end

    test "handles deeply nested pattern data" do
      nested_data = %{
        level1: %{
          level2: %{
            level3: %{
              level4: %{
                value: "deep"
              }
            }
          }
        }
      }

      assert :ok = Blackboard.record_pattern_emergence(:nested, nested_data)
    end
  end

  # ===== Helper Functions =====

  defp build_task_context do
    %TaskContext{
      uuid: "test-uuid-#{System.unique_integer([:positive])}",
      origin: :cli,
      purpose: :test,
      content: %{user: "Test content for blackboard testing", system: "", messages: []},
      metadata: %{test: true}
    }
  end

  defp build_routing_plan do
    %{
      strategy: :parallel,
      agents: ["agent-1", "agent-2"],
      entropy: 0.65,
      estimated_duration: 5000,
      metadata: %{
        system_load: 0.4
      }
    }
  end

  defp build_response do
    %{
      agent: "test-agent",
      content: "This is a test response content for testing purposes.",
      latency_ms: 250,
      metadata: %{tokens: 100}
    }
  end

  defp get_stat(key) do
    case :ets.lookup(@stats, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end
end
