defmodule AiDrift.Property.PipelinePropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias AiDrift.{CostModel, Decision, Policy}

  describe "cost model properties" do
    property "threshold always in (0, 1) for positive costs" do
      check all(
              cost_fp <- float(min: 0.01, max: 10_000.0),
              cost_fn <- float(min: 0.01, max: 10_000.0)
            ) do
        {:ok, t} = CostModel.optimal_threshold(cost_fp, cost_fn)
        assert t > 0.0 and t < 1.0
      end
    end

    property "threshold increases monotonically with cost_fp/cost_fn ratio" do
      check all(
              cost_fn <- float(min: 1.0, max: 100.0),
              ratio1 <- float(min: 0.1, max: 5.0),
              ratio2 <- float(min: 5.1, max: 50.0)
            ) do
        {:ok, t1} = CostModel.optimal_threshold(ratio1 * cost_fn, cost_fn)
        {:ok, t2} = CostModel.optimal_threshold(ratio2 * cost_fn, cost_fn)
        assert t2 >= t1
      end
    end

    property "symmetric costs give 0.5" do
      check all(cost <- float(min: 0.01, max: 10_000.0)) do
        {:ok, t} = CostModel.optimal_threshold(cost, cost)
        assert_in_delta t, 0.5, 1.0e-10
      end
    end
  end

  describe "decision consistency properties" do
    property "detected always equals (probability >= threshold)" do
      check all(
              prob <- float(min: 0.0, max: 1.0),
              thresh <- float(min: 0.01, max: 0.99)
            ) do
        {:ok, decision} =
          Decision.from_pipeline(%{
            probability: prob,
            threshold: thresh,
            policy_version: "prop-test"
          })

        assert decision.detected == (prob >= thresh)
      end
    end
  end

  describe "policy threshold properties" do
    property "derived threshold is at least profile floor" do
      check all(
              cost_fp <- float(min: 0.01, max: 1000.0),
              cost_fn <- float(min: 0.01, max: 1000.0),
              profile <- member_of([:conservative, :balanced, :aggressive])
            ) do
        {:ok, policy} =
          Policy.new(%{
            version: "prop-test",
            cost_fp: cost_fp,
            cost_fn: cost_fn,
            profile: profile,
            tests: [:ks],
            calibration_method: :platt
          })

        floor = Policy.profile_floor(profile)
        assert policy.derived_threshold >= floor
      end
    end

    property "derived threshold is in (0, 1)" do
      check all(
              cost_fp <- float(min: 0.01, max: 1000.0),
              cost_fn <- float(min: 0.01, max: 1000.0)
            ) do
        {:ok, policy} =
          Policy.new(%{
            version: "prop-test",
            cost_fp: cost_fp,
            cost_fn: cost_fn,
            profile: :balanced,
            tests: [:ks],
            calibration_method: :platt
          })

        assert policy.derived_threshold > 0.0
        assert policy.derived_threshold < 1.0
      end
    end
  end
end
