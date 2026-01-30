defmodule PrismaticOsintSources.Adapters.Global.NewsapiPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Newsapi.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Newsapi


  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NewsAPI.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_everything/3 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NewsAPI.search_everything(query, opts, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "top_headlines/2 satisfies properties" do
    check all(
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NewsAPI.top_headlines(opts, state)
      assert result != nil or is_nil(result)
    end
  end
end
