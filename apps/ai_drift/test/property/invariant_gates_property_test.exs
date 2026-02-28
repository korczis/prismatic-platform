defmodule AiDrift.Property.InvariantGatesPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias AiDrift.{Decision, InvariantGates}

  describe "gate soundness" do
    property "consistent decisions always pass individual gates" do
      check all(
              prob <- float(min: 0.01, max: 0.99),
              thresh <- float(min: 0.01, max: 0.99)
            ) do
        detected = prob >= thresh

        decision = %Decision{
          detected: detected,
          probability: prob,
          threshold: thresh,
          policy_version: "prop-test"
        }

        assert {:ok, :all_passed} = InvariantGates.check(decision)
      end
    end

    property "inconsistent decisions always fail" do
      check all(
              prob <- float(min: 0.01, max: 0.49),
              thresh <- float(min: 0.51, max: 0.99)
            ) do
        # Force detected=true when probability < threshold (inconsistent)
        decision = %Decision{
          detected: true,
          probability: prob,
          threshold: thresh,
          policy_version: "prop-test"
        }

        assert {:error, _reasons} = InvariantGates.check(decision)
      end
    end

    property "out-of-bounds probability always fails" do
      check all(
              prob <- one_of([float(min: 1.01, max: 100.0), float(min: -100.0, max: -0.01)])
            ) do
        decision = %Decision{
          detected: true,
          probability: prob,
          threshold: 0.5,
          policy_version: "prop-test"
        }

        assert {:error, _reasons} = InvariantGates.check(decision)
      end
    end

    property "always-true guard catches all-detected batches" do
      check all(n <- integer(50..200)) do
        decisions =
          for _ <- 1..n do
            %Decision{
              detected: true,
              probability: 0.8,
              threshold: 0.5,
              policy_version: "prop-test"
            }
          end

        assert {:fail, _} = InvariantGates.always_true_guard(decisions, 50)
      end
    end

    property "mixed batches pass always-true guard" do
      check all(n <- integer(50..200)) do
        detected =
          for _ <- 1..(n - 1) do
            %Decision{
              detected: true,
              probability: 0.8,
              threshold: 0.5,
              policy_version: "prop-test"
            }
          end

        not_detected = [
          %Decision{
            detected: false,
            probability: 0.3,
            threshold: 0.5,
            policy_version: "prop-test"
          }
        ]

        decisions = detected ++ not_detected
        assert :pass = InvariantGates.always_true_guard(decisions, 50)
      end
    end
  end
end
