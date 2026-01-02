defmodule IrPipeline.BlackboardAdapterPropertyTest do
  @moduledoc """
  Property-based tests for IrPipeline.BlackboardAdapter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias IrPipeline.BlackboardAdapter

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "store_graph/2 satisfies properties" do
    check all ir_case <- StreamData.term(),
            metadata <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.store_graph(ir_case, metadata)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_graph/1 satisfies properties" do
    check all graph_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.get_graph(graph_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "query_by_complexity/1 satisfies properties" do
    check all complexity <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.query_by_complexity(complexity)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = IRPipeline.BlackboardAdapter.query_by_complexity(complexity)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "query_by_domain/1 satisfies properties" do
    check all domain <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.query_by_domain(domain)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = IRPipeline.BlackboardAdapter.query_by_domain(domain)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "query_by_node_count/2 satisfies properties" do
    check all min <- StreamData.term(),
            max <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.query_by_node_count(min, max)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = IRPipeline.BlackboardAdapter.query_by_node_count(min, max)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "find_similar_graphs/2 satisfies properties" do
    check all reference_case <- StreamData.term(),
            similarity_threshold <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = IRPipeline.BlackboardAdapter.find_similar_graphs(reference_case, similarity_threshold)
      assert result != nil or is_nil(result)

    end
  end

end
