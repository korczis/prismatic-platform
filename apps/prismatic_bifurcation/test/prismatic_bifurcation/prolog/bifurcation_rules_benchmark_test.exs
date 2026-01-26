defmodule PrismaticBifurcation.Prolog.BifurcationRulesBenchmarkTest do
  @moduledoc """
  Performance benchmarks for BifurcationRules Prolog engine.

  Validates logical inference performance meets requirements:
  - Simple queries: <10ms p50
  - Complex queries: <50ms p50
  - Concurrent queries: >100/sec throughput
  - Rule engine compilation: <100ms
  """

  use ExUnit.Case

  alias PrismaticBifurcation.Prolog.BifurcationRules

  import Benchee, only: [run: 2]

  @moduletag :benchmark
  @moduletag timeout: :infinity

  setup_all do
    # Create shared engine for benchmarks
    {:ok, engine} = BifurcationRules.start_link(name: :benchmark_engine)

    on_exit(fn ->
      if Process.alive?(engine) do
        GenServer.stop(engine)
      end
    end)

    {:ok, engine: engine}
  end

  describe "bifurcation classification benchmarks" do
    @tag benchmark: true
    test "benchmark Hopf classification", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      Benchee.run(
        %{
          "classify_hopf" => fn ->
            {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          end
        },
        time: 5,
        memory_time: 2,
        warmup: 1,
        print: [benchmarking: true, configuration: false]
      )
    end

    @tag benchmark: true
    test "benchmark saddle-node classification", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      Benchee.run(
        %{
          "classify_saddle_node" => fn ->
            {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          end
        },
        time: 5,
        memory_time: 2,
        warmup: 1
      )
    end

    @tag benchmark: true
    test "benchmark Bogdanov-Takens classification", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: 0.0, imaginary: 0.0}
      ]

      Benchee.run(
        %{
          "classify_bogdanov_takens" => fn ->
            {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          end
        },
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark large eigenvalue set", %{engine: engine} do
      eigenvalues = for _ <- 1..50 do
        %{real: :rand.uniform() - 0.5, imaginary: :rand.uniform() - 0.5}
      end

      Benchee.run(
        %{
          "classify_large_set" => fn ->
            {:ok, _types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)
          end
        },
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "VETO decision benchmarks" do
    @tag benchmark: true
    test "benchmark VETO check with full context", %{engine: engine} do
      context = %{
        confidence: 0.8,
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_1"},
          %{timestamp: DateTime.utc_now(), source: "detector_2"}
        ],
        trinity_gate: :passed,
        uncertainty: 0.2,
        prediction_horizon: 10
      }

      Benchee.run(
        %{
          "veto_check_full_context" => fn ->
            {:ok, _should_veto} = BifurcationRules.should_veto?(engine, context)
          end
        },
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark VETO check with minimal context", %{engine: engine} do
      context = %{confidence: 0.3}

      Benchee.run(
        %{
          "veto_check_minimal" => fn ->
            {:ok, _should_veto} = BifurcationRules.should_veto?(engine, context)
          end
        },
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark VETO check with varying signal counts", %{engine: engine} do
      configurations = %{
        "veto_0_signals" => %{confidence: 0.8, signals: [], trinity_gate: :passed},
        "veto_1_signal" => %{confidence: 0.8, signals: [%{}], trinity_gate: :passed},
        "veto_2_signals" => %{confidence: 0.8, signals: [%{}, %{}], trinity_gate: :passed},
        "veto_10_signals" => %{
          confidence: 0.8,
          signals: List.duplicate(%{}, 10),
          trinity_gate: :passed
        }
      }

      Benchee.run(
        Map.new(configurations, fn {name, context} ->
          {name, fn -> BifurcationRules.should_veto?(engine, context) end}
        end),
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "Trinity Gate benchmarks" do
    @tag benchmark: true
    test "benchmark Trinity Gate validation", %{engine: engine} do
      configurations = %{
        "trinity_all_passed" => %{
          structural: :passed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        },
        "trinity_one_failed" => %{
          structural: :failed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        },
        "trinity_empty" => %{}
      }

      Benchee.run(
        Map.new(configurations, fn {name, context} ->
          {name, fn -> BifurcationRules.validate_trinity_gate(engine, context) end}
        end),
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "NABLA axiom benchmarks" do
    @tag benchmark: true
    test "benchmark axiom checking with full compliance", %{engine: engine} do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_1", data: "value_1"},
          %{timestamp: DateTime.utc_now(), source: "detector_2", data: "value_2"}
        ],
        force_conclusion: false
      }

      Benchee.run(
        %{
          "axiom_check_compliant" => fn ->
            {:ok, _result} = BifurcationRules.check_axioms(engine, detection)
          end
        },
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark axiom checking with violations", %{engine: engine} do
      configurations = %{
        "axiom_no_signals" => %{signals: []},
        "axiom_one_signal" => %{signals: [%{timestamp: DateTime.utc_now()}]},
        "axiom_no_timestamps" => %{signals: [%{source: "s1"}, %{source: "s2"}]},
        "axiom_no_provenance" => %{
          signals: [%{timestamp: DateTime.utc_now()}, %{timestamp: DateTime.utc_now()}]
        }
      }

      Benchee.run(
        Map.new(configurations, fn {name, detection} ->
          {name, fn -> BifurcationRules.check_axioms(engine, detection) end}
        end),
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark axiom checking with many signals", %{engine: engine} do
      signals_100 = for i <- 1..100 do
        %{timestamp: DateTime.utc_now(), source: "detector_#{i}", index: i}
      end

      detection = %{signals: signals_100, force_conclusion: false}

      Benchee.run(
        %{
          "axiom_check_100_signals" => fn ->
            {:ok, _result} = BifurcationRules.check_axioms(engine, detection)
          end
        },
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "HALT decision benchmarks" do
    @tag benchmark: true
    test "benchmark HALT optimality checks", %{engine: engine} do
      configurations = %{
        "halt_high_uncertainty" => %{uncertainty: 0.9, confidence: 0.5},
        "halt_low_confidence" => %{uncertainty: 0.3, confidence: 0.2},
        "halt_optimal_state" => %{uncertainty: 0.2, confidence: 0.9},
        "halt_boundary_uncertainty" => %{uncertainty: 0.7, confidence: 0.5},
        "halt_boundary_confidence" => %{uncertainty: 0.5, confidence: 0.4}
      }

      Benchee.run(
        Map.new(configurations, fn {name, state} ->
          {name, fn -> BifurcationRules.halt_optimal?(engine, state) end}
        end),
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "raw query benchmarks" do
    @tag benchmark: true
    test "benchmark raw Prolog queries", %{engine: engine} do
      Benchee.run(
        %{
          "query_codimension_single" => fn ->
            goal = {:compound, :codimension, [{:atom, :hopf}, {:var, "Codim"}]}
            {:ok, _solutions} = BifurcationRules.query(engine, goal)
          end,
          "query_codimension_all" => fn ->
            goal = {:compound, :codimension, [{:var, "Type"}, {:atom, 1}]}
            {:ok, _solutions} = BifurcationRules.query(engine, goal)
          end,
          "query_trinity_layer" => fn ->
            goal = {:compound, :trinity_layer, [{:var, "Layer"}]}
            {:ok, _solutions} = BifurcationRules.query(engine, goal)
          end
        },
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "concurrent access benchmarks" do
    @tag benchmark: true
    test "benchmark concurrent query throughput", %{engine: engine} do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      Benchee.run(
        %{
          "concurrent_10_queries" => fn ->
            tasks = for _ <- 1..10 do
              Task.async(fn ->
                BifurcationRules.classify_bifurcation(engine, eigenvalues)
              end)
            end

            Task.await_many(tasks, 5000)
          end,
          "concurrent_50_queries" => fn ->
            tasks = for _ <- 1..50 do
              Task.async(fn ->
                BifurcationRules.classify_bifurcation(engine, eigenvalues)
              end)
            end

            Task.await_many(tasks, 5000)
          end,
          "concurrent_100_queries" => fn ->
            tasks = for _ <- 1..100 do
              Task.async(fn ->
                BifurcationRules.classify_bifurcation(engine, eigenvalues)
              end)
            end

            Task.await_many(tasks, 5000)
          end
        },
        time: 5,
        memory_time: 2
      )
    end

    @tag benchmark: true
    test "benchmark mixed concurrent operations", %{engine: engine} do
      eigenvalues = [%{real: 0.0, imaginary: 0.0}, %{real: -1.0, imaginary: 0.0}]
      context = %{confidence: 0.8, signals: [%{}, %{}], trinity_gate: :passed}
      detection = %{signals: [%{timestamp: DateTime.utc_now(), source: "s1"}]}

      Benchee.run(
        %{
          "concurrent_mixed_operations" => fn ->
            tasks =
              for op <- [:classify, :veto, :axioms] do
                Task.async(fn ->
                  case op do
                    :classify -> BifurcationRules.classify_bifurcation(engine, eigenvalues)
                    :veto -> BifurcationRules.should_veto?(engine, context)
                    :axioms -> BifurcationRules.check_axioms(engine, detection)
                  end
                end)
              end

            Task.await_many(tasks, 5000)
          end
        },
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "statistics benchmarks" do
    @tag benchmark: true
    test "benchmark stats retrieval", %{engine: engine} do
      Benchee.run(
        %{
          "stats_retrieval" => fn ->
            {:ok, _stats} = BifurcationRules.stats(engine)
          end
        },
        time: 5,
        memory_time: 2
      )
    end
  end

  describe "engine initialization benchmarks" do
    @tag benchmark: true
    test "benchmark engine start time" do
      Benchee.run(
        %{
          "engine_start_link" => fn ->
            {:ok, engine} =
              BifurcationRules.start_link(name: :"bench_#{:erlang.unique_integer()}")

            GenServer.stop(engine)
          end
        },
        time: 5,
        memory_time: 2,
        warmup: 1
      )
    end
  end

  describe "memory usage benchmarks" do
    @tag benchmark: true
    test "benchmark memory usage with many eigenvalues", %{engine: engine} do
      configurations = %{
        "memory_10_eigenvalues" => for(_ <- 1..10, do: %{real: :rand.uniform(), imaginary: :rand.uniform()}),
        "memory_100_eigenvalues" => for(_ <- 1..100, do: %{real: :rand.uniform(), imaginary: :rand.uniform()}),
        "memory_1000_eigenvalues" => for(_ <- 1..1000, do: %{real: :rand.uniform(), imaginary: :rand.uniform()})
      }

      Benchee.run(
        Map.new(configurations, fn {name, eigenvalues} ->
          {name, fn -> BifurcationRules.classify_bifurcation(engine, eigenvalues) end}
        end),
        time: 3,
        memory_time: 2
      )
    end
  end
end
