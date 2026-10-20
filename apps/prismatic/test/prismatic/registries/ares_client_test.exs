defmodule Prismatic.Registries.AresClienttest do
  @moduledoc """
  Regression coverage for the ARES v3 request-shape fix.

  `search_by_name/1` and `search_by_person/1` used to send a `GET` with
  query-string params (`nazev=...`/`jmeno=...`) to
  `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat`.
  The real ARES v3 REST API (confirmed against its live OpenAPI schema at
  `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/v3/api-docs`) only
  accepts a `POST` with a JSON body matching the `EkonomickeSubjektyKomplexFiltr`
  schema (`obchodniJmeno` for business-name search, `start`/`pocet` for
  paging) -- the old GET always failed with a `400 CHYBA_VSTUPU` validation
  error, regardless of what was actually being searched for.

  These tests hit the real ares.gov.cz API and are tagged `:live_network`,
  which is excluded from the default `mix test` run (see
  `apps/prismatic/test/test_helper.exs`). Run explicitly with:

      mix test test/prismatic/registries/ares_client_test.exs --include live_network
  """

  use ExUnit.Case, async: true

  alias Prismatic.Registries.AresClient

  # Škoda Auto a.s. -- stable, real, legally-safe public entity. Verified
  # live against https://ares.gov.cz/ekonomicke-subjekty-v-be/rest on
  # 2026-07-29 that ICO 00177041 currently resolves to this entity.
  @real_ico "00177041"
  @real_company_name_fragment "Škoda Auto"

  describe "search_by_name/1 (regression: was GET+querystring, now POST+JSON)" do
    @tag :live_network
    test "returns real matches instead of the old 400 CHYBA_VSTUPU validation error" do
      # More than 100 matches answer {:partial, page, total} (GitLab #2122).
      results =
        case AresClient.search_by_name(@real_company_name_fragment) do
          {:ok, results} -> results
          {:partial, results, total} when total > length(results) -> results
        end

      assert is_list(results)
      assert results != []

      assert Enum.any?(results, fn entity ->
               entity.ico == "00177041" and
                 is_binary(entity.name) and
                 String.contains?(entity.name, "Škoda")
             end)
    end

    @tag :live_network
    test "a query with zero real matches returns {:ok, []}, not an error" do
      assert {:ok, []} =
               AresClient.search_by_name("Zapper Club Definitely Not A Real Company Xyz123")
    end
  end

  describe "search_by_person/1 (regression: was GET+querystring with a nonexistent 'jmeno' filter)" do
    @tag :live_network
    test "matches sole traders (OSVČ) registered under their own name, without the old 400 error" do
      # ARES's public REST API has no filter for an engaged/statutory
      # person's name (verified against the live OpenAPI schema -- see
      # AresClient.search_by_person/1 moduledoc), so this searches the same
      # `obchodniJmeno` field as search_by_name/1. That still finds real
      # matches for self-employed sole traders, who are registered under
      # their own name.
      # More than 50 matches answer {:partial, page, total} (GitLab #2122).
      results =
        case AresClient.search_by_person("Jan Novák") do
          {:ok, results} -> results
          {:partial, results, total} when total > length(results) -> results
        end

      assert is_list(results)
      assert results != []
    end
  end

  describe "get_by_ico/1 (not confirmed broken -- must keep working)" do
    @tag :live_network
    test "still fetches real detail data by IČO after the POST/GET split" do
      assert {:ok, entity} = AresClient.get_by_ico(@real_ico)
      assert entity.ico == @real_ico
      assert is_binary(entity.name)
      assert String.contains?(entity.name, "Škoda")
    end

    @tag :live_network
    test "returns :not_found for a nonexistent IČO" do
      assert {:error, :not_found} = AresClient.get_by_ico("99999999")
    end
  end
end
