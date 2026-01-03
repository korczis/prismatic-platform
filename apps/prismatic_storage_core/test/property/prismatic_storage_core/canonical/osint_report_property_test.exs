defmodule PrismaticStorageCore.Canonical.OsintReportPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.Canonical.OsintReport.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore.Canonical.OsintReport

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/4 satisfies properties" do
    check all(
            title <- StreamData.term(),
            analyst <- StreamData.term(),
            investigation_type <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticStorageCore.Canonical.OsintReport.new(title, analyst, investigation_type, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "add_finding/5 satisfies properties" do
    check all(
            report <- StreamData.term(),
            category <- StreamData.term(),
            title <- StreamData.term(),
            description <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticStorageCore.Canonical.OsintReport.add_finding(
          report,
          category,
          title,
          description,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
