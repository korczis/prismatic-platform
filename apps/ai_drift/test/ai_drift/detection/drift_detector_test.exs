defmodule AiDrift.Detection.DriftDetectorAlgorithmsTest do
  @moduledoc """
  Tests for drift detection algorithms defined in drift_detector.ex.
  These modules are pure functions and can be tested without GenServer.
  """
  use ExUnit.Case, async: true

  alias AiDrift.Detection.{Algorithms, BaselineManager, WindowManager}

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

    test "p_value complements score" do
      result = Algorithms.kolmogorov_smirnov(%{}, %{})
      assert_in_delta result.p_value, 1.0 - result.score, 0.001
    end

    test "drift threshold is at 0.05" do
      result = Algorithms.kolmogorov_smirnov(%{}, %{})
      assert result.drift == (result.score > 0.05)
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

    test "score is non-negative" do
      for _ <- 1..20 do
        result = Algorithms.population_stability_index(%{}, %{})
        assert result.score >= 0.0
      end
    end

    test "severity classification is correct" do
      result = Algorithms.population_stability_index(%{}, %{})

      case result.severity do
        :negligible -> assert result.score < 0.1
        :moderate -> assert result.score >= 0.1 and result.score < 0.25
        :significant -> assert result.score >= 0.25
      end
    end

    test "drift threshold is at 0.25" do
      result = Algorithms.population_stability_index(%{}, %{})
      assert result.drift == (result.score > 0.25)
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

    test "score is non-negative" do
      for _ <- 1..20 do
        result = Algorithms.jensen_shannon_divergence(%{}, %{})
        assert result.score >= 0.0
      end
    end

    test "drift threshold is at 0.1" do
      result = Algorithms.jensen_shannon_divergence(%{}, %{})
      assert result.drift == (result.score > 0.1)
    end

    test "normalized equals score" do
      result = Algorithms.jensen_shannon_divergence(%{}, %{})
      assert result.normalized == result.score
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
