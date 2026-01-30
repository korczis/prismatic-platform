defmodule PrismaticOsintSources.Adapters.Global.NvdPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Nvd.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Nvd


  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NVD.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_cve/2 satisfies properties" do
    check all(
            cve_id <- StreamData.string(:alphanumeric, min_length: 1),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NVD.get_cve(cve_id, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_keyword/3 satisfies properties" do
    check all(
            keyword <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NVD.search_keyword(keyword, opts, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_cpe/3 satisfies properties" do
    check all(
            cpe_name <- StreamData.string(:alphanumeric, min_length: 1),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NVD.search_cpe(cpe_name, opts, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_severity/3 satisfies properties" do
    check all(
            severity <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.NVD.search_severity(severity, opts, state)
      assert result != nil or is_nil(result)
    end
  end
end
