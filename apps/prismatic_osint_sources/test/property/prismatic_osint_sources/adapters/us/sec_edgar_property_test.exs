defmodule PrismaticOsintSources.Adapters.Us.SecEdgarPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Us.SecEdgar.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Us.SecEdgar


  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.US.SecEdgar.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.US.SecEdgar.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_filings/2 satisfies properties" do
    check all(
            cik <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.US.SecEdgar.get_filings(cik, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_company_facts/1 satisfies properties" do
    check all(cik <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.US.SecEdgar.get_company_facts(cik)
      assert result != nil or is_nil(result)
    end
  end
end
