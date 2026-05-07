defmodule AiDrift.PipelineTest do
  use ExUnit.Case, async: true

  alias AiDrift.Test.GoldenData
  alias AiDrift.{Pipeline, Policy}

  defp make_policy(overrides \\ %{}) do
    attrs = Map.merge(GoldenData.default_policy_attrs(), overrides)
    {:ok, policy} = Policy.new(attrs)
    policy
  end

  defp make_cal_params do
    {scores, labels} = GoldenData.training_data()
    {:ok, params} = AiDrift.Calibrator.train(scores, labels, :platt)
    params
  end

  describe "run/5 full pipeline" do
    test "produces decision for shifted distribution" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()
      policy = make_policy()
      params = make_cal_params()

      assert {:ok, decision} = Pipeline.run(ref, obs, policy, params, skip_monitoring: true)
      assert is_boolean(decision.detected)
      assert is_float(decision.probability)
      assert decision.probability >= 0.0
      assert decision.probability <= 1.0
      assert decision.threshold == policy.derived_threshold
      assert decision.policy_version == policy.version
      assert decision.gates_passed == true
      assert decision.ensemble != nil
      assert decision.calibration != nil
      assert decision.uncertainty != nil
      assert decision.artifact != nil
    end

    test "produces decision for identical distribution" do
      ref = GoldenData.reference()
      obs = GoldenData.no_drift_observed()
      policy = make_policy()
      params = make_cal_params()

      assert {:ok, decision} = Pipeline.run(ref, obs, policy, params, skip_monitoring: true)
      assert is_boolean(decision.detected)
      assert decision.gates_passed == true
    end

    test "decision consistency: detected == (probability >= threshold)" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()
      policy = make_policy()
      params = make_cal_params()

      {:ok, decision} = Pipeline.run(ref, obs, policy, params, skip_monitoring: true)
      assert decision.detected == (decision.probability >= decision.threshold)
    end
  end

  describe "run_fast/5 lightweight pipeline" do
    test "produces decision without uncertainty" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()
      policy = make_policy()
      params = make_cal_params()

      assert {:ok, decision} = Pipeline.run_fast(ref, obs, policy, params)
      assert is_boolean(decision.detected)
      assert decision.uncertainty == nil
      assert decision.monitoring == nil
      assert decision.gates_passed == true
    end
  end

  describe "pipeline with different profiles" do
    test "conservative profile is less likely to detect" do
      ref = GoldenData.reference()
      obs = GoldenData.drift_observed()
      params = make_cal_params()

      conservative = make_policy(%{profile: :conservative, cost_fp: 100.0, cost_fn: 10.0})
      aggressive = make_policy(%{profile: :aggressive, cost_fp: 1.0, cost_fn: 100.0})

      {:ok, cons_decision} = Pipeline.run_fast(ref, obs, conservative, params)
      {:ok, aggr_decision} = Pipeline.run_fast(ref, obs, aggressive, params)

      # Conservative has higher threshold
      assert cons_decision.threshold >= aggr_decision.threshold
    end
  end
end
