defmodule Prismatic.Registries.ConsumerContractTest do
  @moduledoc """
  What code outside `lib/prismatic/registries/` reads from the registry
  clients' results. Each test names the consumer file and line, so removing a
  key here fails with a pointer to who breaks.

  Written for GitLab #2093, which removed result keys that were computed by
  placeholders or never populated (see "Removed in #2093" in the moduledocs
  of `CzechRegistryClient` and `JusticeClient`). The audit behind that
  removal, with whole-word matching (`git grep -E` does not honour `\\b`):

      git grep -nwE 'risk_indicators|authorized_persons|court_entries' -- apps e2e-playwright ':!apps/prismatic/test'
      git grep -nwE 'get_entity_report|check_legal_status' -- .

  No hit reads a result of these clients. The readers that do exist are the
  ones pinned below. No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JusticeClient

  defp route(%Plug.Conn{host: "ares.gov.cz", method: "POST"} = conn) do
    Req.Test.json(conn, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [Fixtures.ares("25725882")]})
  end

  defp route(%Plug.Conn{host: host} = conn)
       when host in ["or.justice.cz", "ares.gov.cz", "isir.justice.cz"] do
    Fixtures.route(conn)
  end

  defp route(conn), do: Plug.Conn.send_resp(conn, 404, "")

  describe "apps/prismatic_web/lib/prismatic_web/live/czech_registries_live.ex" do
    test "unified_results/1 (lines 354-438) reads the summary counts, registries_failed and reasons" do
      stub(&route/1)

      assert {:ok, results} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

      # `Map.get(@results, :summary)`, then `registries_searched`,
      # `registries_answered` (counted), `total_matches` and
      # `registries_failed`, whose entries are looked up in the results for
      # their `:reason`.
      summary = Map.get(results, :summary)
      assert is_integer(Map.get(summary, :registries_searched))
      assert is_integer(Map.get(summary, :total_matches))
      assert is_list(Map.get(summary, :registries_answered))
      assert [_ | _] = failed = Map.get(summary, :registries_failed)

      for registry <- failed do
        assert %{status: :error, reason: _} = Map.get(results, registry)
      end
    end

    # GitLab #2094: the result carries the four main registries and the
    # summary, nothing else (the `:additional` bundle no reader used is gone),
    # and "Registries Searched" is the number actually searched.
    test "unified_results/1 shows registries_searched as the registries actually searched" do
      stub(&route/1)

      assert {:ok, all} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")
      assert Enum.sort(Map.keys(all)) == [:ares, :cuzk, :isir, :justice, :summary]
      assert all.summary.registries_searched == 4

      assert {:ok, two} =
               CzechRegistryClient.comprehensive_search("REDACTED HOLDING",
                 registries: [:ares, :justice]
               )

      assert two.summary.registries_searched == 2
    end

    test "search_justice/1 (line 179) lists a get_commercial_details/1 result by :name and :ico" do
      stub(&route/1)

      assert {:ok, details} = JusticeClient.get_commercial_details("25725882")

      # justice_results/1 (lines 292-299): `Map.get(entry, :name)`, `Map.get(entry, :ico)`.
      assert Map.get(details, :name) == "REDACTED a.s."
      assert Map.get(details, :ico) == "25725882"
    end

    test "search_justice/1 (line 185) lists every search_commercial_register/1 entry by :name and :ico" do
      stub(&route/1)

      assert {:ok, [_ | _] = entries} = JusticeClient.search_commercial_register("REDACTED HOLDING")

      for entry <- entries do
        assert is_binary(Map.get(entry, :name))
        assert Map.get(entry, :ico) =~ ~r/^\d{8}$/
      end
    end
  end

  describe "apps/prismatic/lib/prismatic/osint/real_intelligence_sources.ex" do
    test "gather_czech_business_intelligence/3 (line ~375) reads [:basic_info, :name] of the details" do
      stub(&route/1)

      assert {:ok, details} = JusticeClient.get_commercial_details("25725882")
      assert get_in(details, [:basic_info, :name]) == "REDACTED a.s."
    end
  end

  describe "apps/prismatic/lib/prismatic/registries/czech_registry_client.ex" do
    test "merge_business_entities/2 joins search_commercial_register/1 entries to ARES by :ico" do
      stub(&route/1)

      assert {:ok, %{consolidated_entities: [entity]}} =
               CzechRegistryClient.search_business("REDACTED HOLDING")

      assert entity.source == :justice_only
      assert entity.data.ico == "27927822"
    end
  end

  describe "callers of AresClient.search_by_name/1 and search_by_person/1" do
    # Both searches answer `{:partial, page, total}` for a page ARES cut off
    # (GitLab #2122). Each caller below handles that shape; a new caller fails
    # this test until it is added here after handling it too.
    @apps_dir Path.expand("../../../..", __DIR__)
    @handled [
      "prismatic/lib/prismatic/osint/real_intelligence_sources.ex",
      "prismatic/lib/prismatic/registries/czech_registry_client.ex",
      "prismatic_web/lib/prismatic_web/live/czech_registries_live.ex"
    ]

    test "every lib module calling them is one that handles a partial page" do
      callers =
        for path <- Path.wildcard(Path.join(@apps_dir, "*/lib/**/*.{ex,exs}")),
            relative <- [Path.relative_to(path, @apps_dir)],
            relative != "prismatic/lib/prismatic/registries/ares_client.ex",
            File.read!(path) =~ ~r/AresClient(\.|, :)search_by_(name|person)\b/,
            do: relative

      assert Enum.sort(callers) == @handled
    end
  end

  describe "apps/prismatic/lib/prismatic/investigations/person_investigation.ex" do
    test "execute_person_search/4 (lines 251-256) takes the search_person/1 result as a whole" do
      stub(&route/1)

      assert {:ok, result} = CzechRegistryClient.search_person("REDACTED")

      # It stores the result under `registry_results` and reads no key of it
      # by name. The keys below are what the result carries; `:risk_indicators`
      # (removed) was never read there or anywhere else.
      assert Enum.sort(Map.keys(result)) == [
               :business_connections,
               :business_connections_stated_count,
               :business_connections_truncated,
               :court_records,
               :errors,
               :insolvency_records,
               :insolvency_stated_count,
               :insolvency_truncated,
               :property_ownership,
               :search_term,
               :search_timestamp,
               :sources_failed
             ]

      assert [%{name: "REDACTED a.s.", ico: "25725882"}] = result.business_connections
      # ARES stated one subject and returned it: the page is the whole list.
      assert result.business_connections_stated_count == 1
      assert result.business_connections_truncated == false
      assert is_list(result.errors)
    end
  end

  describe "apps/prismatic/lib/mix/tasks/prismatic.registry.search.ex" do
    test "the comprehensive summary lists which registries answered and which did not" do
      stub(&route/1)

      assert {:ok, %{summary: summary}} =
               CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

      assert is_list(summary.registries_answered)
      assert is_list(summary.registries_failed)
      assert is_list(summary.key_findings)
    end

    test "business details carry what the task prints and merges" do
      stub(&route/1)

      assert {:ok, details} = JusticeClient.get_commercial_details("25725882")

      assert %{name: _, legal_form: _, address: _, registration_date: _} = details.basic_info
      assert %{court_name: _, file_mark: _, registration_date: _} = details.court_registration
      assert [%{name: _, function: _, from_date: _} | _] = details.statutory_representatives
      assert %{amount: _, currency: _} = details.share_capital
    end
  end
end
