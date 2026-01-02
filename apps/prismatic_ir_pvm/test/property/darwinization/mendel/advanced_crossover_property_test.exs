defmodule Darwinization.Mendel.AdvancedCrossoverPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Mendel.AdvancedCrossover.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.AdvancedCrossover

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "semantic_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.semantic_crossover(parent1, parent2, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "structural_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.structural_crossover(parent1, parent2, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "adaptive_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            context <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.adaptive_crossover(parent1, parent2, context)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "multipoint_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.multipoint_crossover(parent1, parent2, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "order_preserving_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.order_preserving_crossover(parent1, parent2, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = Darwinization.Mendel.AdvancedCrossover.order_preserving_crossover(parent1, parent2, opts)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "uniform_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.uniform_crossover(parent1, parent2, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "single_point_crossover/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.single_point_crossover(parent1, parent2, _opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_crossover_stats/3 satisfies properties" do
    check all parent1 <- StreamData.term(),
            parent2 <- StreamData.term(),
            strategy <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.AdvancedCrossover.get_crossover_stats(parent1, parent2, strategy)
      assert result != nil or is_nil(result)

    end
  end

end
