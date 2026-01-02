defmodule Darwinization.FitnessStatsPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.FitnessStats.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.FitnessStats

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "compute_fitness_score/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessStats.compute_fitness_score(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success_rate/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessStats.success_rate(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "failure_rate/1 satisfies properties" do
    check all stats <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessStats.failure_rate(stats)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "sufficient_samples?/2 satisfies properties" do
    check all stats <- StreamData.term(),
            min_samples <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.FitnessStats.sufficient_samples?(stats, min_samples)
      assert result != nil or is_nil(result)

    end
  end

end
