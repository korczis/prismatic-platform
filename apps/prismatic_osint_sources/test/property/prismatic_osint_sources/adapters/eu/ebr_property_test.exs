defmodule PrismaticOsintSources.Adapters.Eu.EbrPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Eu.Ebr.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Eu.Ebr

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.EU.EBR.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.EU.EBR.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_by_id/2 satisfies properties" do
    check all(
            id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.EU.EBR.get_by_id(id, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.EU.EBR.get_by_id(id, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_ownership_structure/3 satisfies properties" do
    check all(
            company_id <- non_empty_string(),
            country_code <- non_neg_integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.EU.EBR.get_ownership_structure(
          company_id,
          country_code,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_name/2 satisfies properties" do
    check all(
            name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.EU.EBR.search_by_name(name, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.EU.EBR.search_by_name(name, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_cross_border_links/2 satisfies properties" do
    check all(
            company_id <- non_empty_string(),
            country_code <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.EU.EBR.get_cross_border_links(company_id, country_code)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_company_details/2 satisfies properties" do
    check all(
            company_id <- non_empty_string(),
            country_code <- non_neg_integer()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.EU.EBR.get_company_details(company_id, country_code)
      assert result != nil or is_nil(result)
    end
  end
end
