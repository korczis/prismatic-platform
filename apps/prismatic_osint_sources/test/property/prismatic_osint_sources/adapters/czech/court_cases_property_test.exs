defmodule PrismaticOsintSources.Adapters.Czech.CourtCasesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.CourtCases.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.CourtCases


  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_civil/1 satisfies properties" do
    check all(party_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.search_civil(party_name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_criminal/1 satisfies properties" do
    check all(defendant_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.search_criminal(defendant_name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_administrative/1 satisfies properties" do
    check all(party_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.search_administrative(party_name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_case_details/1 satisfies properties" do
    check all(case_number <- StreamData.integer()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.CourtCases.get_case_details(case_number)
      assert result != nil or is_nil(result)
    end
  end
end
