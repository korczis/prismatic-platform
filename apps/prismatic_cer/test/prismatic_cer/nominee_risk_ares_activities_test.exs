defmodule PrismaticCer.NomineeRiskAresActivitiesTest do
  @moduledoc """
  Regression tests for GitLab #2104: the ARES adapter now reports business activities as the
  record's CZ-NACE codes (`%{code: "29100", name: nil, main: nil}`) or `nil` when the record
  has none, instead of the `[]` it returned for every company. `BeneficialOwnership` passes
  those values on to `NomineeRisk`, whose text indicators piped every entry through
  `String.downcase/1` (a map raised FunctionClauseError) and took `length/1` of the value
  (`nil` raised ArgumentError).

  Codes without names are not evaluated by the text indicators, so they change no nominee
  verdict: before #2104 the same companies had `[]`.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.NomineeRisk

  @ares_codes [
    %{code: "29100", name: nil, main: nil},
    %{code: "45200", name: nil, main: nil},
    %{code: "471", name: nil, main: nil}
  ]

  describe "analyze_company_operations/1" do
    test "CZ-NACE codes without names do not crash and are not counted as activities" do
      assert {:ok, analysis} =
               NomineeRisk.analyze_company_operations(%{business_activities: @ares_codes})

      assert analysis.indicators.has_real_activities == false
      assert analysis.indicators.multiple_activities == false
    end

    test "unknown activities (nil) do not crash" do
      assert {:ok, analysis} = NomineeRisk.analyze_company_operations(%{business_activities: nil})

      assert analysis.indicators.multiple_activities == false
    end

    test "positive control: activity texts are still evaluated" do
      company = %{business_activities: ["výroba", "obchod"]}

      assert {:ok, analysis} = NomineeRisk.analyze_company_operations(company)

      assert analysis.indicators.has_real_activities == true
      assert analysis.indicators.multiple_activities == true
    end
  end

  describe "activity_texts/1" do
    test "keeps texts and named entries, drops bare codes" do
      activities = ["Výroba", %{code: "29100", name: "Výroba motorových vozidel"} | @ares_codes]

      assert NomineeRisk.activity_texts(activities) == ["Výroba", "Výroba motorových vozidel"]
      assert NomineeRisk.activity_texts(nil) == []
    end
  end
end
