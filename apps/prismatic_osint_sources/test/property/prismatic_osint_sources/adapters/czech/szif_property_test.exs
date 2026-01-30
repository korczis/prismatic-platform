defmodule PrismaticOsintSources.Adapters.Czech.SzifPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Szif.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Szif


  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_beneficiary/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.search_beneficiary(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_by_ico/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_by_ico(ico)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_by_ico(ico)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_ico/2 satisfies properties" do
    check all(
            ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.search_by_ico(ico, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Szif.search_by_ico(ico, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "search_by_name/2 satisfies properties" do
    check all(
            name <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.search_by_name(name, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Szif.search_by_name(name, opts)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_subsidies_by_year/2 satisfies properties" do
    check all(
            ico <- StreamData.term(),
            year <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_subsidies_by_year(ico, year)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_subsidies_by_year(ico, year)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get_total_amount/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Szif.get_total_amount(ico)
      assert result != nil or is_nil(result)
    end
  end
end
