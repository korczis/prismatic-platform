defmodule Prismatic.LLM.Bridges.ChatGPT.BenchmarksTest do
  @moduledoc """
  Test suite for ChatGPT Benchmarks module.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPT.Benchmarks

  setup do
    # Start a fresh benchmarks process for each test
    start_supervised!(
      {Benchmarks,
       name: :"benchmarks_#{:rand.uniform(1_000_000)}",
       ets_table: :"benchmarks_ets_#{:rand.uniform(1_000_000)}"}
    )

    :ok
  end

  describe "record/2" do
    test "records a measurement" do
      measurement = %{
        latency_ms: 234,
        input_tokens: 150,
        output_tokens: 200,
        model: "gpt-4o",
        success: true
      }

      assert :ok = Benchmarks.record(:chat_completion, measurement)
    end

    test "records multiple measurements" do
      for i <- 1..10 do
        measurement = %{
          latency_ms: 200 + i * 10,
          input_tokens: 100 + i * 10,
          output_tokens: 150 + i * 20,
          model: "gpt-4o",
          success: true
        }

        assert :ok = Benchmarks.record(:chat_completion, measurement)
      end
    end
  end

  describe "record_start/2 and record_end/2" do
    test "records timing with start/end pattern" do
      ref = Benchmarks.record_start(:chat_completion, %{model: "gpt-4o"})

      # Simulate some work
      Process.sleep(10)

      result = %{
        input_tokens: 150,
        output_tokens: 200,
        success: true
      }

      assert :ok = Benchmarks.record_end(ref, result)
    end
  end

  describe "get_stats/2" do
    test "returns :not_found for empty benchmark" do
      assert {:error, :not_found} = Benchmarks.get_stats(:nonexistent)
    end

    test "returns stats for recorded measurements" do
      # Record some measurements
      for i <- 1..5 do
        measurement = %{
          latency_ms: 100 * i,
          input_tokens: 100,
          output_tokens: 200,
          model: "gpt-4o",
          success: true,
          cost: 0.001 * i
        }

        Benchmarks.record(:chat_completion, measurement)
      end

      # Wait for async casts to complete
      Process.sleep(50)

      assert {:ok, stats} = Benchmarks.get_stats(:chat_completion)

      assert stats.count == 5
      assert stats.success_rate == 100.0
      assert is_map(stats.latency)
      assert stats.latency.min == 100
      assert stats.latency.max == 500
      assert is_map(stats.throughput)
      assert is_map(stats.cost)
      assert is_map(stats.by_model)
      assert Map.has_key?(stats.by_model, "gpt-4o")
    end

    test "calculates correct percentiles" do
      # Record 10 measurements with known latencies
      for latency <- [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000] do
        measurement = %{
          latency_ms: latency,
          input_tokens: 100,
          output_tokens: 200,
          model: "gpt-4o",
          success: true
        }

        Benchmarks.record(:percentile_test, measurement)
      end

      Process.sleep(50)

      assert {:ok, stats} = Benchmarks.get_stats(:percentile_test)

      assert stats.latency.min == 100
      assert stats.latency.max == 1000
      assert stats.latency.p50 == 500
      assert stats.latency.p90 == 900
      assert stats.latency.p99 == 1000
    end

    test "tracks per-model statistics" do
      # Record for different models
      models = ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"]

      for model <- models do
        for _ <- 1..3 do
          measurement = %{
            latency_ms: :rand.uniform(500),
            input_tokens: 100,
            output_tokens: 200,
            model: model,
            success: true
          }

          Benchmarks.record(:multi_model, measurement)
        end
      end

      Process.sleep(50)

      assert {:ok, stats} = Benchmarks.get_stats(:multi_model)

      assert stats.count == 9
      assert map_size(stats.by_model) == 3

      for model <- models do
        assert Map.has_key?(stats.by_model, model)
        assert stats.by_model[model].count == 3
      end
    end
  end

  describe "get_all_stats/1" do
    test "returns empty map when no benchmarks" do
      assert Benchmarks.get_all_stats() == %{}
    end

    test "returns stats for all benchmarks" do
      Benchmarks.record(:benchmark_a, %{
        latency_ms: 100,
        input_tokens: 50,
        output_tokens: 100,
        model: "gpt-4o",
        success: true
      })

      Benchmarks.record(:benchmark_b, %{
        latency_ms: 200,
        input_tokens: 50,
        output_tokens: 100,
        model: "gpt-4o",
        success: true
      })

      Process.sleep(50)

      all_stats = Benchmarks.get_all_stats()

      assert Map.has_key?(all_stats, :benchmark_a)
      assert Map.has_key?(all_stats, :benchmark_b)
    end
  end

  describe "reset/1" do
    test "resets a specific benchmark" do
      Benchmarks.record(:to_reset, %{
        latency_ms: 100,
        input_tokens: 50,
        output_tokens: 100,
        model: "gpt-4o",
        success: true
      })

      Process.sleep(50)

      assert {:ok, _} = Benchmarks.get_stats(:to_reset)

      :ok = Benchmarks.reset(:to_reset)

      assert {:error, :not_found} = Benchmarks.get_stats(:to_reset)
    end
  end

  describe "reset_all/0" do
    test "resets all benchmarks" do
      Benchmarks.record(:reset_a, %{
        latency_ms: 100,
        input_tokens: 50,
        output_tokens: 100,
        model: "gpt-4o",
        success: true
      })

      Benchmarks.record(:reset_b, %{
        latency_ms: 200,
        input_tokens: 50,
        output_tokens: 100,
        model: "gpt-4o",
        success: true
      })

      Process.sleep(50)

      :ok = Benchmarks.reset_all()

      assert Benchmarks.get_all_stats() == %{}
    end
  end

  describe "compare_models/1" do
    test "returns model comparison stats" do
      for model <- ["gpt-4o", "gpt-4o-mini"] do
        for i <- 1..5 do
          latency = if model == "gpt-4o", do: 200 + i * 10, else: 100 + i * 5

          measurement = %{
            latency_ms: latency,
            input_tokens: 100,
            output_tokens: 200,
            model: model,
            success: true
          }

          Benchmarks.record(:model_compare, measurement)
        end
      end

      Process.sleep(50)

      assert {:ok, comparison} = Benchmarks.compare_models(:model_compare)

      assert Map.has_key?(comparison, "gpt-4o")
      assert Map.has_key?(comparison, "gpt-4o-mini")

      # gpt-4o should have higher average latency
      assert comparison["gpt-4o"].avg_latency_ms > comparison["gpt-4o-mini"].avg_latency_ms
    end
  end

  describe "success rate tracking" do
    test "tracks failures correctly" do
      # 7 successes, 3 failures = 70% success rate
      for i <- 1..10 do
        measurement = %{
          latency_ms: 100 + i * 10,
          input_tokens: 100,
          output_tokens: 200,
          model: "gpt-4o",
          success: i <= 7
        }

        Benchmarks.record(:success_rate, measurement)
      end

      Process.sleep(50)

      assert {:ok, stats} = Benchmarks.get_stats(:success_rate)

      assert stats.count == 10
      assert stats.success_rate == 70.0
    end
  end

  describe "cost tracking" do
    test "calculates cost statistics" do
      for i <- 1..5 do
        measurement = %{
          latency_ms: 100,
          input_tokens: 1000,
          output_tokens: 500,
          model: "gpt-4o",
          success: true,
          cost: 0.01 * i
        }

        Benchmarks.record(:cost_tracking, measurement)
      end

      Process.sleep(50)

      assert {:ok, stats} = Benchmarks.get_stats(:cost_tracking)

      # Total cost should be 0.01 + 0.02 + 0.03 + 0.04 + 0.05 = 0.15
      assert stats.cost.total_cost_usd == 0.15
      assert stats.cost.average_cost_per_request == 0.03
    end
  end
end
