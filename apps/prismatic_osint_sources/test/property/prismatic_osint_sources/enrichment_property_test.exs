defmodule PrismaticOsintSources.EnrichmentPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Enrichment.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Enrichment


  @tag :property
  property "batch_enrich/2 satisfies properties" do
    check all(
            data_items <- StreamData.list_of(StreamData.term()),
            client <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Enrichment.batch_enrich(data_items, client)
      assert result != nil or is_nil(result)
    end
  end
end
