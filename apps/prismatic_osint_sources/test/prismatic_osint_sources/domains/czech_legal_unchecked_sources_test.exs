defmodule PrismaticOsintSources.Domains.CzechLegalUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: `Domains.CzechLegal.build_company_profile/2` mapped any
  source answer that was not `{:ok, _}` to `%{}` and then to `[]`, so a profile (cached and
  persisted) said `court_case_count: 0` and `execution_count: 0` for every IČO once the
  court-cases and enforcement adapters answered `{:error, :not_implemented}`.

  `profile_from_results/2` is the offline seam: it takes each source's answer as the
  parallel lookups return it.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.{CourtCases, Executors}
  alias PrismaticOsintSources.Domains.CzechLegal

  @ico "12345678"

  defp results(overrides) do
    Map.merge(
      %{
        ares: {:ok, %{name: "ACME s.r.o.", status: "AKTIVNI"}},
        commercial_register: {:ok, %{name: "ACME s.r.o."}},
        isir: {:ok, []},
        court_cases: {:ok, []},
        executors: {:ok, []},
        hlidac_statu: {:ok, []},
        cnb: {:ok, %{}}
      },
      overrides
    )
  end

  test "unread court and enforcement sources are nil and not checked, never zero" do
    profile =
      CzechLegal.profile_from_results(
        @ico,
        results(%{
          court_cases: CourtCases.search(@ico, limit: 10),
          executors: Executors.search(@ico, limit: 10)
        })
      )

    assert profile.legal_proceedings.court_cases == nil
    assert profile.legal_proceedings.executions == nil
    assert profile.legal_proceedings.insolvency == []
    assert profile.sources_not_checked == [:court_cases, :executors]

    risk = profile.risk_assessment
    assert risk.court_case_count == nil
    assert risk.execution_count == nil
    assert risk.insolvency_count == 0
    assert risk.not_checked == [:court_cases, :executors]
    assert risk.review_required == true
  end

  test "an unread ISIR scores no insolvency factor and is not checked" do
    profile = CzechLegal.profile_from_results(@ico, results(%{isir: {:error, :timeout}}))

    assert profile.legal_proceedings.insolvency == nil
    assert profile.risk_assessment.insolvency_count == nil
    assert profile.risk_assessment.not_checked == [:isir]
    assert profile.sources_not_checked == [:isir]
  end

  test "positive control: every source answered, counts are zero and nothing is unread" do
    profile = CzechLegal.profile_from_results(@ico, results(%{}))

    assert profile.legal_proceedings.court_cases == []
    assert profile.risk_assessment.court_case_count == 0
    assert profile.risk_assessment.execution_count == 0
    assert profile.risk_assessment.not_checked == []
    assert profile.risk_assessment.review_required == false
    assert profile.sources_not_checked == []
  end

  test "positive control: an answered active execution is still scored" do
    executions = {:ok, [%{status: "active", case_number: "120 EX 1/26"}]}
    profile = CzechLegal.profile_from_results(@ico, results(%{executors: executions}))

    assert profile.risk_assessment.execution_count == 1

    assert {:active_execution, _weight} =
             List.keyfind(profile.risk_assessment.factors, :active_execution, 0)
  end
end
