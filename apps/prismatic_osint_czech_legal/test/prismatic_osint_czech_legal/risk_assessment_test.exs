defmodule PrismaticOsintCzechLegal.RiskAssessmentTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCzechLegal.RiskAssessment

  describe "calculate/1" do
    test "calculates risk for profile with no issues" do
      profile = %{
        commercial_register: %{status: "active"},
        isir: [],
        court_cases: [],
        executors: []
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score == 0.0
      assert risk.level == :minimal
      assert is_list(risk.factors)
    end

    test "calculates risk for profile with active insolvency" do
      profile = %{
        commercial_register: %{status: "active"},
        isir: [%{status: "active"}],
        court_cases: [],
        executors: []
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score >= 0.4
      assert risk.level in [:medium, :high, :critical]
    end

    test "calculates risk for profile with executions" do
      profile = %{
        commercial_register: %{status: "active"},
        isir: [],
        court_cases: [],
        executors: [%{status: "active"}]
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score >= 0.3
      assert risk.level in [:medium, :high]
    end

    test "calculates risk for profile with multiple issues" do
      profile = %{
        commercial_register: %{status: "inactive"},
        isir: [%{status: "concluded"}],
        court_cases: [%{}, %{}, %{}],
        executors: [%{status: "active"}]
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score >= 0.6
      assert risk.level in [:high, :critical]
    end

    test "caps risk score at 1.0" do
      # Even with many issues, score shouldn't exceed 1.0
      profile = %{
        commercial_register: %{status: "inactive"},
        isir: [%{status: "active"}, %{status: "active"}],
        court_cases: Enum.map(1..10, fn _ -> %{} end),
        executors: [%{status: "active"}, %{status: "active"}]
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score <= 1.0
      assert risk.level == :critical
    end
  end
end
