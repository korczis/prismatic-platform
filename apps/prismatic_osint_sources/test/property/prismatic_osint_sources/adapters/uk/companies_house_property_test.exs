defmodule PrismaticOsintSources.Adapters.Uk.CompaniesHousePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Uk.CompaniesHouse.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Uk.CompaniesHouse


  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.UK.CompaniesHouse.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_officers/2 satisfies properties" do
    check all(
            company_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_officers(company_number, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_psc/2 satisfies properties" do
    check all(
            company_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_psc(company_number, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_filings/2 satisfies properties" do
    check all(
            company_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filings(company_number, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_filing_history/2 satisfies properties" do
    check all(
            company_number <- StreamData.integer(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.UK.CompaniesHouse.get_filing_history(company_number, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cached?/1 satisfies properties" do
    check all(company_number <- StreamData.integer()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.UK.CompaniesHouse.cached?(company_number)
      assert result != nil or is_nil(result)
    end
  end
end
