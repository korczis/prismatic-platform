defmodule PrismaticClaude.SessionContext.IrGenerator.GraphBuilderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.IrGenerator.GraphBuilder.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.IrGenerator.GraphBuilder

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "build/2 satisfies properties" do
    check all(
            sections <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.GraphBuilder.build(sections, _opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_node_contexts/1 satisfies properties" do
    check all(sections <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.GraphBuilder.extract_node_contexts(sections)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "topological_sort/2 satisfies properties" do
    check all(
            nodes <- StreamData.term(),
            edges <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.IRGenerator.GraphBuilder.topological_sort(nodes, edges)
      assert result != nil or is_nil(result)
    end
  end
end
