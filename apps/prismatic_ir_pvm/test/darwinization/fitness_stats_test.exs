defmodule Darwinization.FitnessStatsTest do
  use ExUnit.Case, async: true
  # doctest Darwinization.FitnessStats

  alias Darwinization.{FitnessSample, FitnessStats}

  describe "empty/0" do
    test "creates empty fitness stats with zero values" do
      stats = FitnessStats.empty()

      assert stats.success_count == 0
      assert stats.failure_count == 0
      assert stats.sample_count == 0
      assert stats.average_latency_ms == 0.0
      assert stats.p95_latency_ms == 0.0
      assert stats.average_cost_units == 0.0
      assert stats.total_cost_units == 0.0
      assert stats.ir_lint_error_count == 0
      assert stats.ir_lint_warning_count == 0
      assert stats.fitness_score == 0.0
      assert %DateTime{} = stats.last_updated
    end
  end

  describe "update_with_sample/2" do
    test "updates empty stats with first success sample" do
      stats = FitnessStats.empty()

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: 100.0,
        cost_units: 50,
        ir_lint_errors: 0,
        ir_lint_warnings: 1
      })

      {:ok, updated_stats} = FitnessStats.update_with_sample(stats, sample)

      assert updated_stats.success_count == 1
      assert updated_stats.failure_count == 0
      assert updated_stats.sample_count == 1
      assert updated_stats.average_latency_ms == 100.0
      assert updated_stats.p95_latency_ms == 100.0
      assert updated_stats.average_cost_units == 50.0
      assert updated_stats.total_cost_units == 50.0
      assert updated_stats.ir_lint_error_count == 0
      assert updated_stats.ir_lint_warning_count == 1
      assert updated_stats.fitness_score > 0.0
    end

    test "updates empty stats with first failure sample" do
      stats = FitnessStats.empty()

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: false,
        latency_ms: 200.0,
        cost_units: 75,
        ir_lint_errors: 2,
        ir_lint_warnings: 1
      })

      {:ok, updated_stats} = FitnessStats.update_with_sample(stats, sample)

      assert updated_stats.success_count == 0
      assert updated_stats.failure_count == 1
      assert updated_stats.sample_count == 1
      assert updated_stats.average_latency_ms == 200.0
      assert updated_stats.p95_latency_ms == 200.0
      assert updated_stats.average_cost_units == 75.0
      assert updated_stats.total_cost_units == 75.0
      assert updated_stats.ir_lint_error_count == 2
      assert updated_stats.ir_lint_warning_count == 1
      assert updated_stats.fitness_score == 0.0  # Failure means no fitness
    end

    test "updates stats with multiple samples using EMA" do
      stats = FitnessStats.empty()

      # First sample - success
      {:ok, sample1} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: 100.0,
        cost_units: 50
      })

      {:ok, stats1} = FitnessStats.update_with_sample(stats, sample1)

      # Second sample - success with different metrics
      {:ok, sample2} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: 200.0,
        cost_units: 100
      })

      {:ok, stats2} = FitnessStats.update_with_sample(stats1, sample2)

      assert stats2.success_count == 2
      assert stats2.failure_count == 0
      assert stats2.sample_count == 2

      # Latency should be weighted average (EMA)
      assert stats2.average_latency_ms > 100.0
      assert stats2.average_latency_ms < 200.0

      # Cost should accumulate total but average should be EMA
      assert stats2.total_cost_units == 150.0
      assert stats2.average_cost_units > 50.0
      assert stats2.average_cost_units < 100.0
    end

    test "calculates p95 latency correctly" do
      stats = FitnessStats.empty()

      # Add multiple samples with varying latencies
      latencies = [100.0, 150.0, 200.0, 250.0, 300.0, 350.0, 400.0, 450.0, 500.0, 1000.0]

      final_stats = Enum.reduce(latencies, stats, fn latency, acc_stats ->
        {:ok, sample} = FitnessSample.new(%{
          lineage_id: "lin_123",
          task_type: "test",
          success?: true,
          latency_ms: latency,
          cost_units: 50
        })

        {:ok, updated} = FitnessStats.update_with_sample(acc_stats, sample)
        updated
      end)

      # P95 should be around 95th percentile of the values
      # With 10 samples, 95th percentile should be the 9th highest value
      assert final_stats.p95_latency_ms >= 450.0
      assert final_stats.p95_latency_ms <= 1000.0
    end

    test "handles samples with nil optional fields" do
      stats = FitnessStats.empty()

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: nil,  # No latency data
        cost_units: nil   # No cost data
      })

      {:ok, updated_stats} = FitnessStats.update_with_sample(stats, sample)

      assert updated_stats.success_count == 1
      assert updated_stats.sample_count == 1
      assert updated_stats.average_latency_ms == 0.0
      assert updated_stats.average_cost_units == 0.0
      assert updated_stats.total_cost_units == 0.0
    end

    test "updates timestamp on each sample" do
      stats = FitnessStats.empty()
      original_timestamp = stats.last_updated

      :timer.sleep(1)  # Ensure timestamp difference

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true
      })

      {:ok, updated_stats} = FitnessStats.update_with_sample(stats, sample)

      assert DateTime.compare(updated_stats.last_updated, original_timestamp) == :gt
    end
  end

  describe "success_rate/1" do
    test "returns 0.0 for empty stats" do
      stats = FitnessStats.empty()
      assert FitnessStats.success_rate(stats) == 0.0
    end

    test "returns 1.0 for all successes" do
      stats = %FitnessStats{
        success_count: 5,
        failure_count: 0,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.success_rate(stats) == 1.0
    end

    test "returns 0.0 for all failures" do
      stats = %FitnessStats{
        success_count: 0,
        failure_count: 5,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.success_rate(stats) == 0.0
    end

    test "calculates partial success rate" do
      stats = %FitnessStats{
        success_count: 3,
        failure_count: 2,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.success_rate(stats) == 0.6
    end
  end

  describe "failure_rate/1" do
    test "returns 1.0 for empty stats" do
      stats = FitnessStats.empty()
      assert FitnessStats.failure_rate(stats) == 1.0
    end

    test "returns 0.0 for all successes" do
      stats = %FitnessStats{
        success_count: 5,
        failure_count: 0,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.failure_rate(stats) == 0.0
    end

    test "returns 1.0 for all failures" do
      stats = %FitnessStats{
        success_count: 0,
        failure_count: 5,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.failure_rate(stats) == 1.0
    end

    test "calculates partial failure rate" do
      stats = %FitnessStats{
        success_count: 3,
        failure_count: 2,
        sample_count: 5,
        last_updated: DateTime.utc_now()
      }

      assert FitnessStats.failure_rate(stats) == 0.4
    end
  end

  describe "merge/2" do
    test "merges two fitness stats correctly" do
      stats1 = %FitnessStats{
        success_count: 3,
        failure_count: 1,
        sample_count: 4,
        average_latency_ms: 100.0,
        p95_latency_ms: 150.0,
        average_cost_units: 50.0,
        total_cost_units: 200.0,
        ir_lint_error_count: 2,
        ir_lint_warning_count: 5,
        fitness_score: 0.8,
        last_updated: DateTime.utc_now()
      }

      stats2 = %FitnessStats{
        success_count: 2,
        failure_count: 2,
        sample_count: 4,
        average_latency_ms: 200.0,
        p95_latency_ms: 250.0,
        average_cost_units: 75.0,
        total_cost_units: 300.0,
        ir_lint_error_count: 1,
        ir_lint_warning_count: 3,
        fitness_score: 0.6,
        last_updated: DateTime.add(DateTime.utc_now(), 10, :second)
      }

      merged = FitnessStats.merge(stats1, stats2)

      assert merged.success_count == 5
      assert merged.failure_count == 3
      assert merged.sample_count == 8
      assert merged.total_cost_units == 500.0
      assert merged.ir_lint_error_count == 3
      assert merged.ir_lint_warning_count == 8

      # Should use the later timestamp
      assert DateTime.compare(merged.last_updated, stats1.last_updated) == :gt

      # Averages should be weighted by sample count
      expected_avg_latency = (100.0 * 4 + 200.0 * 4) / 8
      assert merged.average_latency_ms == expected_avg_latency

      expected_avg_cost = (50.0 * 4 + 75.0 * 4) / 8
      assert merged.average_cost_units == expected_avg_cost

      # P95 should be the higher value
      assert merged.p95_latency_ms == 250.0

      # Fitness should be recalculated based on merged stats
      assert merged.fitness_score >= 0.0
      assert merged.fitness_score <= 1.0
    end

    test "handles merging with empty stats" do
      stats = %FitnessStats{
        success_count: 3,
        failure_count: 1,
        sample_count: 4,
        average_latency_ms: 100.0,
        fitness_score: 0.8,
        last_updated: DateTime.utc_now()
      }

      empty_stats = FitnessStats.empty()

      # Merging with empty should preserve original
      merged1 = FitnessStats.merge(stats, empty_stats)
      assert merged1.success_count == stats.success_count
      assert merged1.sample_count == stats.sample_count
      assert merged1.fitness_score == stats.fitness_score

      # Merging empty with stats should equal stats
      merged2 = FitnessStats.merge(empty_stats, stats)
      assert merged2.success_count == stats.success_count
      assert merged2.sample_count == stats.sample_count
      assert merged2.fitness_score == stats.fitness_score
    end
  end

  describe "to_map/1" do
    test "converts fitness stats to map representation" do
      stats = %FitnessStats{
        success_count: 5,
        failure_count: 2,
        sample_count: 7,
        average_latency_ms: 150.5,
        p95_latency_ms: 200.0,
        average_cost_units: 75.0,
        total_cost_units: 525.0,
        ir_lint_error_count: 3,
        ir_lint_warning_count: 8,
        fitness_score: 0.85,
        last_updated: DateTime.utc_now()
      }

      map = FitnessStats.to_map(stats)

      assert map.success_count == 5
      assert map.failure_count == 2
      assert map.sample_count == 7
      assert map.average_latency_ms == 150.5
      assert map.p95_latency_ms == 200.0
      assert map.average_cost_units == 75.0
      assert map.total_cost_units == 525.0
      assert map.ir_lint_error_count == 3
      assert map.ir_lint_warning_count == 8
      assert map.fitness_score == 0.85
      assert map.last_updated == stats.last_updated
    end
  end

  describe "from_map/1" do
    test "creates fitness stats from map representation" do
      map = %{
        success_count: 5,
        failure_count: 2,
        sample_count: 7,
        average_latency_ms: 150.5,
        p95_latency_ms: 200.0,
        average_cost_units: 75.0,
        total_cost_units: 525.0,
        ir_lint_error_count: 3,
        ir_lint_warning_count: 8,
        fitness_score: 0.85,
        last_updated: DateTime.utc_now()
      }

      {:ok, stats} = FitnessStats.from_map(map)

      assert stats.success_count == 5
      assert stats.failure_count == 2
      assert stats.sample_count == 7
      assert stats.average_latency_ms == 150.5
      assert stats.p95_latency_ms == 200.0
      assert stats.average_cost_units == 75.0
      assert stats.total_cost_units == 525.0
      assert stats.ir_lint_error_count == 3
      assert stats.ir_lint_warning_count == 8
      assert stats.fitness_score == 0.85
      assert stats.last_updated == map.last_updated
    end

    test "validates map data" do
      # Missing required field
      map = %{
        success_count: 5,
        failure_count: 2
        # Missing other required fields
      }

      assert {:error, _reason} = FitnessStats.from_map(map)

      # Invalid data types
      map = %{
        success_count: "invalid",
        failure_count: 2,
        sample_count: 7,
        last_updated: DateTime.utc_now()
      }

      assert {:error, _reason} = FitnessStats.from_map(map)
    end
  end

  describe "EMA calculations" do
    test "exponential moving average behaves correctly" do
      stats = FitnessStats.empty()

      # Test EMA behavior with consistent values
      samples = for i <- 1..10 do
        {:ok, sample} = FitnessSample.new(%{
          lineage_id: "lin_123",
          task_type: "test",
          success?: true,
          latency_ms: 100.0,  # Consistent latency
          cost_units: 50      # Consistent cost
        })
        sample
      end

      final_stats = Enum.reduce(samples, stats, fn sample, acc ->
        {:ok, updated} = FitnessStats.update_with_sample(acc, sample)
        updated
      end)

      # With consistent values, average should converge to the value
      assert_in_delta final_stats.average_latency_ms, 100.0, 5.0
      assert_in_delta final_stats.average_cost_units, 50.0, 2.0

      # Test EMA with changing values
      {:ok, different_sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: 300.0,  # Much higher latency
        cost_units: 150     # Much higher cost
      })

      {:ok, updated_stats} = FitnessStats.update_with_sample(final_stats, different_sample)

      # Average should move towards the new value but not reach it immediately
      assert updated_stats.average_latency_ms > 100.0
      assert updated_stats.average_latency_ms < 300.0
      assert updated_stats.average_cost_units > 50.0
      assert updated_stats.average_cost_units < 150.0
    end
  end
end
