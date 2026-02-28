defmodule PrismaticBifurcation.Supreme.UnifiedEngineBenchmarkTest do
  @moduledoc """
  Performance benchmarks for Supreme Unified Bifurcation Engine.

  These benchmarks measure the performance characteristics of the unified engine
  across all integration layers and under realistic platform-wide load conditions.

  ## Benchmark Coverage

  - Single analysis performance
  - Bulk analysis throughput
  - Quick analysis latency
  - DIL wrapping overhead
  - Platform status query performance
  - Concurrent access scalability
  - VETO/HALT evaluation performance
  - Trinity Gate validation performance
  - Stack Mode integration overhead
  - History management performance
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :benchmark
  @moduletag timeout: 300_000

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    Benchee.init()
  end

  setup do
    name = :"bench_engine_#{:erlang.unique_integer([:positive])}"
    {:ok, engine} = UnifiedEngine.start_link(name: name, enable_prolog: false, enable_lean4: false)

    on_exit(fn ->
      if Process.alive?(engine) do
        GenServer.stop(engine)
      end
    end)

    {:ok, engine: engine}
  end

  # ============================================================================
  # Benchmark: Core Analysis Performance
  # ============================================================================

  describe "Benchmark: Core Analysis" do
    @tag benchmark: true
    test "B1: single analyze call with 20-point series", %{engine: engine} do
      data = generate_test_series(20, :normal)
      context = default_context()

      Benchee.run(
        %{
          "analyze_20pt" => fn -> UnifiedEngine.analyze(engine, data, context) end
        },
        time: 3,
        warmup: 1,
        memory_time: 1,
        formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
      )
    end

    @tag benchmark: true
    test "B2: single analyze call with 100-point series", %{engine: engine} do
      data = generate_test_series(100, :normal)
      context = default_context()

      Benchee.run(
        %{
          "analyze_100pt" => fn -> UnifiedEngine.analyze(engine, data, context) end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B3: analyze with different bifurcation patterns", %{engine: engine} do
      context = default_context()

      Benchee.run(
        %{
          "normal_series" => fn ->
            data = generate_test_series(20, :normal)
            UnifiedEngine.analyze(engine, data, context)
          end,
          "oscillating_series" => fn ->
            data = generate_test_series(20, :oscillating)
            UnifiedEngine.analyze(engine, data, context)
          end,
          "critical_series" => fn ->
            data = generate_test_series(20, :critical)
            UnifiedEngine.analyze(engine, data, context)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B4: bulk sequential analyze operations", %{engine: engine} do
      datasets = Enum.map(1..10, fn _ -> generate_test_series(20, :normal) end)
      context = default_context()

      Benchee.run(
        %{
          "bulk_10_analyses" => fn ->
            Enum.each(datasets, fn data ->
              UnifiedEngine.analyze(engine, data, context)
            end)
          end
        },
        time: 5,
        warmup: 1,
        memory_time: 2
      )
    end
  end

  # ============================================================================
  # Benchmark: Quick Analysis Performance
  # ============================================================================

  describe "Benchmark: Quick Analysis" do
    @tag benchmark: true
    test "B5: quick_analyze latency", %{engine: engine} do
      data = generate_test_series(20, :oscillating)

      Benchee.run(
        %{
          "quick_analyze_hopf" => fn ->
            UnifiedEngine.quick_analyze(engine, data, detector: :hopf)
          end,
          "quick_analyze_saddle_node" => fn ->
            UnifiedEngine.quick_analyze(engine, data, detector: :saddle_node)
          end,
          "quick_analyze_pitchfork" => fn ->
            UnifiedEngine.quick_analyze(engine, data, detector: :pitchfork)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B6: quick_analyze vs full analyze comparison", %{engine: engine} do
      data = generate_test_series(20, :normal)
      context = default_context()

      Benchee.run(
        %{
          "quick_analyze" => fn ->
            UnifiedEngine.quick_analyze(engine, data, detector: :hopf)
          end,
          "full_analyze" => fn ->
            UnifiedEngine.analyze(engine, data, context)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: DIL Integration Performance
  # ============================================================================

  describe "Benchmark: DIL Integration" do
    @tag benchmark: true
    test "B7: DIL wrapping overhead", %{engine: engine} do
      data = generate_test_series(20, :normal)
      context = default_context()

      Benchee.run(
        %{
          "analyze_raw" => fn ->
            UnifiedEngine.analyze(engine, data, context)
          end,
          "analyze_dil" => fn ->
            UnifiedEngine.analyze_dil(engine, data, context)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B8: quick_analyze_dil overhead", %{engine: engine} do
      data = generate_test_series(20, :normal)

      Benchee.run(
        %{
          "quick_analyze_raw" => fn ->
            UnifiedEngine.quick_analyze(engine, data, detector: :hopf)
          end,
          "quick_analyze_dil" => fn ->
            UnifiedEngine.quick_analyze_dil(engine, data, detector: :hopf)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: Platform Status and Monitoring
  # ============================================================================

  describe "Benchmark: Platform Status" do
    @tag benchmark: true
    test "B9: platform_status query performance", %{engine: engine} do
      # Populate some history first
      data = generate_test_series(20, :normal)
      context = default_context()

      Enum.each(1..10, fn _ ->
        UnifiedEngine.analyze(engine, data, context)
      end)

      Benchee.run(
        %{
          "platform_status" => fn ->
            UnifiedEngine.platform_status(engine)
          end
        },
        time: 2,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B10: platform_status with growing history", %{engine: engine} do
      data = generate_test_series(20, :normal)
      context = default_context()

      Benchee.run(
        %{
          "status_with_10_history" => fn ->
            # Build 10 entries
            Enum.each(1..10, fn _ ->
              UnifiedEngine.analyze(engine, data, context)
            end)

            UnifiedEngine.platform_status(engine)
          end,
          "status_with_50_history" => fn ->
            # Build 50 entries
            Enum.each(1..50, fn _ ->
              UnifiedEngine.analyze(engine, data, context)
            end)

            UnifiedEngine.platform_status(engine)
          end,
          "status_with_100_history" => fn ->
            # Build 100 entries
            Enum.each(1..100, fn _ ->
              UnifiedEngine.analyze(engine, data, context)
            end)

            UnifiedEngine.platform_status(engine)
          end
        },
        time: 5,
        warmup: 1,
        memory_time: 2
      )
    end
  end

  # ============================================================================
  # Benchmark: VETO and HALT Authorities
  # ============================================================================

  describe "Benchmark: VETO and HALT" do
    @tag benchmark: true
    test "B11: evaluate_veto performance", %{engine: engine} do
      high_confidence = %{
        confidence: 0.95,
        bifurcation_type: :none,
        signals: ["s1", "s2"],
        trinity_gate_passed: true
      }

      low_confidence = %{
        confidence: 0.3,
        bifurcation_type: :crisis,
        signals: [],
        trinity_gate_passed: false
      }

      Benchee.run(
        %{
          "veto_high_confidence" => fn ->
            UnifiedEngine.evaluate_veto(engine, high_confidence)
          end,
          "veto_low_confidence" => fn ->
            UnifiedEngine.evaluate_veto(engine, low_confidence)
          end
        },
        time: 2,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B12: evaluate_halt performance", %{engine: engine} do
      low_uncertainty = %{
        current_state: %{bifurcation_type: :none},
        available_actions: [:proceed, :halt],
        uncertainty_level: 0.2
      }

      high_uncertainty = %{
        current_state: %{bifurcation_type: :crisis},
        available_actions: [:proceed, :halt, :investigate],
        uncertainty_level: 0.8
      }

      Benchee.run(
        %{
          "halt_low_uncertainty" => fn ->
            UnifiedEngine.evaluate_halt(engine, low_uncertainty)
          end,
          "halt_high_uncertainty" => fn ->
            UnifiedEngine.evaluate_halt(engine, high_uncertainty)
          end
        },
        time: 2,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: Stack Mode Integration
  # ============================================================================

  describe "Benchmark: Stack Mode" do
    @tag benchmark: true
    test "B13: register_stack_frame throughput", %{engine: engine} do
      frames = Enum.map(1..100, fn i ->
        {i, %{session_id: "session_#{i}", has_bifurcation: false}}
      end)

      Benchee.run(
        %{
          "register_100_frames" => fn ->
            Enum.each(frames, fn {frame_id, context} ->
              UnifiedEngine.register_stack_frame(engine, frame_id, context)
            end)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end

    @tag benchmark: true
    test "B14: check_hard_stop performance", %{engine: engine} do
      normal_context = %{frame_id: 1}

      violation_context = %{
        frame_id: 1,
        axiom_violations: [:signal_plurality, :provenance_mandatory]
      }

      Benchee.run(
        %{
          "hard_stop_normal" => fn ->
            UnifiedEngine.check_hard_stop(engine, normal_context)
          end,
          "hard_stop_violations" => fn ->
            UnifiedEngine.check_hard_stop(engine, violation_context)
          end
        },
        time: 2,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: Trinity Gate Validation
  # ============================================================================

  describe "Benchmark: Trinity Gate" do
    @tag benchmark: true
    test "B15: trinity_gate_validate performance", %{engine: engine} do
      simple_entity = %{
        type: :decision,
        content: "test decision",
        confidence: 0.9
      }

      complex_entity = %{
        type: :action,
        content: "complex action with extensive metadata",
        confidence: 0.85,
        metadata: %{
          source: "agent_001",
          timestamp: DateTime.utc_now(),
          dependencies: ["dep1", "dep2", "dep3"],
          rationale: "Comprehensive reasoning chain"
        }
      }

      Benchee.run(
        %{
          "trinity_simple" => fn ->
            UnifiedEngine.trinity_gate_validate(engine, simple_entity)
          end,
          "trinity_complex" => fn ->
            UnifiedEngine.trinity_gate_validate(engine, complex_entity)
          end,
          "trinity_empty" => fn ->
            UnifiedEngine.trinity_gate_validate(engine, %{})
          end
        },
        time: 2,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: Concurrent Access Scalability
  # ============================================================================

  describe "Benchmark: Concurrent Access" do
    @tag benchmark: true
    test "B16: concurrent analyze scalability", %{engine: engine} do
      data = generate_test_series(20, :normal)
      context = default_context()

      Benchee.run(
        %{
          "concurrent_2_tasks" => fn ->
            tasks = Enum.map(1..2, fn _ ->
              Task.async(fn -> UnifiedEngine.analyze(engine, data, context) end)
            end)
            Task.await_many(tasks, 30_000)
          end,
          "concurrent_5_tasks" => fn ->
            tasks = Enum.map(1..5, fn _ ->
              Task.async(fn -> UnifiedEngine.analyze(engine, data, context) end)
            end)
            Task.await_many(tasks, 30_000)
          end,
          "concurrent_10_tasks" => fn ->
            tasks = Enum.map(1..10, fn _ ->
              Task.async(fn -> UnifiedEngine.analyze(engine, data, context) end)
            end)
            Task.await_many(tasks, 30_000)
          end
        },
        time: 5,
        warmup: 1,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "B17: concurrent platform_status scalability", %{engine: engine} do
      Benchee.run(
        %{
          "concurrent_10_status" => fn ->
            tasks = Enum.map(1..10, fn _ ->
              Task.async(fn -> UnifiedEngine.platform_status(engine) end)
            end)
            Task.await_many(tasks, 5_000)
          end,
          "concurrent_50_status" => fn ->
            tasks = Enum.map(1..50, fn _ ->
              Task.async(fn -> UnifiedEngine.platform_status(engine) end)
            end)
            Task.await_many(tasks, 5_000)
          end
        },
        time: 3,
        warmup: 1,
        memory_time: 1
      )
    end
  end

  # ============================================================================
  # Benchmark: End-to-End Platform Simulation
  # ============================================================================

  describe "Benchmark: Platform Simulation" do
    @tag benchmark: true
    test "B18: realistic platform workload simulation", %{engine: engine} do
      # Simulate a realistic mix of operations
      context = default_context()

      Benchee.run(
        %{
          "platform_workload" => fn ->
            # Mix of operations representing real platform usage
            data = generate_test_series(20, :normal)

            # 60% quick analyze
            UnifiedEngine.quick_analyze(engine, data, detector: :hopf)
            UnifiedEngine.quick_analyze(engine, data, detector: :saddle_node)
            UnifiedEngine.quick_analyze(engine, data, detector: :pitchfork)

            # 30% full analyze
            UnifiedEngine.analyze(engine, data, context)

            # 5% platform status
            UnifiedEngine.platform_status(engine)

            # 3% veto evaluation
            UnifiedEngine.evaluate_veto(engine, %{
              confidence: 0.8,
              bifurcation_type: :none,
              signals: ["s1"],
              trinity_gate_passed: true
            })

            # 2% stack frame registration
            UnifiedEngine.register_stack_frame(engine, 1, %{
              session_id: "test",
              has_bifurcation: false
            })
          end
        },
        time: 5,
        warmup: 2,
        memory_time: 2
      )
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp generate_test_series(length, :normal) do
    Enum.map(1..length, fn _ -> 0.5 + :rand.uniform() * 0.1 - 0.05 end)
  end

  defp generate_test_series(length, :oscillating) do
    Enum.map(1..length, fn i -> 0.5 + :math.sin(i * 0.5) * 0.3 end)
  end

  defp generate_test_series(length, :critical) do
    Enum.with_index(1..length)
    |> Enum.map(fn {_, i} ->
      if i < div(length, 2) do
        0.3 + :rand.uniform() * 0.1
      else
        0.7 + :rand.uniform() * 0.2
      end
    end)
  end

  defp default_context do
    %{
      source: :test,
      session_id: nil,
      frame_id: nil,
      agent_id: "bench_agent",
      conversation_stack: nil,
      epistemic_level: 0,
      confidence_threshold: 0.80,
      require_formal_verification: false,
      require_prolog_reasoning: false
    }
  end
end
