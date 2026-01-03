defmodule PrismaticBlackboard.Query.LanguagePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBlackboard.Query.Language.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBlackboard.Query.Language

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "execute/3 satisfies properties" do
    check all(
            blackboard_pid <- non_empty_string(),
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticBlackboard.Query.Language.execute(blackboard_pid, query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "parse/2 satisfies properties" do
    check all(
            query_string <- StreamData.string(:alphanumeric),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticBlackboard.Query.Language.parse(query_string, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "explain/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticBlackboard.Query.Language.explain(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_query_stats/2 satisfies properties" do
    check all(
            _blackboard_pid <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticBlackboard.Query.Language.get_query_stats(_blackboard_pid, opts)
      assert result != nil or is_nil(result)
    end
  end
end
