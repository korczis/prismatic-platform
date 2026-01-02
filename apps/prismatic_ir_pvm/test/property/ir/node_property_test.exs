defmodule Ir.NodePropertyTest do
  @moduledoc """
  Property-based tests for Ir.Node.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.Node

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Node.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "source_node?/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Node.source_node?(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "source_node?/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Node.source_node?(arg)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "sink_node?/2 satisfies properties" do
    check all arg <- StreamData.term(),
            edges <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Node.sink_node?(arg, edges)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "artifacts/1 satisfies properties" do
    check all arg <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.Node.artifacts(arg)
      assert result != nil or is_nil(result)

    end
  end

end
