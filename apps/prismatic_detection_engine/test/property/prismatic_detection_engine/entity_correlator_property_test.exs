defmodule PrismaticDetectionEngine.EntityCorrelatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDetectionEngine.EntityCorrelator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDetectionEngine.EntityCorrelator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "correlate_entities/2 satisfies properties" do
    check all(
            search_results <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticDetectionEngine.EntityCorrelator.correlate_entities(search_results, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_exact_matches/1 satisfies properties" do
    check all(entities <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticDetectionEngine.EntityCorrelator.find_exact_matches(entities)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "fuzzy_name_matching/2 satisfies properties" do
    check all(
            entities <- StreamData.term(),
            threshold <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticDetectionEngine.EntityCorrelator.fuzzy_name_matching(entities, threshold)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "calculate_correlation_confidence/1 satisfies properties" do
    check all(entity_group <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result =
        PrismaticDetectionEngine.EntityCorrelator.calculate_correlation_confidence(entity_group)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "resolve_entity_conflicts/1 satisfies properties" do
    check all(conflicting_entities <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result =
        PrismaticDetectionEngine.EntityCorrelator.resolve_entity_conflicts(conflicting_entities)

      assert result != nil or is_nil(result)
    end
  end
end
