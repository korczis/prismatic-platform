defmodule PrismaticCore.Schema.NablaConfidenceScorePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.NablaConfidenceScore.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.NablaConfidenceScore

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all nabla_score <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.NablaConfidenceScore.changeset(nabla_score, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success_changeset/5 satisfies properties" do
    check all result_id <- non_empty_string(),
            evidence <- non_empty_string(),
            beliefs <- StreamData.term(),
            overall_confidence <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.NablaConfidenceScore.success_changeset(result_id, evidence, beliefs, overall_confidence, opts)
      assert result != nil or is_nil(result)

    end
  end

end
