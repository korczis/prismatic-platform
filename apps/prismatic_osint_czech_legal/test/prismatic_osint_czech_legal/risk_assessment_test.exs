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

    # GitLab #2123: an absent source scored as "no proceedings", so a profile that carried no
    # court or enforcement data read as `:minimal` risk.
    test "an absent source is not checked and the level is unassessed" do
      profile = %{commercial_register: %{status: "active"}, isir: []}

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.not_checked == [:court_cases, :executors]
      assert risk.score == nil
      assert risk.level == :unassessed
      assert risk.review_required == true
      assert Enum.map(risk.factors, &elem(&1, 0)) == [:no_insolvency, :active_status]
    end

    test "a nil source is not checked" do
      profile = %{commercial_register: %{status: "active"}, isir: [], court_cases: nil}

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert :court_cases in risk.not_checked
      assert risk.level == :unassessed
    end

    test "ISIR and court findings give a non-zero score when every source is read" do
      profile = %{
        commercial_register: %{status: "active"},
        isir: [%{data: %{status: "active"}}],
        court_cases: [%{}],
        executors: []
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score == 0.5
      assert risk.level == :high
      assert risk.score_floor == risk.score
      assert risk.level_floor == risk.level
    end

    test "the floor keeps the findings of the sources that were read" do
      profile = %{isir: [%{status: "active"}], not_checked: [:court_cases, :executors]}

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert risk.score == nil
      assert risk.score_floor == 0.4
      assert risk.level_floor == :medium
      assert risk.not_checked == [:court_cases, :executors, :commercial_register]
    end

    # With nothing read, the sum of no factors was the integer 0, which Float.round/2 rejects.
    test "an empty profile does not raise" do
      {:ok, risk} = RiskAssessment.calculate(%{})

      assert risk.factors == []
      assert risk.score_floor == 0.0
      assert risk.level == :unassessed
    end

    # The Commercial Register answers a list of records; the status was read from the list
    # itself, which never has one.
    test "the status of a register record list is read from its first record" do
      profile = %{
        commercial_register: [%{data: %{status: "inactive"}}],
        isir: [],
        court_cases: [],
        executors: []
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert {:inactive_status, 0.2} in risk.factors
      assert risk.score == 0.2
    end

    # GitLab #2123: an ISIR state that is not in the old vocabulary scored as no insolvency.
    test "a real ISIR state is scored as the proceeding it names" do
      read = %{commercial_register: [%{status: "active"}], court_cases: [], executors: []}

      for {state, factor} <- [
            {"Prohlášený konkurs", {:active_insolvency, 0.4}},
            {"Před rozhodnutím o úpadku", {:active_insolvency, 0.4}},
            {"Povolené oddlužení", {:active_insolvency, 0.4}},
            {"Odškrtnutá - skončená věc", {:past_insolvency, 0.2}},
            {"Obživlá věc", {:unclassified_insolvency, 0.4}},
            # Both a closed and a live word: ambiguous, never the lower-risk past proceeding.
            {"Pravomocně povolené oddlužení", {:unclassified_insolvency, 0.4}},
            # A token matches a word start: "neukončeno" is not "ukončeno".
            {"Neukončeno", {:unclassified_insolvency, 0.4}}
          ] do
        {:ok, risk} = RiskAssessment.calculate(Map.put(read, :isir, [%{data: %{status: state}}]))

        assert factor in risk.factors, "#{state}: #{inspect(risk.factors)}"
      end
    end

    test "an ISIR record without a state needs review and is never no insolvency" do
      profile = %{commercial_register: [%{status: "active"}], isir: [%{}], court_cases: []}

      {:ok, risk} =
        RiskAssessment.calculate(Map.put(profile, :executors, []))

      assert {:unclassified_insolvency, 0.4} in risk.factors
      assert risk.review_required == true
    end

    # GitLab #2123: an empty register answer read as an active company.
    test "an empty register answer is not in the register and needs review" do
      profile = %{commercial_register: [], isir: [], court_cases: [], executors: []}

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert {:not_in_register, 0.0} in risk.factors
      refute Enum.any?(risk.factors, &match?({:active_status, _}, &1))
      assert risk.review_required == true
    end

    test "a register status that is not recognised needs review" do
      profile = %{
        commercial_register: [%{data: %{status: "v likvidaci"}}],
        isir: [],
        court_cases: [],
        executors: []
      }

      {:ok, risk} = RiskAssessment.calculate(profile)

      assert {:unknown_status, 0.0} in risk.factors
      assert risk.review_required == true
    end

    test "the register status is read in any case and in Czech" do
      for {status, factor} <- [
            {"Active", {:active_status, 0.0}},
            {"aktivní", {:active_status, 0.0}},
            {"NEAKTIVNÍ", {:inactive_status, 0.2}}
          ] do
        profile = %{
          commercial_register: [%{status: status}],
          isir: [],
          court_cases: [],
          executors: []
        }

        {:ok, risk} = RiskAssessment.calculate(profile)

        assert factor in risk.factors, "#{status}: #{inspect(risk.factors)}"
      end
    end
  end
end
