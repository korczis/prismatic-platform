defmodule PrismaticIssueIntel.Issue.ConfidenceTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.Confidence

  describe "validate/1" do
    test "accepts specific unknowns ≥10 chars" do
      c = %Confidence{
        root_cause: :high,
        architectural_understanding: :high,
        runtime_behavior: :medium,
        regression_risk: :medium,
        unknowns: [
          "Whether the same anti-pattern exists in ApiPolicyResolver",
          "Whether cold_startup runtime state masks the regression"
        ]
      }

      assert :ok = Confidence.validate(c)
    end

    test "rejects vague stub 'TBD' (NMND violation)" do
      c = %Confidence{
        root_cause: :high,
        architectural_understanding: :medium,
        runtime_behavior: :low,
        regression_risk: :unknown,
        unknowns: ["TBD"]
      }

      assert {:error, [reason]} = Confidence.validate(c)
      assert reason =~ "non-specific"
      assert reason =~ "TBD"
    end

    test "rejects vague stub 'N/A' regardless of case" do
      c = %Confidence{
        root_cause: :high,
        architectural_understanding: :medium,
        runtime_behavior: :low,
        regression_risk: :unknown,
        unknowns: ["n/a"]
      }

      assert {:error, _} = Confidence.validate(c)
    end

    test "rejects unknowns under 10 chars" do
      c = %Confidence{
        root_cause: :high,
        architectural_understanding: :medium,
        runtime_behavior: :low,
        regression_risk: :unknown,
        unknowns: ["short"]
      }

      assert {:error, [reason]} = Confidence.validate(c)
      assert reason =~ "non-specific"
    end

    test "accepts empty unknowns list (no unknowns is honest)" do
      c = %Confidence{
        root_cause: :high,
        architectural_understanding: :high,
        runtime_behavior: :high,
        regression_risk: :high,
        unknowns: []
      }

      assert :ok = Confidence.validate(c)
    end
  end
end
