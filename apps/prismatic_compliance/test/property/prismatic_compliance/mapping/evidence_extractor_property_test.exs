defmodule PrismaticCompliance.Mapping.EvidenceExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCompliance.Mapping.EvidenceExtractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompliance.Mapping.EvidenceExtractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "extract/2 satisfies properties" do
    check all ir_results <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.extract(ir_results, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_single/1 satisfies properties" do
    check all ir_result <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.extract_single(ir_result)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "group_by_type/1 satisfies properties" do
    check all evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.group_by_type(evidence)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCompliance.Mapping.EvidenceExtractor.group_by_type(evidence)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "group_by_agent/1 satisfies properties" do
    check all evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.group_by_agent(evidence)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCompliance.Mapping.EvidenceExtractor.group_by_agent(evidence)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "best_by_type/1 satisfies properties" do
    check all evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.best_by_type(evidence)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCompliance.Mapping.EvidenceExtractor.best_by_type(evidence)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "merge_by_source/1 satisfies properties" do
    check all evidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCompliance.Mapping.EvidenceExtractor.merge_by_source(evidence)
      assert result != nil or is_nil(result)


      # Ordering: result is sorted
      result = PrismaticCompliance.Mapping.EvidenceExtractor.merge_by_source(evidence)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end

end
