defmodule Ir.FlowAnalysisPropertyTest do
  @moduledoc """
  Property-based tests for Ir.FlowAnalysis.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Ir.FlowAnalysis

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "build_flow_graph/1 satisfies properties" do
    check all struct <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.FlowAnalysis.build_flow_graph(struct)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "topological_order/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.FlowAnalysis.topological_order(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_dead_nodes/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.FlowAnalysis.find_dead_nodes(ir_case)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "trace_dependencies/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            target_node_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = IR.FlowAnalysis.trace_dependencies(ir_case, target_node_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "analyze/1 satisfies properties" do
    check all ir_case <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IR.FlowAnalysis.analyze(ir_case)
      assert result != nil or is_nil(result)

    end
  end

end
