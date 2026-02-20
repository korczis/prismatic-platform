defmodule AppAiDrift.Detection.DriftDetectorAlgorithmsTest do
  @moduledoc """
  Tests for drift detection algorithms defined in drift_detector.ex.
  These modules are pure functions and can be tested without GenServer.
  """
  use ExUnit.Case, async: true

  alias AppAiDrift.Detection.{Algorithms, BaselineManager, WindowManager}
  alias AppAiDrift.Statistics.Histogram

  describe "Algorithms.kolmogorov_smirnov/2" do
    test "returns map with score, drift, and p_value" do
      result = Algorithms.kolmogorov_smirnov(%{values: [1, 2, 3]}, %{values: [1, 2, 3]})

      assert is_map(result)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :drift)
      assert Map.has_key?(result, :p_value)
    end

    test "score is between 0 and 1" do
      for _ <- 1..20 do
        result = Algorithms.kolmogorov_smirnov(%{}, %{})
        assert result.score >= 0.0
        assert result.score <= 1.0
      end
    end
  end

  describe "Algorithms.population_stability_index/2" do
    test "returns map with score, drift, and severity" do
      result = Algorithms.population_stability_index(%{}, %{})

      assert is_map(result)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :drift)
      assert Map.has_key?(result, :severity)
    end

    test "returns non-zero PSI for different distributions" do
      baseline = %{
        distribution: %{
          "values" => Enum.to_list(1..100) |> Enum.map(&(&1 / 100.0))
        }
      }

      # Shifted distribution
      current = %{
        distribution: %{
          "values" => Enum.to_list(50..150) |> Enum.map(&(&1 / 100.0))
        }
      }

      result = Algorithms.population_stability_index(current, baseline)
      assert result.score > 0.0
    end

    test "severity classification is correct" do
      result = Algorithms.population_stability_index(%{}, %{})

      case result.severity do
        :negligible -> assert result.score < 0.1
        :moderate -> assert result.score >= 0.1 and result.score < 0.25
        :significant -> assert result.score >= 0.25
      end
    end
  end

  describe "Algorithms.jensen_shannon_divergence/2" do
    test "returns map with score, drift, and normalized" do
      result = Algorithms.jensen_shannon_divergence(%{}, %{})

      assert is_map(result)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :drift)
      assert Map.has_key?(result, :normalized)
    end

    test "returns non-zero JSD for different distributions" do
      baseline = %{
        distribution: %{
          "values" => Enum.to_list(1..100) |> Enum.map(&(&1 / 100.0))
        }
      }

      current = %{
        distribution: %{
          "values" => Enum.to_list(50..150) |> Enum.map(&(&1 / 100.0))
        }
      }

      result = Algorithms.jensen_shannon_divergence(current, baseline)
      assert result.score > 0.0
    end

    test "score is non-negative" do
      for _ <- 1..20 do
        result = Algorithms.jensen_shannon_divergence(%{}, %{})
        assert result.score >= 0.0
      end
    end
  end

  describe "Histogram.calculate_psi/2" do
    test "PSI is zero for identical distributions" do
      props = [0.1, 0.2, 0.3, 0.2, 0.2]
      psi = Histogram.calculate_psi(props, props)
      assert_in_delta psi, 0.0, 0.001
    end

    test "PSI is positive for different distributions" do
      baseline_props = [0.1, 0.2, 0.3, 0.2, 0.2]
      current_props = [0.3, 0.1, 0.1, 0.3, 0.2]
      psi = Histogram.calculate_psi(baseline_props, current_props)
      assert psi > 0.0
    end
  end

  describe "Histogram.calculate_js_divergence/2" do
    test "JSD is zero for identical distributions" do
      props = [0.2, 0.2, 0.2, 0.2, 0.2]
      jsd = Histogram.calculate_js_divergence(props, props)
      assert_in_delta jsd, 0.0, 0.001
    end

    test "JSD is positive for different distributions" do
      baseline_props = [0.5, 0.3, 0.1, 0.05, 0.05]
      current_props = [0.05, 0.05, 0.1, 0.3, 0.5]
      jsd = Histogram.calculate_js_divergence(baseline_props, current_props)
      assert jsd > 0.0
    end

    test "JSD is bounded by ln(2)" do
      baseline_props = [1.0, 0.0001, 0.0001]
      current_props = [0.0001, 0.0001, 1.0]
      jsd = Histogram.calculate_js_divergence(baseline_props, current_props)
      assert jsd <= :math.log(2) + 0.01
    end
  end

  describe "Histogram.build_aligned_quantile_bins/3" do
    test "returns proportions for both distributions" do
      baseline = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      current = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))

      {bp, cp} = Histogram.build_aligned_quantile_bins(baseline, current)
      assert length(bp) > 0
      assert length(cp) > 0
      assert length(bp) == length(cp)
    end

    test "proportions sum to approximately 1" do
      baseline = Enum.to_list(1..100) |> Enum.map(&(&1 * 1.0))
      current = Enum.to_list(50..150) |> Enum.map(&(&1 * 1.0))

      {bp, cp} = Histogram.build_aligned_quantile_bins(baseline, current)
      assert_in_delta Enum.sum(bp), 1.0, 0.01
      assert_in_delta Enum.sum(cp), 1.0, 0.01
    end
  end

  describe "BaselineManager.compute_baseline/1" do
    test "returns ok tuple with baseline map" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]

      assert {:ok, baseline} = BaselineManager.compute_baseline(data)
      assert is_map(baseline)
    end

    test "baseline has required fields" do
      {:ok, baseline} = BaselineManager.compute_baseline([1.0, 2.0, 3.0])

      assert Map.has_key?(baseline, :mean)
      assert Map.has_key?(baseline, :std)
      assert Map.has_key?(baseline, :distribution)
      assert Map.has_key?(baseline, :computed_at)
      assert Map.has_key?(baseline, :sample_size)
    end

    test "baseline distribution is multivariate" do
      events = [
        %{confidence: 0.9, payload: %{"features" => %{"value" => 1.0}}},
        %{confidence: 0.8, payload: %{"features" => %{"value" => 2.0}}},
        %{confidence: 0.7, payload: %{"features" => %{"value" => 3.0}}}
      ]

      {:ok, baseline} = BaselineManager.compute_baseline(events)

      assert baseline.distribution["type"] == "multivariate"
      assert is_map(baseline.distribution["features"])
    end

    test "baseline stores per-feature distributions" do
      events = [
        %{confidence: 0.9, payload: %{"features" => %{"value" => 1.0}}},
        %{confidence: 0.8, payload: %{"features" => %{"value" => 2.0}}},
        %{confidence: 0.7, payload: %{"features" => %{"value" => 3.0}}}
      ]

      {:ok, baseline} = BaselineManager.compute_baseline(events)

      features = baseline.distribution["features"]
      assert Map.has_key?(features, "value")
      assert Map.has_key?(features, "confidence")
      assert features["value"] == [1.0, 2.0, 3.0]
      assert features["confidence"] == [0.7, 0.8, 0.9]
    end

    test "records sample size correctly" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]

      {:ok, baseline} = BaselineManager.compute_baseline(data)

      assert baseline.sample_size == 5
    end

    test "records timestamp" do
      {:ok, baseline} = BaselineManager.compute_baseline([1.0])

      assert %DateTime{} = baseline.computed_at
    end

    test "handles empty data" do
      {:ok, baseline} = BaselineManager.compute_baseline([])

      assert baseline.sample_size == 0
    end
  end

  describe "WindowManager.new/0" do
    test "returns empty map" do
      assert WindowManager.new() == %{}
    end
  end
end
