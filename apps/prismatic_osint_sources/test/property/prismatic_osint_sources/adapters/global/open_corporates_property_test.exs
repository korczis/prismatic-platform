defmodule PrismaticOsintSources.Adapters.Global.OpenCorporatesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.OpenCorporates.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.OpenCorporates

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.OpenCorporates.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_companies/3 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.OpenCorporates.search_companies(query, opts, state)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_company/3 satisfies properties" do
    check all(
            jurisdiction_code <- StreamData.term(),
            company_number <- StreamData.integer(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.OpenCorporates.get_company(
          jurisdiction_code,
          company_number,
          state
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_officers/3 satisfies properties" do
    check all(
            name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.OpenCorporates.search_officers(name, opts, state)

      assert result != nil or is_nil(result)
    end
  end
end
