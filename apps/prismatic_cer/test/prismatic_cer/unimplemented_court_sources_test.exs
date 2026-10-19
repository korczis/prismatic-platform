defmodule PrismaticCer.UnimplementedCourtSourcesTest do
  @moduledoc """
  GitLab #2105: the court-cases and enforcement adapters answer `{:error, :not_implemented}`
  without a request. This runs their real answers through every CER classifier and checks
  that each one reports the source as not checked, never as zero cases or a clean result.

  The classifiers' own tests use the literal error; this file ties them to the adapters, so
  an adapter that went back to answering `{:ok, []}` for a page it never read fails here.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.{MinimalVetting, Screening, Vetting}
  alias PrismaticCer.OSINT.{LegalEconomicRisk, SupplierRisk}
  alias PrismaticOsintSources.Adapters.Czech.{CourtCases, Executors}

  @name "Jan Novák"

  test "vetting: court cases and executions are not checked, with no count" do
    court = Vetting.court_cases_from_result(CourtCases.search(@name, case_type: :civil))
    executions = Vetting.executions_from_result(Executors.search_debtor(@name))

    assert %{checked: false, total: nil} = court
    assert %{checked: false, total: nil} = executions
  end

  test "screening: court cases and executors are sources that were not checked" do
    civil = CourtCases.search_civil(@name)
    criminal = CourtCases.search_criminal(@name)

    assert Screening.court_cases_result(civil, criminal) ==
             {:error, :court_cases, :not_implemented}

    assert Screening.criminal_court_findings(criminal) ==
             {:error, :court_cases, :not_implemented}

    assert Screening.executor_findings(Executors.search_debtor(@name)) ==
             {:error, :executors, :not_implemented}
  end

  test "minimal vetting: legal issues are :error, never :none" do
    assert MinimalVetting.legal_issues_from_court_result(CourtCases.search(@name)) == :error
  end

  test "legal/economic risk: court cases are not checked" do
    civil = CourtCases.search_civil(@name)
    criminal = CourtCases.search_criminal(@name)

    assert LegalEconomicRisk.court_cases_result(civil, criminal) ==
             {:error, :court_cases, :not_implemented}
  end

  test "supplier risk: the affiliated company is only partly verified" do
    court = CourtCases.search("12345678", search_type: :ico)

    assessed =
      SupplierRisk.assess_company(
        %{ico: "12345678", company_status: :unknown, risk_factors: []},
        {:ok, []},
        court,
        {:ok, %{}}
      )

    assert assessed.verification_status == :partial
    assert assessed.not_checked == [:court_cases]
  end
end
