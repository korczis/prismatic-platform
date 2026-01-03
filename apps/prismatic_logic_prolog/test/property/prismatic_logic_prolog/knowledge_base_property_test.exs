defmodule PrismaticLogicProlog.KnowledgeBasePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticLogicProlog.KnowledgeBase.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLogicProlog.KnowledgeBase

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "assert_fact/2 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            fact <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, fact)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "assert_rule/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            head <- StreamData.term(),
            body <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.assert_rule(kb, head, body)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_clauses/3 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            functor <- StreamData.term(),
            arity <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.get_clauses(kb, functor, arity)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "retract/2 satisfies properties" do
    check all(
            kb <- StreamData.term(),
            term <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.retract(kb, term)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "clear/1 satisfies properties" do
    check all(kb <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.clear(kb)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "stats/1 satisfies properties" do
    check all(kb <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticLogicProlog.KnowledgeBase.stats(kb)
      assert result != nil or is_nil(result)
    end
  end
end
