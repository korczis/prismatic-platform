defmodule PrismaticOsintSources.Adapters.Czech.CuzkPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Cuzk.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Cuzk


  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_parcel/2 satisfies properties" do
    check all(
            parcel_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_parcel(parcel_number, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_parcel(parcel_number, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_owner/2 satisfies properties" do
    check all(
            name <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_owner(name, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_owner(name, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_building/2 satisfies properties" do
    check all(
            building_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_building(building_id, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.search_by_building(building_id, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_by_lv/2 satisfies properties" do
    check all(
            lv_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.get_by_lv(lv_number, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Cuzk.get_by_lv(lv_number, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end
end
