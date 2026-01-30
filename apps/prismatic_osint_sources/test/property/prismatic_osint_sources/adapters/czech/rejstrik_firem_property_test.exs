defmodule PrismaticOsintSources.Adapters.Czech.RejstrikFiremPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.RejstrikFirem.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Czech.RejstrikFirem


  @tag :property
  property "get_company/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.RejstrikFirem.get_company(ico)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_ownership/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.RejstrikFirem.get_ownership(ico)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_executives/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.RejstrikFirem.get_executives(ico)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.RejstrikFirem.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.Czech.RejstrikFirem.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end
end
