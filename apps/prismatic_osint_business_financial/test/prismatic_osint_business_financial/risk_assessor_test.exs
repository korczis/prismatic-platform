defmodule PrismaticOsintBusinessFinancial.RiskAssessorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.RiskAssessor

  describe "calculate/1" do
    test "calculates risk for active company" do
      profile = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)
      assert risk.score >= 0.0 and risk.score <= 1.0
      assert risk.level in [:low, :medium, :high, :very_high, :critical]
      assert is_list(risk.factors)
    end

    test "assigns critical risk for sanctions match" do
      profile = %{
        status: "active",
        sanctions_screening: %{match: true},
        filings: [],
        persons_with_significant_control: []
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)
      assert risk.score >= 0.8
      assert risk.level == :critical
    end

    test "assigns high risk for dissolved company" do
      profile = %{
        status: "dissolved",
        filings: [],
        persons_with_significant_control: []
      }

      assert {:ok, risk} = RiskAssessor.calculate(profile)
      assert risk.score >= 0.3
    end
  end
end
