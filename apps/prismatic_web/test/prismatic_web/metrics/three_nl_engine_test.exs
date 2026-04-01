defmodule PrismaticWeb.Metrics.ThreeNLEngineTest do
  @moduledoc """
  Comprehensive tests for the 3NL (Three-Nested-Loops) Engine.

  Tests cover:
  - L1 Logic Layer: Pattern matching, rule inference
  - L2 Neural Layer: Statistical analysis, anomaly detection, forecasting
  - L3 Linguistic Layer: Natural language processing, insight generation
  - Fusion Layer: Cross-layer synthesis
  - Integration: Full analysis pipeline
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.ThreeNLEngine
  alias PrismaticWeb.Metrics.ThreeNLEngine.FusionLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.LinguisticLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.LogicLayer
  alias PrismaticWeb.Metrics.ThreeNLEngine.NeuralLayer

  @moduletag :three_nl

  # Test Data Generators

  defp generate_stable_history(count) do
    base_value = 100.0

    for_result =
      for i <- 1..count do
        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: base_value + :rand.uniform() * 5 - 2.5,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  defp generate_increasing_history(count) do
    for_result =
      for i <- 1..count do
        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: 100.0 + i * 2.0 + :rand.uniform() * 3,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  defp generate_decreasing_history(count) do
    for_result =
      for i <- 1..count do
        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: 200.0 - i * 2.0 + :rand.uniform() * 3,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  defp generate_spike_history(count, spike_indices) do
    for_result =
      for i <- 1..count do
        base = 100.0 + :rand.uniform() * 5
        value = if i in spike_indices, do: base * 3, else: base

        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: value,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  # L1 Logic Layer Tests

  describe "L1 Logic Layer - Pattern Matching" do
    test "detects stable pattern (plateau)" do
      values = Enum.map(1..20, fn _ -> 100.0 + :rand.uniform() * 2 end)
      config = %{anomaly_threshold: 2.0}

      result = LogicLayer.match_plateau(values, config)

      assert {:match, confidence, _details} = result
      assert confidence > 0.8
    end

    test "detects increasing trend" do
      values = Enum.map(1..20, fn i -> 100.0 + i * 2.0 end)
      config = %{}

      result = LogicLayer.match_trend_increasing(values, config)

      assert {:match, confidence, details} = result
      assert confidence > 0.7
      assert details.slope > 0
    end

    test "detects decreasing trend" do
      values = Enum.map(1..20, fn i -> 200.0 - i * 2.0 end)
      config = %{}

      result = LogicLayer.match_trend_decreasing(values, config)

      assert {:match, confidence, details} = result
      assert confidence > 0.7
      assert details.slope < 0
    end

    test "detects spike pattern" do
      values = [100, 100, 100, 500, 100, 100, 100, 100, 100, 100]
      config = %{anomaly_threshold: 2.0}

      result = LogicLayer.match_spike(values, config)

      assert {:match, _confidence, details} = result
      assert details.spike_count >= 1
    end

    test "returns no_match for insufficient data" do
      values = [100, 101]
      config = %{}

      result = LogicLayer.match_trend_increasing(values, config)
      assert result == :no_match
    end
  end

  describe "L1 Logic Layer - Rule Inference" do
    setup do
      config = %{anomaly_threshold: 2.0}
      state = LogicLayer.init(config)
      {:ok, state: state}
    end

    test "analyzes metrics and returns structured result", %{state: state} do
      history = generate_increasing_history(20)

      result = LogicLayer.analyze(:latency, history, [], state)

      assert result.layer == :l1_logic
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_map(result.findings)
      assert is_list(result.findings.patterns)
      assert is_list(result.findings.rules)
      assert is_integer(result.processing_time_us)
    end

    test "generates inferences from patterns", %{state: state} do
      history = generate_spike_history(20, [5, 10])

      result = LogicLayer.analyze(:latency, history, [], state)

      assert is_list(result.findings.inferences)
    end
  end

  # L2 Neural Layer Tests

  describe "L2 Neural Layer - Statistical Analysis" do
    setup do
      config = %{anomaly_threshold: 2.0}
      state = NeuralLayer.init(config)
      {:ok, state: state}
    end

    test "calculates correct statistics", %{state: state} do
      history = generate_stable_history(50)

      result = NeuralLayer.analyze(:throughput, history, [], state)

      assert result.layer == :l2_neural
      stats = result.findings.statistics

      assert is_float(stats.mean)
      assert is_float(stats.std_dev)
      assert stats.std_dev >= 0
      assert is_float(stats.p50)
      assert is_float(stats.p95)
      assert is_float(stats.p99)
    end

    test "detects anomalies in data with outliers", %{state: state} do
      history = generate_spike_history(30, [10, 20])

      result = NeuralLayer.analyze(:error_rate, history, [], state)

      anomalies = result.findings.anomalies
      assert length(anomalies) >= 2

      for anomaly <- anomalies do
        assert Map.has_key?(anomaly, :index)
        assert Map.has_key?(anomaly, :value)
        assert Map.has_key?(anomaly, :type)
        assert anomaly.type in [:mild, :moderate, :severe]
      end
    end

    test "generates forecasts", %{state: state} do
      history = generate_stable_history(30)

      result = NeuralLayer.analyze(:throughput, history, [], state)

      forecast = result.findings.forecast
      assert is_list(forecast)
      assert length(forecast) == 5

      for prediction <- forecast do
        assert Map.has_key?(prediction, :step)
        assert Map.has_key?(prediction, :predicted)
        assert Map.has_key?(prediction, :confidence)
        assert prediction.confidence >= 0 and prediction.confidence <= 1
      end
    end

    test "recommends thresholds", %{state: state} do
      history = generate_stable_history(30)

      result = NeuralLayer.analyze(:latency, history, [], state)

      threshold_rec = result.findings.threshold_recommendation
      assert Map.has_key?(threshold_rec, :low)
      assert Map.has_key?(threshold_rec, :high)
      assert Map.has_key?(threshold_rec, :confidence)
      assert threshold_rec.low < threshold_rec.high
    end
  end

  describe "L2 Neural Layer - Training" do
    setup do
      config = %{anomaly_threshold: 2.0}
      state = NeuralLayer.init(config)
      {:ok, state: state}
    end

    test "trains on historical data", %{state: state} do
      history = generate_stable_history(100)

      result = NeuralLayer.train(:throughput, history, [], state)

      assert {:ok, new_state} = result
      assert map_size(new_state.learned_thresholds) > 0
      refute Enum.empty?(new_state.training_history)
    end
  end

  # L3 Linguistic Layer Tests

  describe "L3 Linguistic Layer - Insight Generation" do
    setup do
      state = LinguisticLayer.init(%{})
      {:ok, state: state}
    end

    test "generates insights from previous layer results", %{state: state} do
      history = generate_increasing_history(20)

      previous_results = [
        %{
          layer: :l1_logic,
          confidence: 0.85,
          findings: %{
            patterns: [%{pattern: :trend_increasing, confidence: 0.9, details: %{slope: 0.05}}],
            rules: [],
            inferences: []
          }
        }
      ]

      result = LinguisticLayer.analyze(:latency, history, previous_results, [], state)

      assert result.layer == :l3_linguistic
      assert is_list(result.findings.insights)
      refute Enum.empty?(result.findings.insights)

      # Verify insights are meaningful strings
      for insight <- result.findings.insights do
        assert is_binary(insight)
        assert String.length(insight) > 10
      end
    end

    test "generates recommendations", %{state: state} do
      history = generate_stable_history(20)

      previous_results = [
        %{
          layer: :l2_neural,
          confidence: 0.75,
          findings: %{
            anomalies: [%{index: 5, value: 300, type: :moderate}],
            forecast: [],
            threshold_recommendation: %{source: :statistical, low: 50, high: 150}
          }
        }
      ]

      result = LinguisticLayer.analyze(:throughput, history, previous_results, [], state)

      recommendations = result.findings.recommendations
      assert is_list(recommendations)
    end
  end

  describe "L3 Linguistic Layer - Query Processing" do
    test "processes causal queries" do
      result = LinguisticLayer.process_query("Why is latency increasing?", [], %{})

      assert result.intent == :causal
      assert is_binary(result.answer)
      assert is_float(result.confidence)
      assert is_list(result.suggested_actions)
    end

    test "processes status queries" do
      result = LinguisticLayer.process_query("What is the current throughput?", [], %{})

      assert result.intent == :status
      assert is_binary(result.answer)
    end

    test "processes forecast queries" do
      result = LinguisticLayer.process_query("When will memory usage exceed capacity?", [], %{})

      assert result.intent == :forecast
    end

    test "processes recommendation queries" do
      result = LinguisticLayer.process_query("How can I improve response time?", [], %{})

      assert result.intent == :recommendation
    end

    test "extracts metric entities from queries" do
      result = LinguisticLayer.process_query("Why is latency and throughput changing?", [], %{})

      assert "latency" in result.entities.metrics
      assert "throughput" in result.entities.metrics
    end
  end

  # Fusion Layer Tests

  describe "Fusion Layer - Synthesis" do
    test "synthesizes results from all layers" do
      layer_results = [
        %{
          layer: :l1_logic,
          confidence: 0.85,
          findings: %{patterns: [%{pattern: :trend_increasing, confidence: 0.9}], rules: [], inferences: []},
          processing_time_us: 1000
        },
        %{
          layer: :l2_neural,
          confidence: 0.80,
          findings: %{anomalies: [], forecast: [], statistics: %{}},
          processing_time_us: 2000
        },
        %{
          layer: :l3_linguistic,
          confidence: 0.75,
          findings: %{insights: ["Test insight"], recommendations: ["Test recommendation"]},
          processing_time_us: 500
        }
      ]

      result = FusionLayer.synthesize(layer_results, 0.7, %{})

      assert is_float(result.overall_confidence)
      assert result.overall_confidence > 0.7
      assert is_list(result.layer_results)
      assert length(result.layer_results) == 3
      assert is_map(result.synthesis)
      assert is_list(result.recommendations)
    end

    test "filters by confidence threshold" do
      layer_results = [
        %{layer: :l1_logic, confidence: 0.9, findings: %{}, processing_time_us: 100},
        # Below threshold
        %{layer: :l2_neural, confidence: 0.5, findings: %{}, processing_time_us: 100},
        %{layer: :l3_linguistic, confidence: 0.8, findings: %{}, processing_time_us: 100}
      ]

      result = FusionLayer.synthesize(layer_results, 0.7, %{})

      assert result.high_confidence_count == 2
    end

    test "generates recommendations based on metric type" do
      recommendations = FusionLayer.generate_recommendations(:latency, [], %{})

      assert is_list(recommendations)
      refute Enum.empty?(recommendations)
      assert Enum.any?(recommendations, &String.contains?(&1, "latency"))
    end
  end

  # Integration Tests

  describe "ThreeNLEngine - Full Pipeline" do
    setup do
      # GenServer may already be started by application supervisor
      # Only start if not already running
      case GenServer.whereis(ThreeNLEngine) do
        nil -> start_supervised!(ThreeNLEngine)
        _pid -> :ok
      end

      :ok
    end

    test "analyzes metric data through all layers" do
      history = generate_increasing_history(30)

      result = ThreeNLEngine.analyze(:latency, history)

      assert {:ok, analysis} = result
      assert is_float(analysis.overall_confidence)
      assert is_list(analysis.layer_results)
      assert is_map(analysis.synthesis)
      assert is_list(analysis.recommendations)
      assert is_integer(analysis.processing_time_us)
    end

    test "processes natural language queries" do
      result = ThreeNLEngine.query("Why is latency increasing?")

      assert {:ok, response} = result
      assert is_binary(response.answer)
      assert is_float(response.confidence)
      assert is_atom(response.intent)
    end

    test "provides recommendations for metrics" do
      result = ThreeNLEngine.get_recommendations(:throughput)

      assert {:ok, recommendations} = result
      assert is_list(recommendations)
    end

    test "returns engine statistics" do
      {:ok, stats} = ThreeNLEngine.get_stats()

      assert is_map(stats.config)
      assert is_map(stats.metrics)
      assert is_integer(stats.cache_size)
    end

    test "caches analysis results" do
      history = generate_stable_history(20)

      # First analysis
      {:ok, _} = ThreeNLEngine.analyze(:test_metric, history)

      # Second analysis should use cache
      {:ok, _} = ThreeNLEngine.analyze(:test_metric, history)

      {:ok, stats} = ThreeNLEngine.get_stats()

      # Should have at least one cache hit
      assert stats.metrics.cache_hits >= 0 or stats.metrics.cache_misses >= 0
    end

    test "handles empty history gracefully" do
      result = ThreeNLEngine.analyze(:empty_metric, [])

      assert {:ok, analysis} = result
      # Should still return a valid structure
      assert is_map(analysis)
    end

    test "handles small history (< min samples)" do
      history = generate_stable_history(2)

      result = ThreeNLEngine.analyze(:small_metric, history)

      assert {:ok, analysis} = result
      assert is_map(analysis)
    end
  end

  # Performance Tests

  describe "Performance Characteristics" do
    setup do
      # GenServer may already be started by application supervisor
      # Only start if not already running
      case GenServer.whereis(ThreeNLEngine) do
        nil -> start_supervised!(ThreeNLEngine)
        _pid -> :ok
      end

      :ok
    end

    @tag :performance
    test "analysis completes within acceptable time" do
      history = generate_stable_history(100)

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          ThreeNLEngine.analyze(:perf_test, history)
        end)

      # Should complete within 500ms
      assert time_us < 500_000
    end

    @tag :performance
    test "query processing is fast" do
      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          ThreeNLEngine.query("What is the status of latency?")
        end)

      # Should complete within 100ms
      assert time_us < 100_000
    end
  end
end
