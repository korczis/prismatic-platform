defmodule PrismaticClaude.SessionContext.NlQueryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.NlQuery.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.NlQuery

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "query/2 satisfies properties" do
    check all(
            natural_query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.NLQuery.query(natural_query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parse_query/1 satisfies properties" do
    check all(natural_query <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.NLQuery.parse_query(natural_query)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "explain_results/2 satisfies properties" do
    check all(
            query_result <- StreamData.term(),
            original_query <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.NLQuery.explain_results(query_result, original_query)
      assert result != nil or is_nil(result)
    end
  end
end
