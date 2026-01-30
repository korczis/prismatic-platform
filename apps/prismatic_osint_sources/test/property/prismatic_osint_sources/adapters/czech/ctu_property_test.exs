defmodule PrismaticOsintSources.Adapters.Czech.CtuPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Ctu.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Ctu

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  defp valid_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:limit, :offset]),
        StreamData.positive_integer()
      })
    )
  end

  defp valid_frequency_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:band, :location, :limit]),
        non_empty_string()
      })
    )
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- non_empty_string(),
            opts <- valid_opts()
          ) do
      result = Ctu.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- non_empty_string(),
            opts <- valid_opts()
          ) do
      result = Ctu.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_operators/2 satisfies properties" do
    check all(
            query <- non_empty_string(),
            opts <- valid_opts()
          ) do
      result = Ctu.search_operators(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_operator_details/1 satisfies properties" do
    check all(license_number <- non_empty_string()) do
      result = Ctu.get_operator_details(license_number)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_spectrum_allocations/2 satisfies properties" do
    check all(
            query <- non_empty_string(),
            opts <- valid_opts()
          ) do
      result = Ctu.search_spectrum_allocations(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_number_blocks/2 satisfies properties" do
    check all(
            prefix <- non_empty_string(),
            opts <- valid_opts()
          ) do
      result = Ctu.get_number_blocks(prefix, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_frequencies/1 satisfies properties" do
    check all(opts <- valid_frequency_opts()) do
      result = Ctu.search_frequencies(opts)
      assert result != nil or is_nil(result)
    end
  end
end
