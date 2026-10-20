defmodule PrismaticCer.ReportingTest do
  @moduledoc """
  Tests for `PrismaticCer.Reporting.get_report/1`'s cache path. The cache TTLs of this module
  are seconds (`Cache.put/4` takes seconds; GitLab #2120); `cache_ttl_seconds_test.exs` guards
  the unit for every module.
  """

  # `async: false`: reports are cached in the shared `:cer_cache` table.
  use ExUnit.Case, async: false

  alias PrismaticCer.{Cache, Reporting}

  describe "get_report/1" do
    test "answers a report held in the cache" do
      report_id = "RPT-TEST-#{System.unique_integer([:positive])}"
      report = %{id: report_id, entity_id: "12345678", type: :supplier_vetting, format: :html}

      Cache.put(:cer_cache, "report:#{report_id}", report, ttl: 60)
      on_exit(fn -> Cache.delete(:cer_cache, "report:#{report_id}") end)

      assert Reporting.get_report(report_id) == {:ok, report}
    end
  end
end
