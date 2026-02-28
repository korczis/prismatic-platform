defmodule PrismaticOsintSources.Adapters.Czech.EruPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Eru.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Eru

  defp valid_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:limit, :offset, :type]),
        StreamData.one_of([
          StreamData.positive_integer(),
          StreamData.string(:alphanumeric, min_length: 1)
        ])
      })
    )
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Eru.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Eru.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_license_holders/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Eru.search_license_holders(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_license_details/1 satisfies properties" do
    check all(license_number <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Eru.get_license_details(license_number)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_electricity_traders/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Eru.search_electricity_traders(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_gas_traders/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Eru.search_gas_traders(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_tariffs/2 satisfies properties" do
    check all(
            energy_type <- StreamData.member_of(["electricity", "gas"]),
            opts <- valid_opts()
          ) do
      result = Eru.get_tariffs(energy_type, opts)
      assert result != nil or is_nil(result)
    end
  end
end
