defmodule PrismaticCrawler.CzechRegistryCliTest do
  @moduledoc """
  Regression for GitLab #2124 in the CLI report: the crawler's court registry
  is now `status: :not_checked` with `total_found: nil`
  (`CzechRegistryCrawler.crawl_court_registry/1`). The report display summed
  `total_found` (ArithmeticError on `nil`), compared it with `> 0` (`nil > 0`
  is true) and printed the legal and family sections as zero cases and a
  minimal risk. It must print them as not checked instead.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias PrismaticCrawler.{CzechRegistryCli, CzechRegistryCrawler}

  doctest CzechRegistryCli, only: [registry_progress_status: 2]

  # The status view listed the court registry's entry, which is stored with
  # the other preliminary results, as "Completed (0 records)".
  test "the status view does not show the unread court registry as completed" do
    status = %{preliminary_results: not_checked_results(), current_registry: nil}

    assert CzechRegistryCli.registry_progress_status(status, :court_registry) ==
             "✗ NOT CHECKED (lookup not implemented)"

    assert CzechRegistryCli.registry_progress_status(status, :isir) == "✓ Completed (0 records)"
  end

  # The report store is the StateManager's ETS table; without the crawler
  # application these tests cannot run at all, and should say so.
  setup do
    assert :ets.whereis(:crawler_state) != :undefined,
           "the :crawler_state table is missing: PrismaticCrawler.StateManager is not running"

    :ok
  end

  defp not_checked_results do
    %{
      court_registry: CzechRegistryCrawler.crawl_court_registry(%{strategies: []}),
      isir: %{registry: "Insolvency Registry", total_found: 0, results: []}
    }
  end

  # The CLI reads reports from the StateManager's public ETS table. The report
  # is inserted there directly: StateManager.save_investigation_report/2 also
  # writes a backup file into the working directory.
  describe "CzechRegistryCli report over an unread court registry" do
    setup do
      id = "court-registry-not-checked-#{System.unique_integer([:positive])}"
      results = not_checked_results()

      report = %{
        investigation_metadata: %{target_name: "Jan Novák"},
        executive_summary: %{
          investigation_completeness: CzechRegistryCrawler.assess_investigation_completeness(results)
        },
        registry_findings: results,
        business_network_analysis: %{},
        property_portfolio_analysis: %{},
        legal_proceedings_analysis: CzechRegistryCrawler.analyze_legal_proceedings(results),
        family_court_analysis: CzechRegistryCrawler.analyze_family_court_records(results),
        correlation_analysis: %{},
        intelligence_insights: %{},
        recommendations: [],
        data_quality_assessment: %{}
      }

      key = {:investigation_report, id}
      :ets.insert(:crawler_state, {key, %{investigation_id: id, report: report}})
      on_exit(fn -> :ets.delete(:crawler_state, key) end)

      %{id: id}
    end

    test "prints the court registry sections as not checked, never as zero or blank", %{id: id} do
      output = capture_io(fn -> CzechRegistryCli.show_investigation_report(id) end)

      assert output =~
               "Total Legal Proceedings: NOT COUNTED (the court registry was not checked)"

      assert output =~ "Court Cases: NOT CHECKED (the court registry lookup is not implemented)"
      assert output =~ "Legal Risk Level: NOT ASSESSED (a registry was not checked)"

      assert output =~
               "Total Family Cases: NOT CHECKED (the court registry lookup is not implemented)"

      refute output =~ ~r/Total Legal Proceedings: *\n/
      refute output =~ "MINIMAL RISK"
    end

    # The registry findings summary used to add `total_found` to an integer;
    # the unread court registry's `nil` raised ArithmeticError there.
    test "the registry findings summary names the unread court registry", %{id: id} do
      output = capture_io(fn -> CzechRegistryCli.show_investigation_report(id) end)

      assert output =~ "Total Records Across All Registries: 0"
      assert output =~ "Court Registry System: NOT CHECKED"
      refute output =~ "Court Registry System:  records"
      assert output =~ "Registries Not Checked: court_registry"
    end
  end
end
