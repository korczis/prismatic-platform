defmodule Prismatic.LLM.RouterV2MycelialTest do
  use ExUnit.Case, async: false

  alias Prismatic.LLM.RouterV2

  @moduledoc """
  Test suite for RouterV2 v2.2.0 mycelial integration and genetic optimization.

  Tests the revolutionary network learning and configuration evolution capabilities.
  """

  setup do
    # Start RouterV2 with mycelial integration enabled
    opts = [
      threshold: 0.10,
      cooldown_min: 50,
      cooldown_max: 100,
      sticky_lease_cycles: 1,
      enable_genetic_optimization: true,
      evolution_interval_ms: 60_000,
      # 1 minute for testing
      mutation_rate: 0.20,
      crossover_rate: 0.30
    ]

    {:ok, pid} = RouterV2.start_link(opts)
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

    {:ok, router_pid: pid}
  end

  describe "mycelial integration" do
    test "get_mycelial_stats returns network statistics" do
      {:ok, stats} = RouterV2.get_mycelial_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :mycelial_propagations)
      assert Map.has_key?(stats, :learnings_extracted)
      assert Map.has_key?(stats, :request_history_size)
      assert Map.has_key?(stats, :performance_window_size)
      assert Map.has_key?(stats, :learning_patterns)
      assert Map.has_key?(stats, :genetic_optimization)

      # Verify genetic optimization stats
      genetic = stats.genetic_optimization
      assert genetic.enabled == true
      assert genetic.generation == 0
      assert genetic.best_fitness == 0.0
      assert genetic.evolutions_count == 0
      assert %DateTime{} = genetic.last_evolution
    end

    test "record_response_performance updates mycelial state" do
      # Record some performance data
      request_id = "req-test-123"

      performance_data = %{
        provider: :anthropic,
        success: true,
        latency_ms: 1234,
        tokens_input: 1500,
        tokens_output: 800,
        actual_cost: 0.023,
        complexity: :moderate
      }

      :ok = RouterV2.record_response_performance(request_id, performance_data)

      # Give it time to process
      Process.sleep(50)

      {:ok, stats} = RouterV2.get_mycelial_stats()
      assert stats.performance_window_size == 1
    end

    test "multiple performance records build performance window" do
      # Record multiple responses
      for i <- 1..10 do
        RouterV2.record_response_performance("req-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000 + i * 100,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, stats} = RouterV2.get_mycelial_stats()
      assert stats.performance_window_size == 10
    end
  end

  describe "genetic optimization" do
    test "evolve_configuration triggers genetic evolution" do
      # Record some performance data first
      for i <- 1..20 do
        RouterV2.record_response_performance("req-evolve-#{i}", %{
          provider: :anthropic,
          success: rem(i, 5) != 0,
          # 80% success rate
          latency_ms: 800 + :rand.uniform(400),
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.015,
          complexity: :moderate
        })
      end

      Process.sleep(100)

      # Trigger evolution
      {:ok, result} = RouterV2.evolve_configuration()

      assert Map.has_key?(result, :generation)
      assert Map.has_key?(result, :fitness)
      assert Map.has_key?(result, :config_updated)

      # Verify generation incremented
      assert result.generation == 1

      # Fitness should be > 0 since we have data
      assert result.fitness > 0.0
    end

    test "genetic evolution improves fitness over time" do
      # Simulate good performance
      for i <- 1..30 do
        RouterV2.record_response_performance("req-good-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 500 + :rand.uniform(200),
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.008,
          complexity: :simple
        })
      end

      Process.sleep(100)

      # First evolution
      {:ok, gen1} = RouterV2.evolve_configuration()
      fitness1 = gen1.fitness

      # Add more good performance data
      for i <- 1..30 do
        RouterV2.record_response_performance("req-better-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 400 + :rand.uniform(100),
          # Even better latency
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.005,
          # Lower cost
          complexity: :simple
        })
      end

      Process.sleep(100)

      # Second evolution
      {:ok, gen2} = RouterV2.evolve_configuration()
      fitness2 = gen2.fitness

      # Fitness should be maintained or improved
      assert gen2.generation == 2
      assert fitness2 >= fitness1 * 0.9
      # Allow for slight variation due to config changes
    end

    test "genetic config mutation stays within bounds" do
      # Record performance data
      for i <- 1..25 do
        RouterV2.record_response_performance("req-bounds-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :moderate
        })
      end

      Process.sleep(100)

      # Trigger multiple evolutions
      for _gen <- 1..5 do
        {:ok, _result} = RouterV2.evolve_configuration()
        Process.sleep(10)
      end

      # Check that config parameters stayed within reasonable bounds
      {:ok, stats} = RouterV2.get_stats()
      config = stats.config

      # Verify threshold bounds (0.05 - 0.20)
      assert config.threshold >= 0.05
      assert config.threshold <= 0.20

      # Verify cooldown_min bounds (100 - 500)
      assert config.cooldown_min >= 100
      assert config.cooldown_min <= 500

      # Verify cooldown_max bounds (500 - 1500)
      assert config.cooldown_max >= 500
      assert config.cooldown_max <= 1500

      # Verify max_backoff bounds (3000 - 10000)
      assert config.max_backoff >= 3000
      assert config.max_backoff <= 10_000
    end
  end

  describe "fitness calculation" do
    test "fitness reflects success rate" do
      # 100% success rate
      for i <- 1..20 do
        RouterV2.record_response_performance("req-perfect-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, perfect_result} = RouterV2.evolve_configuration()
      perfect_fitness = perfect_result.fitness

      # Stop and restart router
      GenServer.stop(RouterV2)
      Process.sleep(100)

      {:ok, _pid} =
        RouterV2.start_link(
          enable_genetic_optimization: true,
          evolution_interval_ms: 60_000
        )

      # 50% success rate
      for i <- 1..20 do
        RouterV2.record_response_performance("req-half-#{i}", %{
          provider: :anthropic,
          success: rem(i, 2) == 0,
          # 50% success
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, half_result} = RouterV2.evolve_configuration()
      half_fitness = half_result.fitness

      # Perfect success rate should have higher fitness
      assert perfect_fitness > half_fitness
    end

    test "fitness reflects latency performance" do
      # Low latency
      for i <- 1..20 do
        RouterV2.record_response_performance("req-fast-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 500,
          # Fast
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, fast_result} = RouterV2.evolve_configuration()
      fast_fitness = fast_result.fitness

      # Stop and restart router
      GenServer.stop(RouterV2)
      Process.sleep(100)

      {:ok, _pid} =
        RouterV2.start_link(
          enable_genetic_optimization: true,
          evolution_interval_ms: 60_000
        )

      # High latency
      for i <- 1..20 do
        RouterV2.record_response_performance("req-slow-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 3000,
          # Slow
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, slow_result} = RouterV2.evolve_configuration()
      slow_fitness = slow_result.fitness

      # Lower latency should have higher fitness
      assert fast_fitness > slow_fitness
    end

    test "fitness reflects cost efficiency" do
      # Low cost
      for i <- 1..20 do
        RouterV2.record_response_performance("req-cheap-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.005,
          # Cheap
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, cheap_result} = RouterV2.evolve_configuration()
      cheap_fitness = cheap_result.fitness

      # Stop and restart router
      GenServer.stop(RouterV2)
      Process.sleep(100)

      {:ok, _pid} =
        RouterV2.start_link(
          enable_genetic_optimization: true,
          evolution_interval_ms: 60_000
        )

      # High cost
      for i <- 1..20 do
        RouterV2.record_response_performance("req-expensive-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.05,
          # Expensive
          complexity: :simple
        })
      end

      Process.sleep(100)

      {:ok, expensive_result} = RouterV2.evolve_configuration()
      expensive_fitness = expensive_result.fitness

      # Lower cost should have higher fitness
      assert cheap_fitness > expensive_fitness
    end
  end

  describe "hot code upgrade to v2.2.0" do
    test "upgrade from v1.0.0 adds mycelial and genetic state" do
      old_state = %{some_v1_field: "data"}

      {:ok, new_state} = RouterV2.code_change("1.0.0", old_state, nil)

      # Verify v2.2 mycelial state added
      assert Map.has_key?(new_state, :mycelial_state)
      assert Map.has_key?(new_state.mycelial_state, :request_history)
      assert Map.has_key?(new_state.mycelial_state, :performance_window)
      assert Map.has_key?(new_state.mycelial_state, :learning_patterns)
      assert Map.has_key?(new_state.mycelial_state, :network_coordination)

      # Verify v2.2 genetic state added
      assert Map.has_key?(new_state, :genetic_config)
      assert new_state.genetic_config.current_generation == 0
      assert new_state.genetic_config.best_fitness == 0.0
      assert new_state.genetic_config.fitness_history == []

      # Verify v2.2 telemetry stats
      assert Map.has_key?(new_state.telemetry_stats, :genetic_evolutions)
      assert Map.has_key?(new_state.telemetry_stats, :mycelial_learnings_extracted)
      assert Map.has_key?(new_state.telemetry_stats, :mycelial_propagations)

      # Verify v2.2 config
      assert new_state.config.enable_genetic_optimization == true
      assert new_state.config.mutation_rate == 0.15
      assert new_state.config.crossover_rate == 0.30
    end

    test "upgrade from v2.1.0 adds mycelial and genetic features" do
      old_state = %{
        task_affinities: %{},
        handoff_history: [],
        telemetry_stats: %{
          handoffs_executed: 10,
          handoffs_prevented: 50,
          sticky_leases_active: 5,
          cooldowns_active: 3,
          circuit_breaker_trips: 2,
          exponential_backoffs: 8
        },
        config: %{
          threshold: 0.12,
          cooldown_min: 400,
          cooldown_max: 900,
          sticky_lease_cycles: 2,
          max_backoff: 6000,
          backoff_multiplier: 2.5,
          circuit_breaker_threshold: 7,
          circuit_breaker_reset_timeout: 45_000
        },
        circuit_breakers: %{openai: :open}
      }

      {:ok, new_state} = RouterV2.code_change("2.1.0", old_state, nil)

      # Verify v2.1 state preserved
      assert new_state.telemetry_stats.handoffs_executed == 10
      assert new_state.telemetry_stats.circuit_breaker_trips == 2
      assert new_state.config.threshold == 0.12
      assert new_state.circuit_breakers == %{openai: :open}

      # Verify v2.2 additions
      assert Map.has_key?(new_state, :mycelial_state)
      assert Map.has_key?(new_state, :genetic_config)
      assert new_state.telemetry_stats.genetic_evolutions == 0
      assert new_state.telemetry_stats.mycelial_propagations == 0
      assert new_state.config.enable_genetic_optimization == true
    end
  end

  describe "performance" do
    test "mycelial overhead stays below 5ms" do
      # Measure overhead of mycelial integration
      start_time = System.monotonic_time(:millisecond)

      # Record 100 performance entries
      for i <- 1..100 do
        RouterV2.record_response_performance("req-perf-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :simple
        })
      end

      # Wait for processing
      Process.sleep(100)

      duration = System.monotonic_time(:millisecond) - start_time

      # Average overhead should be < 5ms per record
      avg_overhead = duration / 100

      assert avg_overhead < 5.0,
             "Mycelial overhead too high: #{avg_overhead}ms (target: <5ms)"
    end

    test "genetic evolution completes in reasonable time" do
      # Record data
      for i <- 1..50 do
        RouterV2.record_response_performance("req-timing-#{i}", %{
          provider: :anthropic,
          success: true,
          latency_ms: 1000,
          tokens_input: 1000,
          tokens_output: 500,
          actual_cost: 0.01,
          complexity: :moderate
        })
      end

      Process.sleep(100)

      # Measure evolution time
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = RouterV2.evolve_configuration()
      duration = System.monotonic_time(:millisecond) - start_time

      # Evolution should complete in < 100ms
      assert duration < 100,
             "Genetic evolution too slow: #{duration}ms (target: <100ms)"
    end
  end
end
