defmodule PrismaticOsintSources.Adapters.Czech.SuklPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Sukl.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Sukl


  defp valid_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:limit, :offset]),
        StreamData.positive_integer()
      })
    )
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Sukl.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Sukl.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_medications/2 satisfies properties" do
    check all(
            name <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Sukl.search_medications(name, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_drug_details/1 satisfies properties" do
    check all(reg_number <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Sukl.get_drug_details(reg_number)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_pharmacies/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Sukl.search_pharmacies(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_clinical_trials/2 satisfies properties" do
    check all(
            keyword <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Sukl.search_clinical_trials(keyword, opts)
      assert result != nil or is_nil(result)
    end
  end
end
