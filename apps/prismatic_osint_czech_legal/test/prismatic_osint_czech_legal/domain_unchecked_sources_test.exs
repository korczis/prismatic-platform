defmodule PrismaticOsintCzechLegal.DomainUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105.

  `Domain.get_company_profile/1` chained `{:ok, _} <- CourtCases.search(ico)` and
  `{:ok, _} <- Executors.search(ico)` in its `with`. The adapters now answer
  `{:error, :not_implemented}` (Infosoud has no party-name search; no free enforcement
  register is wired), so the comprehensive profile would fail for every IČO. Owner decision on
  #2105 (2026-10-18): the profile degrades instead, returning the sources that answered and
  marking the failed ones as not checked.

  `build_profile/3` runs the degraded path with the real court-cases and enforcement
  adapters, which make no request; the Commercial Register and ISIR inputs are given.
  """
  use ExUnit.Case, async: true

  defmodule AnsweringCourtCases do
    @moduledoc false
    # Stands in for an implemented court-cases adapter: one active case.
    def search(_ico), do: {:ok, [%{source: :court_cases, data: %{status: "active"}}]}
  end

  alias PrismaticOsintCzechLegal.{Domain, RiskAssessment}

  doctest PrismaticOsintCzechLegal.RiskAssessment

  @commercial [
    %{
      source: :czech_commercial_register,
      data: %{ico: "12345678", company_name: "ACME s.r.o.", registration_date: ~D[2015-03-15]}
    }
  ]

  test "the profile is built from the sources that answered" do
    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, [])

    assert profile.ico == "12345678"
    assert profile.name == "ACME s.r.o."
    assert profile.legal_proceedings.insolvency == []
  end

  test "court cases and executions are marked not checked, never empty" do
    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, [])

    assert profile.sources_not_checked == [:court_cases, :executors]
    assert profile.source_errors == %{court_cases: :not_implemented, executors: :not_implemented}
    assert profile.legal_proceedings.court_cases == nil
    assert profile.legal_proceedings.executions == nil
    assert profile.risk_assessment.not_checked == [:court_cases, :executors]
  end

  # GitLab #2123: the level still scored the unread sources as 0, so a consumer that reads only
  # the level saw `:minimal` for a profile whose court and enforcement sources were never read.
  test "with court sources unread the score is unknown and the level is :unassessed" do
    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, [])

    assert profile.risk_assessment.score == nil
    assert profile.risk_assessment.level == :unassessed
    assert profile.risk_assessment.score_floor == 0.0
    assert profile.risk_assessment.level_floor == :minimal
  end

  # The risk verdict used to score the unread sources as clean: `{:court_cases, 0.0}` and
  # `{:no_executions, 0.0}`, with `:not_checked` only appended beside them.
  test "the risk assessment scores no factor for an unread source and requires review" do
    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, [])

    factor_names = Enum.map(profile.risk_assessment.factors, &elem(&1, 0))

    refute :court_cases in factor_names
    refute :no_executions in factor_names
    assert :no_insolvency in factor_names
    assert profile.risk_assessment.review_required == true
  end

  test "positive control: with every source read, every factor is scored" do
    data = %{commercial_register: %{status: "active"}, isir: [], court_cases: [], executors: []}

    assert {:ok, risk} = RiskAssessment.calculate(data)

    assert Enum.map(risk.factors, &elem(&1, 0)) ==
             [:no_insolvency, :court_cases, :no_executions, :active_status]

    assert risk.not_checked == []
    assert risk.review_required == false
  end

  # The path that runs once one adapter is implemented: its answer is kept and scored, the
  # other source is still not checked.
  test "one answering and one failing optional source" do
    sources = [
      {:court_cases, AnsweringCourtCases, :court_cases},
      {:executors, PrismaticOsintSources.Adapters.Czech.Executors, :executions}
    ]

    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, [], sources)

    assert [%{data: %{status: "active"}}] = profile.legal_proceedings.court_cases
    assert profile.legal_proceedings.executions == nil
    assert profile.sources_not_checked == [:executors]
    assert profile.source_errors == %{executors: :not_implemented}
    assert {:court_cases, 0.1} in profile.risk_assessment.factors
    refute :no_executions in Enum.map(profile.risk_assessment.factors, &elem(&1, 0))
    assert profile.risk_assessment.not_checked == [:executors]
    assert profile.risk_assessment.level == :unassessed
    assert profile.risk_assessment.score_floor == 0.1
  end

  describe "search_results/1 (search_all/1)" do
    test "a failed source is nil and not checked, never []; only answers are correlated" do
      searched = %{
        commercial_register: {:ok, @commercial},
        isir: {:error, :timeout},
        court_cases: {:error, :not_implemented},
        executors: {:ok, []}
      }

      assert {:ok, results} = Domain.search_results(searched)

      assert results.commercial_register == @commercial
      assert results.isir == nil
      assert results.court_cases == nil
      assert results.executors == []
      assert results.sources_not_checked == [:court_cases, :isir]
      assert results.source_errors == %{court_cases: :not_implemented, isir: :timeout}
      assert is_list(results.correlated)
    end

    test "positive control: every source answered" do
      searched = %{
        commercial_register: {:ok, @commercial},
        isir: {:ok, []},
        court_cases: {:ok, []},
        executors: {:ok, []}
      }

      assert {:ok, %{sources_not_checked: [], isir: []}} = Domain.search_results(searched)
    end
  end

  # The active proceeding is scored into the floor; the level stays :unassessed because the
  # court and enforcement sources could still raise it (GitLab #2123).
  test "an active ISIR proceeding is scored even while court sources are unread" do
    isir = [%{source: :isir, data: %{status: "active"}}]

    assert {:ok, profile} = Domain.build_profile("12345678", @commercial, isir)

    assert {:active_insolvency, 0.4} in profile.risk_assessment.factors
    assert profile.risk_assessment.score_floor == 0.4
    assert profile.risk_assessment.level_floor == :medium
    assert profile.risk_assessment.level == :unassessed
  end
end
