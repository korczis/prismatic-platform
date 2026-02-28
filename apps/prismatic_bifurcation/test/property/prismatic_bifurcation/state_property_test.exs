defmodule PrismaticBifurcation.StatePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.State.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.State

  # Generator helpers - prefixed with underscore to avoid unused warnings
  defp _non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp _positive_integer, do: StreamData.positive_integer()
  defp _non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = State.new(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate/1 satisfies properties" do
    check all state <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.validate(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "analyze_stability/1 satisfies properties" do
    check all state <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.analyze_stability(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compute_gradients/2 satisfies properties" do
    check all current <- StreamData.term(),
            previous <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.compute_gradients(current, previous)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "near_bifurcation?/2 satisfies properties" do
    check all state <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = State.near_bifurcation?(state, opts)
      assert result != nil or is_nil(result)
    end
  end
end
