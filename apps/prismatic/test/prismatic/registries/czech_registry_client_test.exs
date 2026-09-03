defmodule Prismatic.Registries.CzechRegistryClientTest do
  use ExUnit.Case, async: true

  alias Prismatic.Registries.CzechRegistryClient

  test "module is loaded" do
    assert Code.ensure_loaded?(CzechRegistryClient)
  end

  test "comprehensive_search/1 is defined" do
    assert function_exported?(CzechRegistryClient, :comprehensive_search, 1)
  end

  test "search_business/1 is defined" do
    assert function_exported?(CzechRegistryClient, :search_business, 1)
  end

  describe "search_person/1 against REAL registries (regression)" do
    # Regression coverage for two bugs fixed together:
    #
    # 1. This module used to hit its OWN, second, independently-wrong ISIR
    #    URL ("https://isir.justice.cz/isir/public/search.do", a live 500)
    #    while JusticeClient hit a different, also-wrong URL. It now
    #    delegates to JusticeClient.search_insolvency/1's single, verified
    #    implementation instead of duplicating a second broken client.
    #
    # 2. search_person/1 used to silently swallow EVERY underlying registry
    #    failure into a clean-looking `{:ok, %{..., risk_indicators: %{...
    #    all :low}}}` -- indistinguishable from "we checked thoroughly and
    #    found nothing". CuzkClient.search_by_owner/1 is a real, live,
    #    deterministic failure (ČÚZK's bot-protection gate -- see
    #    CuzkClient's moduledoc), which makes it a reliable real-network
    #    regression case for asserting that failures now surface explicitly
    #    via the `errors`/`sources_failed` fields instead of being erased.
    #
    # Hits real ares.gov.cz / isir.justice.cz / or.justice.cz / cuzk.gov.cz
    # servers; tagged `:live_network` (excluded from the default `mix test`
    # run). Run explicitly with:
    #
    #     mix test test/prismatic/registries/czech_registry_client_test.exs --include live_network
    @tag :live_network
    test "surfaces CÚZK's (real, live) bot-protection failure instead of hiding it as a clean negative result" do
      assert {:ok, result} = CzechRegistryClient.search_person("Jan Novák")

      assert is_list(result.errors)
      assert is_list(result.sources_failed)
      assert :cuzk in result.sources_failed

      assert Enum.any?(result.errors, fn
               %{source: :cuzk, reason: :not_publicly_searchable} -> true
               _ -> false
             end)

      # property_ownership is empty BECAUSE :cuzk is in sources_failed/errors
      # above, not because a real search came back with no properties --
      # this is exactly the ambiguity the fix eliminates.
      assert result.property_ownership == []
    end
  end
end
