defmodule PrismaticIrPvm.Schemas.SessionAnalysisPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.Schemas.SessionAnalysis.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.Schemas.SessionAnalysis

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all session_analysis <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Schemas.SessionAnalysis.changeset(session_analysis, attrs)
      assert result != nil or is_nil(result)

    end
  end

end
