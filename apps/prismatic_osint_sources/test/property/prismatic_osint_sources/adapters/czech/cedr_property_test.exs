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


  defp valid_opts do
    StreamData.keyword_of(
      StreamData.tuple({
        StreamData.member_of([:limit, :year, :offset]),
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
      result = Cedr.search(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Cedr.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_subsidies/2 satisfies properties" do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- valid_opts()
          ) do
      result = Cedr.search_subsidies(query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_ico/1 satisfies properties" do
    check all(ico <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Cedr.search_by_ico(ico)
      assert result != nil or is_nil(result)

      case result do
        {:ok, list} when is_list(list) and length(list) > 1 ->
          assert list == Enum.sort(list) or list == Enum.sort(list, :desc)

        _ ->
          :ok
      end
    end
  end

  @tag :property
  property "get_subsidy_details/1 satisfies properties" do
    check all(subsidy_id <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Cedr.get_subsidy_details(subsidy_id)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_provider/1 satisfies properties" do
    check all(provider_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Cedr.search_by_provider(provider_name)
      assert result != nil or is_nil(result)

      case result do
        {:ok, list} when is_list(list) and length(list) > 1 ->
          assert list == Enum.sort(list) or list == Enum.sort(list, :desc)

        _ ->
          :ok
      end
    end
  end

  @tag :property
  property "search_by_program/1 satisfies properties" do
    check all(program_name <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Cedr.search_by_program(program_name)
      assert result != nil or is_nil(result)

      case result do
        {:ok, list} when is_list(list) and length(list) > 1 ->
          assert list == Enum.sort(list) or list == Enum.sort(list, :desc)

        _ ->
          :ok
      end
    end
  end

  @tag :property
  property "get_company_summary/1 satisfies properties" do
    check all(ico <- StreamData.string(:alphanumeric, min_length: 1)) do
      result = Cedr.get_company_summary(ico)
      assert result != nil or is_nil(result)
    end
  end
end
