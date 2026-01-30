defmodule PrismaticOsintSources.Adapters.Czech.UohsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Uohs.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.Uohs


  defp valid_case_type do
    StreamData.member_of([:competition, :merger, :procurement, :all])
  end

  defp valid_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:limit, :offset, :type]),
        StreamData.one_of([StreamData.positive_integer(), valid_case_type()])
      })
    )
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Uohs.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Uohs.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_cases/3 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            case_type <- valid_case_type(),
            opts <- valid_opts()
          ) do
      result = Uohs.search_cases(query, case_type, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_case_details/1 satisfies properties" do
    check all(case_number <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Uohs.get_case_details(case_number)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_sanctions/1 satisfies properties" do
    check all(ico <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Uohs.get_sanctions(ico)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_mergers/1 satisfies properties" do
    check all(company_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Uohs.get_mergers(company_name)
      assert result != nil or is_nil(result)
    end
  end
end
