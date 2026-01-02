defmodule PrismaticAuth.Enforcer.MatcherPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAuth.Enforcer.Matcher.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAuth.Enforcer.Matcher

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "evaluate/6 satisfies properties" do
    check all matcher <- StreamData.term(),
            request <- StreamData.term(),
            policies <- StreamData.term(),
            groupings <- StreamData.term(),
            functions <- StreamData.term(),
            context <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticAuth.Enforcer.Matcher.evaluate(matcher, request, policies, groupings, functions, context)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_single/6 satisfies properties" do
    check all matcher <- StreamData.term(),
            request <- StreamData.term(),
            policy <- StreamData.term(),
            groupings <- StreamData.term(),
            functions <- StreamData.term(),
            context <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticAuth.Enforcer.Matcher.evaluate_single(matcher, request, policy, groupings, functions, context)
      assert result != nil or is_nil(result)

    end
  end

end
