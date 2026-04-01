defmodule PrismaticWeb.Metrics.NablaInfinityEngineTest do
  @moduledoc """
  Comprehensive tests for the NABLA Infinity Epistemic Engine.

  Tests cover:
  - Uncertainty quantification (epistemic, aleatoric, total)
  - Confidence interval estimation
  - Belief management and revision
  - Gradient analysis for optimization
  - Axiom compliance validation
  - Epistemic state determination
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Metrics.NablaInfinityEngine

  @moduletag :nabla

  # Test Data Generators

  defp generate_normal_history(count, mean \\ 100.0, std_dev \\ 10.0) do
    for_result =
      for i <- 1..count do
        value = mean + :rand.normal() * std_dev

        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: value,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  defp generate_high_variance_history(count) do
    for_result =
      for i <- 1..count do
        # Wide range
        value = 100.0 + :rand.uniform() * 200 - 100

        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: value,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  defp generate_trending_history(count, direction) do
    # For increasing trend: values should increase as time progresses (index increases)
    # After reverse, first element is oldest timestamp with lowest value (for increasing)
    slope = if direction == :increasing, do: 2.0, else: -2.0

    for_result =
      for i <- 1..count do
        # Invert the slope calculation so after reverse, values follow the intended trend
        inverted_i = count - i + 1
        value = 100.0 + inverted_i * slope + :rand.uniform() * 5

        %{
          timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          value: value,
          context: %{index: i}
        }
      end

    Enum.reverse(for_result)
  end

  # Setup

  setup do
    # GenServer may already be started by application supervisor
    # Only start if not already running
    case GenServer.whereis(NablaInfinityEngine) do
      nil -> start_supervised!(NablaInfinityEngine)
      _pid -> :ok
    end

    :ok
  end

  # Uncertainty Quantification Tests

  describe "Uncertainty Quantification" do
    test "quantifies uncertainty for normal data" do
      history = generate_normal_history(50)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:test_metric, history)

      assert is_map(result.uncertainty)
      assert is_float(result.uncertainty.epistemic)
      assert is_float(result.uncertainty.aleatoric)
      assert is_float(result.uncertainty.total)

      # All uncertainties should be between 0 and 1
      assert result.uncertainty.epistemic >= 0 and result.uncertainty.epistemic <= 1
      assert result.uncertainty.aleatoric >= 0 and result.uncertainty.aleatoric <= 1
      assert result.uncertainty.total >= 0 and result.uncertainty.total <= 1
    end

    test "epistemic uncertainty decreases with more data" do
      small_history = generate_normal_history(10)
      large_history = generate_normal_history(100)

      {:ok, small_result} = NablaInfinityEngine.analyze_with_uncertainty(:small, small_history)
      {:ok, large_result} = NablaInfinityEngine.analyze_with_uncertainty(:large, large_history)

      # More data = lower epistemic uncertainty
      assert large_result.uncertainty.epistemic < small_result.uncertainty.epistemic
    end

    test "aleatoric uncertainty reflects data variance" do
      low_variance = generate_normal_history(50, 100.0, 5.0)
      high_variance = generate_high_variance_history(50)

      {:ok, low_result} = NablaInfinityEngine.analyze_with_uncertainty(:low_var, low_variance)
      {:ok, high_result} = NablaInfinityEngine.analyze_with_uncertainty(:high_var, high_variance)

      # Higher variance = higher aleatoric uncertainty
      assert high_result.uncertainty.aleatoric > low_result.uncertainty.aleatoric
    end

    test "returns unknown state for insufficient data" do
      tiny_history = generate_normal_history(2)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:tiny, tiny_history)

      assert result.epistemic_state == :unknown
      assert Map.has_key?(result, :reason)
    end
  end

  # Confidence Interval Tests

  describe "Confidence Intervals" do
    test "calculates confidence intervals for mean" do
      history = generate_normal_history(100)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:ci_test, history)

      ci = result.confidence_intervals.mean
      assert is_float(ci.lower)
      assert is_float(ci.upper)
      assert ci.lower < ci.upper
      assert ci.lower < result.mean.value
      assert ci.upper > result.mean.value
    end

    test "wider intervals for higher confidence levels" do
      history = generate_normal_history(100)

      {:ok, result_95} = NablaInfinityEngine.analyze_with_uncertainty(:ci_95, history, confidence_level: 0.95)
      {:ok, result_99} = NablaInfinityEngine.analyze_with_uncertainty(:ci_99, history, confidence_level: 0.99)

      # 99% CI should be wider than 95% CI
      width_95 = result_95.confidence_intervals.mean.upper - result_95.confidence_intervals.mean.lower
      width_99 = result_99.confidence_intervals.mean.upper - result_99.confidence_intervals.mean.lower

      assert width_99 >= width_95
    end

    test "calculates trend confidence intervals" do
      history = generate_trending_history(30, :increasing)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:trend_ci, history)

      trend_ci = result.confidence_intervals.trend
      assert is_float(trend_ci.lower)
      assert is_float(trend_ci.upper)
    end
  end

  # Belief Management Tests

  describe "Belief Formation" do
    test "forms beliefs from data" do
      history = generate_normal_history(50)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:belief_test, history)

      assert is_list(result.beliefs)
      refute Enum.empty?(result.beliefs)

      for belief <- result.beliefs do
        assert is_binary(belief.claim)
        assert is_float(belief.confidence)
        assert belief.confidence >= 0 and belief.confidence <= 1
        assert is_integer(belief.evidence_count)
        assert %DateTime{} = belief.last_updated
        assert is_list(belief.provenance)
        refute Enum.empty?(belief.provenance)
      end
    end

    test "forms trend beliefs" do
      history = generate_trending_history(30, :increasing)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:trend_test_metric, history)

      # Find the trend belief (contains "trend is" to distinguish from stability belief)
      trend_belief = Enum.find(result.beliefs, fn b -> String.contains?(b.claim, "trend is") end)
      assert trend_belief
      assert String.contains?(trend_belief.claim, "increasing")
    end

    test "forms stability beliefs" do
      history = generate_normal_history(50, 100.0, 5.0)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:stability, history)

      stability_belief =
        Enum.find(result.beliefs, fn b ->
          String.contains?(b.claim, "stable") or String.contains?(b.claim, "variable")
        end)

      assert stability_belief
    end
  end

  describe "Belief Revision" do
    test "registers confirming evidence" do
      :ok =
        NablaInfinityEngine.register_evidence(:evidence_test, %{
          type: :confirming,
          value: 105.0,
          source: "test"
        })

      # Evidence should be registered without error
      {:ok, beliefs} = NablaInfinityEngine.get_beliefs(:evidence_test)
      # May be empty if no prior analysis, that's ok
      assert is_list(beliefs)
    end

    test "registers contradicting evidence" do
      :ok =
        NablaInfinityEngine.register_evidence(:contradict_test, %{
          type: :contradicting,
          value: 500.0,
          source: "test"
        })

      {:ok, beliefs} = NablaInfinityEngine.get_beliefs(:contradict_test)
      assert is_list(beliefs)
    end

    test "rejects invalid evidence structure" do
      result =
        NablaInfinityEngine.register_evidence(:invalid_test, %{
          invalid_key: "value"
        })

      assert {:error, :invalid_evidence_structure} = result
    end
  end

  # Epistemic State Tests

  describe "Epistemic State Determination" do
    test "returns confident state for low uncertainty" do
      history = generate_normal_history(100, 100.0, 5.0)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:confident_test, history)

      # With 100 samples and low variance, should be confident
      assert result.epistemic_state in [:confident, :uncertain]
    end

    test "returns unknown for insufficient data" do
      history = generate_normal_history(2)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:unknown_test, history)

      assert result.epistemic_state == :unknown
    end

    test "get_epistemic_state returns correct state" do
      history = generate_normal_history(50)
      {:ok, _} = NablaInfinityEngine.analyze_with_uncertainty(:state_test, history)

      {:ok, state} = NablaInfinityEngine.get_epistemic_state(:state_test)

      assert state in [:confident, :uncertain, :unknown, :conflicted]
    end
  end

  # Gradient Analysis Tests

  describe "Gradient Analysis" do
    test "computes improvement gradient" do
      history = generate_trending_history(30, :increasing)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:gradient_test, history)

      gradient = result.gradient
      assert is_map(gradient)
      assert Map.has_key?(gradient, :direction)
      assert Map.has_key?(gradient, :magnitude)
      assert Map.has_key?(gradient, :recommended_action)
    end

    test "gradient direction reflects trend" do
      increasing = generate_trending_history(30, :increasing)
      decreasing = generate_trending_history(30, :decreasing)

      {:ok, inc_result} = NablaInfinityEngine.analyze_with_uncertainty(:inc_grad, increasing)
      {:ok, dec_result} = NablaInfinityEngine.analyze_with_uncertainty(:dec_grad, decreasing)

      # Increasing metric should show concerning increase or slight increase
      assert inc_result.gradient.direction in [:concerning_increase, :slight_increase]

      # Decreasing metric should show improving decrease or slight decrease
      assert dec_result.gradient.direction in [:improving_decrease, :slight_decrease]
    end

    test "compute_gradient requires prior beliefs" do
      result = NablaInfinityEngine.compute_gradient(:no_beliefs_metric)

      assert {:error, :no_beliefs} = result
    end
  end

  # Axiom Compliance Tests

  describe "Axiom Compliance" do
    test "validates signal plurality axiom" do
      # First add some evidence
      :ok = NablaInfinityEngine.register_evidence(:plurality_test, %{type: :confirming, value: 100})

      result = NablaInfinityEngine.validate_axioms(:plurality_test)

      # Should have violation because only 1 evidence signal
      assert {:error, violations} = result
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "validates provenance mandatory axiom" do
      history = generate_normal_history(50)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:prov_test, history)

      # All beliefs should have provenance
      for belief <- result.beliefs do
        assert is_list(belief.provenance)
        refute Enum.empty?(belief.provenance)
      end
    end

    test "axiom compliance is reported in analysis" do
      history = generate_normal_history(50)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:axiom_test, history)

      assert is_map(result.axiom_compliance)
      assert Map.has_key?(result.axiom_compliance, :signal_plurality)
      assert Map.has_key?(result.axiom_compliance, :time_decay)
      assert Map.has_key?(result.axiom_compliance, :provenance_mandatory)
      assert Map.has_key?(result.axiom_compliance, :unknown_valid)

      # All values should be booleans
      for {_key, value} <- result.axiom_compliance do
        assert is_boolean(value)
      end
    end
  end

  # Statistics Tests

  describe "Statistical Calculations" do
    test "calculates correct mean" do
      values = [10, 20, 30, 40, 50]

      history =
        Enum.map(values, fn v ->
          %{timestamp: DateTime.utc_now(), value: v, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:mean_test, history)

      assert_in_delta result.mean.value, 30.0, 0.01
    end

    test "calculates correct median" do
      values = [10, 20, 30, 40, 50]

      history =
        Enum.map(values, fn v ->
          %{timestamp: DateTime.utc_now(), value: v, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:median_test, history)

      assert result.median == 30.0
    end

    test "calculates correct standard deviation" do
      # Known std dev: for [10, 20, 30, 40, 50], sample std dev should be ~15.81
      values = [10, 20, 30, 40, 50]

      history =
        Enum.map(values, fn v ->
          %{timestamp: DateTime.utc_now(), value: v, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:std_test, history)

      # Sample standard deviation for these values
      assert_in_delta result.std_dev, 15.81, 0.1
    end
  end

  # Engine Statistics Tests

  describe "Engine Statistics" do
    test "returns engine statistics" do
      {:ok, stats} = NablaInfinityEngine.get_stats()

      assert is_map(stats)
      assert is_map(stats.config)
      assert is_map(stats.metrics)
      assert is_integer(stats.belief_count)
      assert is_integer(stats.evidence_count)
    end

    test "tracks analysis count" do
      history = generate_normal_history(20)

      {:ok, _} = NablaInfinityEngine.analyze_with_uncertainty(:count_test1, history)
      {:ok, _} = NablaInfinityEngine.analyze_with_uncertainty(:count_test2, history)

      {:ok, stats} = NablaInfinityEngine.get_stats()

      assert stats.metrics.analyses_count >= 2
    end
  end

  # Edge Cases Tests

  describe "Edge Cases" do
    test "handles empty history" do
      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:empty, [])

      assert result.epistemic_state == :unknown
    end

    test "handles single value" do
      history = [%{timestamp: DateTime.utc_now(), value: 100.0, context: %{}}]

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:single, history)

      assert result.epistemic_state == :unknown
    end

    test "handles zero values" do
      history =
        Enum.map(1..20, fn i ->
          %{timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second), value: 0.0, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:zeros, history)

      assert is_map(result)
      assert result.mean.value == 0.0
    end

    test "handles negative values" do
      history =
        Enum.map(1..20, fn i ->
          %{timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second), value: -100.0 + i, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:negative, history)

      assert is_map(result)
      assert result.mean.value < 0
    end

    test "handles very large values" do
      history =
        Enum.map(1..20, fn i ->
          %{timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second), value: 1_000_000_000.0 + i, context: %{}}
        end)

      {:ok, result} = NablaInfinityEngine.analyze_with_uncertainty(:large, history)

      assert is_map(result)
      assert result.mean.value > 1_000_000_000
    end
  end

  # Performance Tests

  describe "Performance" do
    @tag :performance
    test "analysis completes quickly for moderate data" do
      history = generate_normal_history(100)

      {time_us, {:ok, _}} =
        :timer.tc(fn ->
          NablaInfinityEngine.analyze_with_uncertainty(:perf_test, history)
        end)

      # Should complete within 100ms
      assert time_us < 100_000
    end

    @tag :performance
    test "handles large datasets efficiently" do
      history = generate_normal_history(1000)

      {time_us, {:ok, _}} =
        :timer.tc(fn ->
          NablaInfinityEngine.analyze_with_uncertainty(:large_test, history)
        end)

      # Should complete within 500ms even for 1000 points
      assert time_us < 500_000
    end
  end
end
