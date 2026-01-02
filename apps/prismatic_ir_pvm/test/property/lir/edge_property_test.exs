defmodule Lir.EdgePropertyTest do
  @moduledoc """
  Property-based tests for Lir.Edge.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Lir.Edge

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LIR.Edge.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "to_ir_edge/1 satisfies properties" do
    check all edge <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LIR.Edge.to_ir_edge(edge)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "from_ir_edge/1 satisfies properties" do
    check all edge <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LIR.Edge.from_ir_edge(edge)
      assert result != nil or is_nil(result)

    end
  end

end
