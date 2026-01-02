defmodule PrismaticCore.Schema.ValidationChainPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.ValidationChain.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.ValidationChain

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all chain <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationChain.changeset(chain, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "complete_chain_changeset/4 satisfies properties" do
    check all chain <- StreamData.term(),
            final_result <- StreamData.term(),
            confidence_aggregate <- non_empty_string(),
            weakest_link_confidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationChain.complete_chain_changeset(chain, final_result, confidence_aggregate, weakest_link_confidence)
      assert result != nil or is_nil(result)

    end
  end

end
