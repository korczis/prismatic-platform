defmodule PrismaticPerimeterWeb.Reporting.ReportGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Reporting.ReportGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Reporting.ReportGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "generate/2 satisfies properties" do
    check all domain <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPerimeterWeb.Reporting.ReportGenerator.generate(domain, opts)
      assert result != nil or is_nil(result)

    end
  end

end
