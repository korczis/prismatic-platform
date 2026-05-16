defmodule PrismaticClaude.BlackboardIntegrationTest do
  @moduledoc """
  Integration tests for PrismaticClaude.Blackboard.

  Tests complete workflows and end-to-end scenarios including:
  - Full organism lifecycle simulation
  - Multi-agent coordination through blackboard
  - Memory tier transitions and decay
  - Pattern emergence and evolution
  - Stress testing and load scenarios
  """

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
    # Stop any existing Blackboard process to get a clean slate
    case Process.whereis(Blackboard) do
      nil ->
        :ok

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
    pid = start_blackboard_with_retry(3)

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

  defp start_blackboard_with_retry(0), do: raise("Failed to start Blackboard after retries")

  defp start_blackboard_with_retry(retries) do
    case Blackboard.start_link([]) do
      {:ok, p} ->
        p

      {:error, {:already_started, p}} ->
        # If already started, stop and retry
        try do
          GenServer.stop(p, :normal, 500)
        catch
          :exit, _ -> :ok
        end

        Process.sleep(100)
        cleanup_ets_tables()
        start_blackboard_with_retry(retries - 1)
    end
  end

  # ===== Complete Organism Lifecycle Tests =====

  describe "complete organism lifecycle" do
    test "simulates full task processing lifecycle" do
      # 1. Create and absorb a task context
      context = %TaskContext{
        uuid: "lifecycle-test-#{System.unique_integer([:positive])}",
        origin: :api,
        purpose: :analysis,
        content: %{user: "Analyze the target system for vulnerabilities", system: "", messages: []},
        metadata: %{priority: :high}
      }

      assert :ok = Blackboard.record_nutrient_entry(context)

      # 2. Record routing decision
      routing_plan = %{
        strategy: :parallel,
        agents: ["security-scanner", "vuln-analyzer", "report-generator"],
        entropy: 0.72,
        estimated_duration: 15_000,
        metadata: %{system_load: 0.35}
      }

      assert :ok = Blackboard.record_routing_decision(context, routing_plan)

      # 3. Record agent processing traces
      agents = ["security-scanner", "vuln-analyzer", "report-generator"]

      for agent <- agents do
        assert :ok =
                 Blackboard.record_agent_trace(
                   context.uuid,
                   agent,
                   :processing,
                   :rand.uniform(5000),
                   %{started_at: DateTime.utc_now()}
                 )
      end

      # 4. Record response archive
      response = %{
        agent: "report-generator",
        content:
          "Analysis complete. Found 3 potential vulnerabilities: " <>
            "1) SQL injection risk in /api/users endpoint. " <>
            "2) XSS vulnerability in search form. " <>
            "3) Outdated dependency with known CVE.",
        latency_ms: 12_500,
        metadata: %{vuln_count: 3, severity: :medium}
      }

      assert :ok = Blackboard.record_response_archive(context.uuid, response, 0.92)

      # 5. Record pattern emergence
      assert :ok =
               Blackboard.record_pattern_emergence(
                 :security_finding,
                 %{
                   vuln_types: [:sql_injection, :xss, :outdated_deps],
                   detection_method: :automated,
                   confidence: 0.92
                 },
                 0.95
               )

      # 6. Verify complete lifecycle recorded
      status = Blackboard.get_memory_status()
      # nutrient, routing, 3 agent traces, response
      assert status.memory_distribution.hot >= 4
      # pattern emergence
      assert status.memory_distribution.warm >= 1
      # routing, 3 agents, response
      assert status.memory_distribution.patterns >= 4

      # 7. Verify pattern analysis
      analysis = Blackboard.get_pattern_analysis()
      assert analysis.routing.total_routing_decisions >= 1
      assert analysis.agents.total_agent_traces >= 3
      assert analysis.quality.total_responses >= 1
    end

    test "simulates evolution cycle with genetic memory" do
      # Run multiple evolution cycles
      for cycle <- 1..5 do
        mutations =
          Enum.map(1..cycle, fn i ->
            %{type: Enum.random([:crossover, :mutation, :insertion]), gene: "gene-#{i}"}
          end)

        selections =
          Enum.map(1..3, fn i ->
            %{id: "variant-#{cycle}-#{i}", fitness: :rand.uniform()}
          end)

        fitness_scores = Enum.map(1..10, fn _ -> :rand.uniform() end)

        assert :ok = Blackboard.record_evolution_log(cycle, mutations, selections, fitness_scores)
      end

      # Verify evolution tracking
      analysis = Blackboard.get_pattern_analysis()
      assert analysis.evolution.total_cycles >= 5

      # Replay evolution pattern
      replay = Blackboard.replay_memory_pattern(:evolution_log, :last_24h)
      assert replay.insights.event_count >= 5
    end
  end

  # ===== Multi-Agent Coordination Tests =====

  describe "multi-agent coordination" do
    test "coordinates 10 concurrent agents through blackboard" do
      task_uuid = "multi-agent-#{System.unique_integer([:positive])}"

      # Simulate 10 agents working concurrently
      agent_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            agent_id = "agent-#{i}"

            # Record processing stages
            for stage <- [:init, :process, :complete] do
              Blackboard.record_agent_trace(
                task_uuid,
                agent_id,
                stage,
                :rand.uniform(1000),
                %{iteration: i, stage: stage}
              )

              Process.sleep(:rand.uniform(10))
            end

            agent_id
          end)
        end

      # Wait for all agents
      completed_agents = Task.await_many(agent_tasks, 30_000)
      assert length(completed_agents) == 10

      # Verify all traces recorded
      traces = Blackboard.get_memories(:agent_trace)
      # 10 agents × 3 stages
      assert length(traces) >= 30

      # Verify patterns captured
      patterns = Blackboard.search_patterns(:agent_performance)
      assert length(patterns) >= 30
    end

    test "tracks agent performance across multiple tasks" do
      # Simulate agent handling multiple tasks
      for task_num <- 1..5 do
        task_uuid = "task-#{task_num}"

        Blackboard.record_agent_trace(task_uuid, "specialist-agent", :init, 50 + task_num * 10)
        Blackboard.record_agent_trace(task_uuid, "specialist-agent", :process, 200 + task_num * 20)
        Blackboard.record_agent_trace(task_uuid, "specialist-agent", :complete, 30)

        response = %{
          agent: "specialist-agent",
          content: "Task #{task_num} completed successfully",
          latency_ms: 280 + task_num * 30,
          metadata: %{task_num: task_num}
        }

        Blackboard.record_response_archive(task_uuid, response, 0.8 + task_num * 0.02)
      end

      # Analyze agent patterns
      analysis = Blackboard.get_pattern_analysis()

      assert analysis.agents.total_agent_traces >= 10
      assert Map.has_key?(analysis.agents.agent_efficiency, "specialist-agent")
      assert analysis.quality.total_responses >= 5
    end
  end

  # ===== Memory Tier and Decay Tests =====

  describe "memory tier transitions" do
    test "memories are stored in correct tiers based on type" do
      # Nutrient entries → hot
      context = %TaskContext{
        uuid: "tier-test-#{System.unique_integer([:positive])}",
        origin: :test,
        purpose: :tier_test,
        content: %{user: "Testing memory tiers", system: "", messages: []},
        metadata: %{}
      }

      Blackboard.record_nutrient_entry(context)

      # Evolution logs → warm
      Blackboard.record_evolution_log(1, [], [], [0.5])

      # Pattern emergence → warm
      Blackboard.record_pattern_emergence(:test_pattern, %{}, 0.5)

      # System vitals → hot
      Blackboard.record_system_vitals(%{heartbeat_bpm: 80})

      status = Blackboard.get_memory_status()

      # Verify tier distribution
      # nutrient + vitals
      assert status.memory_distribution.hot >= 2
      # evolution + pattern
      assert status.memory_distribution.warm >= 2
    end

    test "verifies memory health calculation" do
      # Add entries to different tiers
      for i <- 1..10 do
        Blackboard.record_agent_trace("task-#{i}", "agent-#{i}", :init, 10.0)
      end

      for i <- 1..5 do
        Blackboard.record_evolution_log(i, [], [], [0.5])
      end

      status = Blackboard.get_memory_status()

      # Memory health should be between 0 and 1
      assert status.lifecycle.memory_health >= 0.0
      assert status.lifecycle.memory_health <= 1.0
    end
  end

  # ===== Pattern Analysis Tests =====

  describe "pattern analysis workflows" do
    test "detects routing strategy correlations" do
      # Record routing decisions with different entropy levels
      strategies = [:sequential, :parallel, :hybrid, :emergency]

      for {strategy, entropy} <- Enum.zip(strategies, [0.1, 0.4, 0.6, 0.9]) do
        for _ <- 1..5 do
          context = %TaskContext{
            uuid: "routing-#{System.unique_integer([:positive])}",
            origin: :test,
            purpose: :pattern_test,
            content: %{user: "Test", system: "", messages: []},
            metadata: %{}
          }

          routing_plan = %{
            strategy: strategy,
            agents: ["agent-1", "agent-2"],
            entropy: entropy + :rand.uniform() * 0.1,
            estimated_duration: 1000,
            metadata: %{system_load: 0.5}
          }

          Blackboard.record_routing_decision(context, routing_plan)
        end
      end

      analysis = Blackboard.get_pattern_analysis()

      # Should have routing patterns - at least one per strategy
      assert analysis.routing.total_routing_decisions >= 4
      assert map_size(analysis.routing.strategy_distribution) >= 1
    end

    test "tracks quality-latency correlation" do
      # Record responses with varying quality and latency
      for _ <- 1..20 do
        latency = :rand.uniform(5000)
        # Inverse correlation: lower latency = higher quality
        quality = max(0.1, 1.0 - latency / 6000)

        response = %{
          agent: "quality-test-agent",
          content: String.duplicate("x", :rand.uniform(1000)),
          latency_ms: latency,
          metadata: %{}
        }

        Blackboard.record_response_archive(
          "task-#{System.unique_integer([:positive])}",
          response,
          quality
        )
      end

      analysis = Blackboard.get_pattern_analysis()

      assert analysis.quality.total_responses >= 20
      # Correlation should exist (negative expected)
      assert is_float(analysis.quality.quality_latency_correlation)
    end

    test "replays memory patterns with insights" do
      # Create diverse activity
      for i <- 1..15 do
        Blackboard.record_agent_trace("task-#{i}", "agent-replay", :process, i * 100.0)
      end

      replay = Blackboard.replay_memory_pattern(:agent_trace, :last_hour)

      assert replay.pattern_type == :agent_trace
      assert replay.insights.event_count >= 15
      assert is_list(replay.insights.insights)
    end
  end

  # ===== Stress Tests =====

  describe "stress testing" do
    @tag :slow
    test "handles high-volume concurrent writes" do
      task_count = 200
      agents_per_task = 3

      tasks =
        for i <- 1..task_count do
          Task.async(fn ->
            task_uuid = "stress-#{i}"

            for j <- 1..agents_per_task do
              Blackboard.record_agent_trace(task_uuid, "agent-#{j}", :stress, i * j)
            end

            :ok
          end)
        end

      results = Task.await_many(tasks, 60_000)

      assert Enum.all?(results, &(&1 == :ok))

      status = Blackboard.get_memory_status()
      assert status.memory_distribution.hot >= task_count * agents_per_task
    end

    @tag :slow
    test "handles burst of pattern recordings" do
      pattern_count = 100

      tasks =
        for i <- 1..pattern_count do
          Task.async(fn ->
            Blackboard.record_pattern_emergence(
              :burst_pattern,
              %{index: i, data: String.duplicate("x", 100)},
              :rand.uniform()
            )
          end)
        end

      results = Task.await_many(tasks, 30_000)

      assert Enum.all?(results, &(&1 == :ok))

      status = Blackboard.get_memory_status()
      assert status.memory_distribution.warm >= pattern_count
    end

    test "maintains consistency under concurrent reads and writes" do
      # Pre-populate
      for i <- 1..50 do
        Blackboard.record_agent_trace("initial-#{i}", "agent", :init, 10.0)
      end

      # Concurrent mixed operations
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            case rem(i, 4) do
              0 -> Blackboard.record_agent_trace("concurrent-#{i}", "agent", :test, 10.0)
              1 -> Blackboard.get_memories(:agent_trace, :last_hour)
              2 -> Blackboard.search_patterns(:agent_performance)
              3 -> Blackboard.get_memory_status()
            end
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All operations should complete
      assert length(results) == 100

      # Verify data integrity
      status = Blackboard.get_memory_status()
      # At least initial entries
      assert status.memory_distribution.hot >= 50
    end
  end

  # ===== Organism Health Monitoring Tests =====

  describe "organism health monitoring" do
    test "tracks vitals over time" do
      # Record multiple vitals readings
      for i <- 1..10 do
        vitals = %{
          heartbeat_bpm: 60 + i * 2,
          breathing_cycle_ms: 3000,
          temperature: 36.5 + i * 0.1,
          stress_level: i * 0.05,
          memory_usage: i * 0.02
        }

        Blackboard.record_system_vitals(vitals)
        Process.sleep(10)
      end

      # Get memories
      vitals_memories = Blackboard.get_memories(:system_vitals, :last_hour)

      assert length(vitals_memories) >= 10
    end

    test "provides comprehensive health check" do
      # Simulate activity
      for _ <- 1..5 do
        Blackboard.record_agent_trace("health-task", "health-agent", :check, 100.0)
      end

      health = Blackboard.health_check()

      assert health.memory_distribution.total >= 1
      assert health.lifecycle.memory_health >= 0.0
      assert health.utilization.memory_usage_mb >= 0.0
    end
  end

  # ===== Error Recovery Tests =====

  describe "error recovery" do
    test "continues operation after malformed input" do
      # Try various edge cases that might cause issues
      Blackboard.record_agent_trace("", "", nil, 0.0, %{})
      Blackboard.record_pattern_emergence(nil, nil, -1.0)
      Blackboard.record_system_vitals(%{})

      # Should still be operational
      status = Blackboard.get_memory_status()
      assert is_map(status)

      # Should still accept valid input
      assert :ok = Blackboard.record_agent_trace("valid", "agent", :test, 100.0)
    end
  end
end
