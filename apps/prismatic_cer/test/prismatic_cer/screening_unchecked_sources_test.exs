defmodule PrismaticCer.ScreeningUncheckedSourcesTest do
  @moduledoc """
  Regression tests for GitLab #2105: employee screening dropped every failed source to `[]`
  findings and hard-coded `[:isir, :court_cases, :executors, :ares]` (plus every OSINT
  source, even in minimal mode) into `sources_checked`. A court or enforcement register that
  could not be read therefore read as checked and clean, and the result stayed compliant.

  Owner decision on #2105 (2026-10-18): an unreadable court or enforcement source makes the
  verdict `compliant: false` with `review_required: true`, and the source is not checked.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Screening

  # A clean risk assessment, as `calculate_risk/2` returns it for no findings.
  @clean_risk %{score: 0.0, level: :minimal, compliant: true, epistemic: nil}

  @finding %{
    source: :isir,
    type: :insolvency,
    severity: :info,
    description: "Historical insolvency proceeding",
    data: %{}
  }

  @minimal_with_ico %{mode: :minimal, ico: "45317054"}

  describe "criminal_court_findings/1 and executor_findings/1" do
    test "an adapter error is a source that was not checked, never {:ok, []}" do
      assert Screening.criminal_court_findings({:error, :not_implemented}) ==
               {:error, :court_cases, :not_implemented}

      assert Screening.executor_findings({:error, :not_implemented}) ==
               {:error, :executors, :not_implemented}
    end

    test "positive control: an answer with no rows is a checked source with no findings" do
      assert Screening.criminal_court_findings({:ok, []}) == {:ok, []}
      assert Screening.executor_findings({:ok, []}) == {:ok, []}
    end
  end

  describe "legal_economic_result/1" do
    defp legal_economic_profile(not_checked) do
      %{
        legal_findings: [],
        economic_findings: [],
        risky_connections: [],
        media_mentions: [],
        sources_not_checked: not_checked
      }
    end

    # The profile's own sources_not_checked used to be dropped, so :osint_legal counted as
    # checked although its court and enforcement sources were not read.
    test "a profile with unread sources is a partial legal/economic check" do
      profile = legal_economic_profile([:court_cases, :executions])

      assert Screening.legal_economic_result(profile) ==
               {:partial, :osint_legal_economic, [], {:not_checked, [:court_cases, :executions]}}
    end

    test "positive control: a fully read profile is a checked source" do
      assert Screening.legal_economic_result(legal_economic_profile([])) == {:ok, []}
    end
  end

  describe "collect_results/1" do
    test "a failed check is kept as a not-checked source instead of being dropped" do
      results = [
        {:ok, [@finding]},
        {:error, :court_cases, :not_implemented},
        {:error, :executors, :not_implemented},
        {:ok, []}
      ]

      assert {[@finding], failed} = Screening.collect_results(results)
      assert failed == %{court_cases: :not_implemented, executors: :not_implemented}
    end

    test "a partial check keeps its findings and is still not checked" do
      results = [{:partial, :court_cases, [@finding], {:civil, :not_implemented}}]

      assert {[@finding], %{court_cases: {:civil, :not_implemented}}} =
               Screening.collect_results(results)
    end
  end

  describe "court_cases_result/2" do
    test "civil and criminal both failing is a source that was not checked" do
      assert Screening.court_cases_result({:error, :not_implemented}, {:error, :not_implemented}) ==
               {:error, :court_cases, :not_implemented}
    end

    test "one failing half is partial" do
      assert {:partial, :court_cases, [], {:criminal, :not_implemented}} =
               Screening.court_cases_result({:ok, []}, {:error, :not_implemented})
    end

    test "positive control: both halves answering is a checked source" do
      assert Screening.court_cases_result({:ok, []}, {:ok, []}) == {:ok, []}
    end
  end

  describe "build_result/6" do
    test "minimal mode with unreadable court and enforcement sources is review required" do
      failed = %{court_cases: :not_implemented, executors: :not_implemented}

      result =
        Screening.build_result("SCR-1", "Jan Novák", [], @clean_risk, @minimal_with_ico, failed)

      assert result.compliant == false
      assert result.review_required == true
      assert result.sources_checked == [:isir, :ares]
      assert result.sources_not_checked == [:court_cases, :executors]
      assert result.metadata.sources_not_checked == [:court_cases, :executors]
    end

    test "positive control: minimal mode with every source read lists only the registry sources" do
      result =
        Screening.build_result("SCR-2", "Jan Novák", [], @clean_risk, @minimal_with_ico, %{})

      assert result.compliant == true
      assert result.review_required == false
      assert result.sources_checked == [:isir, :court_cases, :executors, :ares]
      assert result.sources_not_checked == []
    end

    # `check_ares_connections/2` answers `{:ok, []}` without a request when no employer IČO
    # is given; that is not a checked source.
    test "without an employer IČO, ARES is not checked (and does not decide the verdict)" do
      result = Screening.build_result("SCR-5", "Jan Novák", [], @clean_risk, %{mode: :minimal}, %{})

      assert result.sources_checked == [:isir, :court_cases, :executors]
      assert result.sources_not_checked == [:ares]
      assert result.compliant == true
    end

    # `LegalEconomicRisk.search_media_mentions/2` is a placeholder that always answers `[]`.
    test "detailed mode never lists the media search as checked" do
      result =
        Screening.build_result("SCR-6", "Jan Novák", [], @clean_risk, %{mode: :detailed, ico: "1"}, %{})

      refute :osint_media in result.sources_checked
      assert result.sources_not_checked == [:osint_media]
      assert :osint_legal in result.sources_checked
    end

    test "an unread ISIR makes the verdict review required" do
      result =
        Screening.build_result("SCR-7", "Jan Novák", [], @clean_risk, @minimal_with_ico, %{
          isir: :timeout
        })

      assert result.compliant == false
      assert result.review_required == true
    end

    test "detailed mode removes every source of a failed OSINT check" do
      failed = %{court_cases: :not_implemented, osint_supplier_risk: :timeout}

      result =
        Screening.build_result("SCR-3", "Jan Novák", [], @clean_risk, %{mode: :detailed}, failed)

      assert result.compliant == false
      refute :court_cases in result.sources_checked
      refute :osint_supplier_risk in result.sources_checked
      refute :osint_company_affiliation in result.sources_checked
      assert :osint_legal in result.sources_checked
      assert :court_cases in result.sources_not_checked
      assert :osint_outsourcing_risk in result.sources_not_checked
    end

    test "any failed source is left out of sources_checked" do
      result =
        Screening.build_result("SCR-4", "Jan Novák", [], @clean_risk, @minimal_with_ico, %{
          isir: :timeout
        })

      assert result.sources_not_checked == [:isir]
      refute :isir in result.sources_checked
    end
  end
end
