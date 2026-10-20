defmodule Prismatic.ML.CzechEvolutionEngineTest do
  # The engine is a named singleton with named ETS tables. Nothing starts it in
  # the test environment, so each test starts it under the test supervisor.
  use ExUnit.Case, async: false

  alias Prismatic.ML.CzechEvolutionEngine

  setup do
    case Process.whereis(CzechEvolutionEngine) do
      nil -> start_supervised!(CzechEvolutionEngine)
      _running -> :ok
    end

    :ok
  end

  describe "get_performance_insights/0" do
    test "returns performance insights successfully" do
      assert {:ok, insights} = CzechEvolutionEngine.get_performance_insights()

      assert is_integer(insights.total_requests)
      assert insights.total_requests > 0

      assert is_number(insights.avg_response_time_ms)
      assert insights.avg_response_time_ms > 0

      assert is_float(insights.success_rate)
      assert insights.success_rate >= 0 and insights.success_rate <= 1

      assert is_integer(insights.evolution_generation)

      assert is_list(insights.optimization_recommendations)
      assert %DateTime{} = insights.last_updated
    end

    test "includes optimization recommendations" do
      {:ok, insights} = CzechEvolutionEngine.get_performance_insights()

      assert !Enum.empty?(insights.optimization_recommendations)

      [first_rec | _] = insights.optimization_recommendations
      assert Map.has_key?(first_rec, :type)
      assert Map.has_key?(first_rec, :description)
      assert Map.has_key?(first_rec, :impact)
      assert Map.has_key?(first_rec, :effort)
    end
  end

  describe "get_evolution_status/0" do
    test "returns evolution status successfully" do
      assert {:ok, status} = CzechEvolutionEngine.get_evolution_status()

      assert is_binary(status.model_version)
      assert is_integer(status.generation)
      assert is_float(status.fitness_score)
      assert status.fitness_score >= 0 and status.fitness_score <= 1

      assert %DateTime{} = status.last_evolution
      assert status.training_status == :idle
    end

    test "includes ML metrics" do
      {:ok, status} = CzechEvolutionEngine.get_evolution_status()

      assert Map.has_key?(status, :metrics)
      metrics = status.metrics

      assert is_float(metrics.accuracy)
      assert is_float(metrics.precision)
      assert is_float(metrics.recall)
      assert is_float(metrics.f1_score)

      # All metrics should be between 0 and 1
      assert metrics.accuracy >= 0 and metrics.accuracy <= 1
      assert metrics.precision >= 0 and metrics.precision <= 1
      assert metrics.recall >= 0 and metrics.recall <= 1
      assert metrics.f1_score >= 0 and metrics.f1_score <= 1
    end

    test "includes adaptations list" do
      {:ok, status} = CzechEvolutionEngine.get_evolution_status()

      assert is_list(status.adaptations)
      assert !Enum.empty?(status.adaptations)

      Enum.each(status.adaptations, fn adaptation ->
        assert is_binary(adaptation)
      end)
    end
  end

  describe "evolve/0" do
    test "triggers evolution cycle successfully" do
      assert :ok = CzechEvolutionEngine.evolve()
    end

    test "can be called multiple times" do
      assert :ok = CzechEvolutionEngine.evolve()
      assert :ok = CzechEvolutionEngine.evolve()
      assert :ok = CzechEvolutionEngine.evolve()
    end
  end

  describe "record_performance/3" do
    test "records API search performance" do
      assert :ok =
               CzechEvolutionEngine.record_performance(:api_search, :search, %{
                 duration_ms: 150,
                 result_count: 25,
                 cache_hit: false
               })
    end

    test "records bulk operation performance" do
      assert :ok =
               CzechEvolutionEngine.record_performance(:api_bulk, :batch_lookup, %{
                 duration_ms: 2500,
                 items_processed: 100,
                 success_rate: 0.98
               })
    end

    test "records entity lookup performance" do
      assert :ok =
               CzechEvolutionEngine.record_performance(:api_entity, :ico_lookup, %{
                 duration_ms: 85,
                 source: "ares",
                 cache_hit: true
               })
    end

    test "handles minimal metrics" do
      assert :ok = CzechEvolutionEngine.record_performance(:generic, :operation, %{})
    end

    test "handles complex metrics" do
      complex_metrics = %{
        duration_ms: 500,
        memory_used_bytes: 1_024_000,
        cpu_time_ms: 250,
        io_operations: 42,
        cache_stats: %{
          hits: 10,
          misses: 5,
          hit_rate: 0.67
        },
        nested: %{
          deep: %{
            value: "test"
          }
        }
      }

      assert :ok = CzechEvolutionEngine.record_performance(:complex, :test, complex_metrics)
    end
  end

  describe "integration" do
    test "full workflow: record -> evolve -> check status" do
      # Record some performance data
      :ok =
        CzechEvolutionEngine.record_performance(:api_search, :search, %{
          duration_ms: 100,
          success: true
        })

      :ok =
        CzechEvolutionEngine.record_performance(:api_search, :search, %{
          duration_ms: 150,
          success: true
        })

      :ok =
        CzechEvolutionEngine.record_performance(:api_search, :search, %{
          duration_ms: 200,
          success: false
        })

      # Trigger evolution
      :ok = CzechEvolutionEngine.evolve()

      # Check insights reflect the data
      {:ok, insights} = CzechEvolutionEngine.get_performance_insights()
      assert insights.success_rate > 0

      # Check evolution status
      {:ok, status} = CzechEvolutionEngine.get_evolution_status()
      assert status.generation > 0
    end
  end

  describe "pattern learning and prediction" do
    test "learn_pattern/3 accepts a pattern submission" do
      assert :ok = CzechEvolutionEngine.learn_pattern(:ico_extraction, %{regex: "\\d{8}"}, 0.9)
      # The submission is a cast; a call afterwards proves the engine is still up.
      assert {:ok, _status} = CzechEvolutionEngine.get_evolution_status()
    end

    test "get_optimal_patterns/2 answers patterns for an unseen registry" do
      patterns = CzechEvolutionEngine.get_optimal_patterns(:unseen_registry, :unseen_type)

      assert is_list(patterns)
      assert patterns != []
      assert Enum.all?(patterns, &is_map/1)
    end

    test "predict_optimal_source/1 names a source" do
      assert {:ok, source} = CzechEvolutionEngine.predict_optimal_source([0.1, 0.2, 0.3])
      assert is_atom(source)
    end
  end
end
