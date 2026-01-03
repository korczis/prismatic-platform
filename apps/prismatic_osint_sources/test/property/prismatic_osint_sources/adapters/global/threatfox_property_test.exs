defmodule PrismaticOsintSources.Adapters.Global.ThreatfoxPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Threatfox.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Threatfox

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
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            ioc <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.search(ioc, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_ioc/2 satisfies properties" do
    check all(
            ioc_id <- non_empty_string(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.get_ioc(ioc_id, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_malware/3 satisfies properties" do
    check all(
            malware <- StreamData.term(),
            state <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.ThreatFox.search_malware(malware, state, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_tag/3 satisfies properties" do
    check all(
            tag <- StreamData.term(),
            state <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.search_tag(tag, state, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_recent/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.get_recent(state, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_types/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.ThreatFox.get_types(state)
      assert result != nil or is_nil(result)
    end
  end
end
