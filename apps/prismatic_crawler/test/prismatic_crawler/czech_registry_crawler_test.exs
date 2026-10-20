defmodule PrismaticCrawler.CzechRegistryCrawlerTest do
  @moduledoc """
  Regression for GitLab #2124: the crawler's court registry requested
  `https://infosoud.justice.cz/InfoSoud/seznam.do`, which answers `301` to an
  Angular application shell (captured 2026-10-18,
  `apps/prismatic/test/fixtures/infosoud/README.md`), and turned every failure
  into `[]`. Each investigation reported `total_found: 0` court cases and a
  `:minimal` legal risk for a source it never read.

  The entry is now `status: :not_checked` with `total_found: nil`, and the
  report's legal and family-court sections say the court registry was not
  checked. No request is involved, so these tests need no stub. The CLI's
  rendering of the same report is in `CzechRegistryCliTest`.
  """
  use ExUnit.Case, async: true

  alias PrismaticCrawler.CzechRegistryCrawler

  doctest CzechRegistryCrawler,
    only: [crawl_court_registry: 1, assess_investigation_completeness: 1]

  defp not_checked_results do
    %{
      court_registry: CzechRegistryCrawler.crawl_court_registry(%{strategies: []}),
      isir: %{registry: "Insolvency Registry", total_found: 0, results: []}
    }
  end

  test "the court registry entry is not checked and counts nothing" do
    entry = CzechRegistryCrawler.crawl_court_registry(%{strategies: [%{query: "Jan Novák"}]})

    assert entry.status == :not_checked
    assert entry.reason == :not_implemented
    assert entry.total_found == nil
  end

  test "the legal section does not assess a risk over an unread court registry" do
    analysis = CzechRegistryCrawler.analyze_legal_proceedings(not_checked_results())

    assert analysis.status == :incomplete
    assert analysis.not_checked == [:court_registry]
    assert analysis.court_proceedings == %{status: :not_checked, reason: :not_implemented}
    assert analysis.legal_risk_assessment.risk_level == :not_assessed
    refute Map.has_key?(analysis, :total_proceedings)
  end

  # Positive control: with a court registry that was read and found nothing,
  # the same function does state a risk level.
  test "a court registry that answered is still assessed" do
    results = %{not_checked_results() | court_registry: %{total_found: 0, results: []}}
    analysis = CzechRegistryCrawler.analyze_legal_proceedings(results)

    assert analysis.legal_risk_assessment.risk_level == :minimal
    assert analysis.total_proceedings == 0
  end

  test "the family court section is not checked, not zero cases" do
    analysis = CzechRegistryCrawler.analyze_family_court_records(not_checked_results())

    assert analysis == %{status: :not_checked, reason: :not_implemented, total_family_cases: nil}
  end

  test "completeness does not count the unread court registry as searched" do
    completeness = CzechRegistryCrawler.assess_investigation_completeness(not_checked_results())

    assert completeness.registries_searched == 1
    assert completeness.registries_not_checked == [:court_registry]
    assert completeness.registries_with_findings == 0
  end

  # Positive control: a court registry that answered is counted as searched.
  test "completeness counts a court registry that answered" do
    results = %{not_checked_results() | court_registry: %{total_found: 0, results: []}}
    completeness = CzechRegistryCrawler.assess_investigation_completeness(results)

    assert completeness.registries_searched == 2
    assert completeness.registries_not_checked == []
  end
end
