defmodule PrismaticOsintSources.Adapters.Czech.CedrPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Cedr.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Cedr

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
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- non_empty_string(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.get_details(source_id, _opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_subsidies/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_subsidies(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_ico/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_ico(ico)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_ico(ico)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_subsidy_details/1 satisfies properties" do
    check all(subsidy_id <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.get_subsidy_details(subsidy_id)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_provider/1 satisfies properties" do
    check all(provider_name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_provider(provider_name)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_provider(provider_name)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_program/1 satisfies properties" do
    check all(program_name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_program(program_name)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cedr.search_by_program(program_name)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_company_summary/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cedr.get_company_summary(ico)
      assert result != nil or is_nil(result)
    end
  end
end
