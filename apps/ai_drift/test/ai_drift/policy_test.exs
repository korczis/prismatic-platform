defmodule AiDrift.PolicyTest do
  use ExUnit.Case, async: true

  alias AiDrift.Policy

  @valid_attrs %{
    version: "1.0.0",
    cost_fp: 10.0,
    cost_fn: 100.0,
    profile: :balanced,
    tests: [:ks, :psi],
    calibration_method: :platt
  }

  describe "new/1" do
    test "creates policy with derived threshold" do
      assert {:ok, policy} = Policy.new(@valid_attrs)
      assert policy.version == "1.0.0"
      assert policy.derived_threshold > 0.0
      assert policy.derived_threshold < 1.0
      assert policy.profile == :balanced
      assert policy.tests == [:ks, :psi]
      assert policy.calibration_method == :platt
      assert %DateTime{} = policy.created_at
    end

    test "balanced profile with equal costs gives 0.5 threshold" do
      attrs = %{@valid_attrs | cost_fp: 50.0, cost_fn: 50.0}
      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.derived_threshold, 0.5, 0.001
    end

    test "conservative profile floors at 0.8" do
      attrs = %{@valid_attrs | profile: :conservative, cost_fp: 1.0, cost_fn: 100.0}
      {:ok, policy} = Policy.new(attrs)
      assert policy.derived_threshold >= 0.8
    end

    test "aggressive profile floors at 0.3" do
      attrs = %{@valid_attrs | profile: :aggressive, cost_fp: 50.0, cost_fn: 50.0}
      {:ok, policy} = Policy.new(attrs)
      assert policy.derived_threshold >= 0.3
    end

    test "conservative profile with high FP cost uses cost-derived threshold" do
      attrs = %{@valid_attrs | profile: :conservative, cost_fp: 100.0, cost_fn: 10.0}
      {:ok, policy} = Policy.new(attrs)
      # cost-derived = 100/(100+10) = 0.909, which is > 0.8 floor
      assert_in_delta policy.derived_threshold, 100.0 / 110.0, 0.001
    end

    test "rejects missing version" do
      assert {:error, _} = Policy.new(Map.delete(@valid_attrs, :version))
    end

    test "rejects invalid profile" do
      assert {:error, _} = Policy.new(%{@valid_attrs | profile: :invalid})
    end

    test "rejects empty tests" do
      assert {:error, _} = Policy.new(%{@valid_attrs | tests: []})
    end

    test "rejects invalid test id" do
      assert {:error, _} = Policy.new(%{@valid_attrs | tests: [:invalid]})
    end

    test "rejects invalid calibration method" do
      assert {:error, _} = Policy.new(%{@valid_attrs | calibration_method: :invalid})
    end

    test "rejects zero costs" do
      assert {:error, _} = Policy.new(%{@valid_attrs | cost_fp: 0.0})
    end
  end

  describe "new/1 with optional config fields" do
    test "uses defaults for uncertainty/monitoring config" do
      {:ok, policy} = Policy.new(@valid_attrs)
      assert policy.confidence_level == 0.95
      assert policy.bootstrap_samples == 200
      assert policy.stability_scale == 0.1
      assert policy.recalibration_psi_threshold == 0.1
      assert policy.min_batch_for_gates == 50
    end

    test "accepts custom confidence_level" do
      attrs = Map.put(@valid_attrs, :confidence_level, 0.99)
      {:ok, policy} = Policy.new(attrs)
      assert policy.confidence_level == 0.99
    end

    test "accepts custom bootstrap_samples" do
      attrs = Map.put(@valid_attrs, :bootstrap_samples, 500)
      {:ok, policy} = Policy.new(attrs)
      assert policy.bootstrap_samples == 500
    end

    test "accepts custom stability_scale" do
      attrs = Map.put(@valid_attrs, :stability_scale, 0.05)
      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.stability_scale, 0.05, 0.001
    end

    test "falls back to default on invalid confidence_level" do
      attrs = Map.put(@valid_attrs, :confidence_level, 2.0)
      {:ok, policy} = Policy.new(attrs)
      assert policy.confidence_level == 0.95
    end

    test "falls back to default on invalid bootstrap_samples" do
      attrs = Map.put(@valid_attrs, :bootstrap_samples, -1)
      {:ok, policy} = Policy.new(attrs)
      assert policy.bootstrap_samples == 200
    end
  end

  describe "new/1 with P1 calibration/stability fields" do
    test "uses defaults for all P1 fields" do
      {:ok, policy} = Policy.new(@valid_attrs)
      assert policy.calibration_histogram_bins == 10
      assert policy.logit_clamp_min == -500.0
      assert policy.logit_clamp_max == 500.0
      assert policy.threshold_stability_tolerance == 0.05
      assert policy.threshold_search_step == 0.01
      assert policy.max_stability_radius == 0.5
      assert policy.uncertainty_adjustment_factor == 0.1
      assert policy.optimal_quality_base == 0.6
      assert policy.suboptimal_quality_base == 0.4
    end

    test "accepts custom calibration_histogram_bins" do
      attrs = Map.put(@valid_attrs, :calibration_histogram_bins, 20)
      {:ok, policy} = Policy.new(attrs)
      assert policy.calibration_histogram_bins == 20
    end

    test "accepts custom logit_clamp_min and logit_clamp_max" do
      attrs = @valid_attrs |> Map.put(:logit_clamp_min, -300.0) |> Map.put(:logit_clamp_max, 300.0)
      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.logit_clamp_min, -300.0, 0.001
      assert_in_delta policy.logit_clamp_max, 300.0, 0.001
    end

    test "accepts custom threshold stability params" do
      attrs =
        @valid_attrs
        |> Map.put(:threshold_stability_tolerance, 0.02)
        |> Map.put(:threshold_search_step, 0.005)
        |> Map.put(:max_stability_radius, 0.8)

      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.threshold_stability_tolerance, 0.02, 0.001
      assert_in_delta policy.threshold_search_step, 0.005, 0.001
      assert_in_delta policy.max_stability_radius, 0.8, 0.001
    end

    test "accepts custom uncertainty_adjustment_factor" do
      attrs = Map.put(@valid_attrs, :uncertainty_adjustment_factor, 0.25)
      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.uncertainty_adjustment_factor, 0.25, 0.001
    end

    test "accepts custom quality base values" do
      attrs =
        @valid_attrs
        |> Map.put(:optimal_quality_base, 0.7)
        |> Map.put(:suboptimal_quality_base, 0.3)

      {:ok, policy} = Policy.new(attrs)
      assert_in_delta policy.optimal_quality_base, 0.7, 0.001
      assert_in_delta policy.suboptimal_quality_base, 0.3, 0.001
    end

    test "falls back to default on invalid calibration_histogram_bins" do
      attrs = Map.put(@valid_attrs, :calibration_histogram_bins, -5)
      {:ok, policy} = Policy.new(attrs)
      assert policy.calibration_histogram_bins == 10
    end

    test "falls back to default on non-integer calibration_histogram_bins" do
      attrs = Map.put(@valid_attrs, :calibration_histogram_bins, 10.5)
      {:ok, policy} = Policy.new(attrs)
      assert policy.calibration_histogram_bins == 10
    end

    test "falls back to default on out-of-range logit_clamp_min" do
      # logit_clamp_min must be in [-1000.0, 0.0]
      attrs = Map.put(@valid_attrs, :logit_clamp_min, 50.0)
      {:ok, policy} = Policy.new(attrs)
      assert policy.logit_clamp_min == -500.0
    end

    test "falls back to default on out-of-range logit_clamp_max" do
      # logit_clamp_max must be in [0.0, 1000.0]
      attrs = Map.put(@valid_attrs, :logit_clamp_max, -10.0)
      {:ok, policy} = Policy.new(attrs)
      assert policy.logit_clamp_max == 500.0
    end

    test "falls back to default on out-of-range threshold_stability_tolerance" do
      attrs = Map.put(@valid_attrs, :threshold_stability_tolerance, 5.0)
      {:ok, policy} = Policy.new(attrs)
      assert policy.threshold_stability_tolerance == 0.05
    end

    test "falls back to default on out-of-range threshold_search_step" do
      # search_step must be in [0.001, 0.1]
      attrs = Map.put(@valid_attrs, :threshold_search_step, 0.5)
      {:ok, policy} = Policy.new(attrs)
      assert policy.threshold_search_step == 0.01
    end

    test "falls back to default on out-of-range max_stability_radius" do
      attrs = Map.put(@valid_attrs, :max_stability_radius, 2.0)
      {:ok, policy} = Policy.new(attrs)
      assert policy.max_stability_radius == 0.5
    end

    test "falls back to default on out-of-range uncertainty_adjustment_factor" do
      attrs = Map.put(@valid_attrs, :uncertainty_adjustment_factor, 1.5)
      {:ok, policy} = Policy.new(attrs)
      assert policy.uncertainty_adjustment_factor == 0.1
    end

    test "falls back to default on out-of-range quality bases" do
      attrs = @valid_attrs |> Map.put(:optimal_quality_base, -0.1) |> Map.put(:suboptimal_quality_base, 1.5)
      {:ok, policy} = Policy.new(attrs)
      assert policy.optimal_quality_base == 0.6
      assert policy.suboptimal_quality_base == 0.4
    end

    test "accepts boundary values for all P1 fields" do
      attrs =
        @valid_attrs
        |> Map.put(:calibration_histogram_bins, 1)
        |> Map.put(:logit_clamp_min, -1000.0)
        |> Map.put(:logit_clamp_max, 1000.0)
        |> Map.put(:threshold_stability_tolerance, 0.001)
        |> Map.put(:threshold_search_step, 0.001)
        |> Map.put(:max_stability_radius, 0.01)
        |> Map.put(:uncertainty_adjustment_factor, 0.0)
        |> Map.put(:optimal_quality_base, 0.0)
        |> Map.put(:suboptimal_quality_base, 0.0)

      {:ok, policy} = Policy.new(attrs)
      assert policy.calibration_histogram_bins == 1
      assert_in_delta policy.logit_clamp_min, -1000.0, 0.001
      assert_in_delta policy.logit_clamp_max, 1000.0, 0.001
      assert_in_delta policy.threshold_stability_tolerance, 0.001, 0.0001
      assert_in_delta policy.threshold_search_step, 0.001, 0.0001
      assert_in_delta policy.max_stability_radius, 0.01, 0.001
      assert_in_delta policy.uncertainty_adjustment_factor, 0.0, 0.001
      assert_in_delta policy.optimal_quality_base, 0.0, 0.001
      assert_in_delta policy.suboptimal_quality_base, 0.0, 0.001
    end
  end

  describe "profile_floor/1" do
    test "conservative" do
      assert Policy.profile_floor(:conservative) == 0.8
    end

    test "balanced" do
      assert Policy.profile_floor(:balanced) == 0.5
    end

    test "aggressive" do
      assert Policy.profile_floor(:aggressive) == 0.3
    end
  end
end
