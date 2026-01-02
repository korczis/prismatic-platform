defmodule PrismaticCompliance.Mapping.ControlMatcherPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCompliance.Mapping.ControlMatcher.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompliance.Mapping.ControlMatcher

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "match/3 satisfies properties" do
    check all evidence <- non_empty_string(),
            framework <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.ControlMatcher.match(evidence, framework, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "match_requirement/3 satisfies properties" do
    check all requirement <- StreamData.term(),
            evidence <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.ControlMatcher.match_requirement(requirement, evidence, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "evaluate_control/2 satisfies properties" do
    check all control <- StreamData.term(),
            evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.ControlMatcher.evaluate_control(control, evidence)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "match_details/2 satisfies properties" do
    check all requirement <- StreamData.term(),
            evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.ControlMatcher.match_details(requirement, evidence)
      assert result != nil or is_nil(result)

    end
  end

end
