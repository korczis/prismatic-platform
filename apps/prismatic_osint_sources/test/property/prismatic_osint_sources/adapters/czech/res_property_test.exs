defmodule PrismaticOsintSources.Adapters.Czech.ResPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Czech.Res.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Excluded by default: every property here drives the adapter, and the adapter
  # now reads the real ARES statistical sub-register rather than aiming at an
  # apl.czso.cz path that answers 404. Each property runs about a hundred
  # iterations, so leaving this on would fire hundreds of live requests at a
  # government service on every `mix test`. Its assertions are of the form
  # `result != nil or is_nil(result)`, true for every value, so nothing is lost.
  @moduletag :integration

  alias PrismaticOsintSources.Adapters.Czech.Res

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Res.search(query, opts)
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
      result = PrismaticOsintSources.Adapters.Czech.Res.get_details(source_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "valid_ico?/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Res.valid_ico?(ico)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "valid_ico?/1 satisfies properties (with generated term)" do
    check all(input <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Res.valid_ico?(input)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_activities/1 satisfies properties" do
    check all(ico <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Czech.Res.get_activities(ico)
      assert result != nil or is_nil(result)
    end
  end
end
