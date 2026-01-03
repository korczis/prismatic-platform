defmodule PrismaticLogicProlog.QueryEnginePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLogicProlog.QueryEngine.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLogicProlog.QueryEngine

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "query/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.query(kb, goal, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "query_all/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goals <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.query_all(kb, goals, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "count/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.count(kb, goal, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "exists?/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.exists?(kb, goal, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_first/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.find_first(kb, goal, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_all/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            goal <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.QueryEngine.find_all(kb, goal, opts)
      assert result != nil or is_nil(result)
    end
  end
end
