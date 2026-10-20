defmodule Prismatic.Registries.AresTruncationCallersOfflineTest do
  @moduledoc """
  Regression (GitLab #2122): an ARES name search answers one page of at most
  `pocet` subjects and states in `pocetCelkem` how many matched. The client
  never read `pocetCelkem`, so the first page of a longer list reached every
  caller as all matches. `AresClient` now answers `{:partial, page, total}`;
  each test serves the captured page that states 12 matches and returns two
  (`test/fixtures/ares/vyhledat_skoda_121_pocet2.json`) and asserts that the
  marker reaches the caller's own result. No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Investigations.PersonInvestigation
  alias Prismatic.OSINT.RealIntelligenceSources
  alias Prismatic.Registries.CzechRegistryClient

  @fixtures_dir Path.expand("../../fixtures/ares", __DIR__)

  defp send_fixture(conn, name) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(200, File.read!(Path.join(@fixtures_dir, name)))
  end

  # ARES answers the captured search page `name`; every other host is down.
  defp route(name) do
    fn
      %Plug.Conn{host: "ares.gov.cz"} = conn -> send_fixture(conn, name)
      conn -> Plug.Conn.send_resp(conn, 503, "")
    end
  end

  @truncated "vyhledat_skoda_121_pocet2.json"
  @complete "vyhledat_skoda_auto_121.json"

  describe "CzechRegistryClient" do
    test "comprehensive_search/2 carries truncated and stated_count in its :ares entry" do
      stub(route(@truncated))

      assert {:ok, %{ares: ares, summary: summary}} =
               CzechRegistryClient.comprehensive_search("Škoda", registries: [:ares])

      assert %{status: :success, truncated: true, stated_count: 12, data: [_, _]} = ares

      assert summary.key_findings == [
               "Business registrations found in ARES (2 returned of 12 stated; incomplete)"
             ]
    end

    test "positive control: comprehensive_search/2 marks a complete ARES list as whole" do
      stub(route(@complete))

      assert {:ok, %{ares: %{status: :success, truncated: false, stated_count: 1, data: [_]}}} =
               CzechRegistryClient.comprehensive_search("Škoda Auto", registries: [:ares])
    end

    test "search_person/2 carries business_connections_truncated and the stated count" do
      stub(route(@truncated))

      assert {:ok, result} = CzechRegistryClient.search_person("Škoda")

      assert [%{ico: "00177041"}, %{ico: "00213101"}] = result.business_connections
      assert result.business_connections_truncated == true
      assert result.business_connections_stated_count == 12
      refute :ares in result.sources_failed
    end

    test "search_person/2 leaves both unknown when ARES could not be read" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "") end)

      assert {:ok, result} = CzechRegistryClient.search_person("Škoda")

      assert :ares in result.sources_failed
      assert result.business_connections == []
      assert result.business_connections_truncated == nil
      assert result.business_connections_stated_count == nil
    end

    test "search_business/1 carries ares_truncated and ares_stated_count" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> send_fixture(conn, @truncated)
        conn -> Prismatic.OrJusticeFixtures.route(conn)
      end)

      assert {:ok, result} = CzechRegistryClient.search_business("Škoda")

      assert length(result.ares_matches) == 2
      assert result.ares_truncated == true
      assert result.ares_stated_count == 12
    end
  end

  describe "PersonInvestigation.person_data_from_search/3" do
    test "a cut-off ARES list is a truncated source, so the assessment is incomplete" do
      stub(route(@truncated))

      search = CzechRegistryClient.search_person("Škoda")

      assert {:ok, person} = PersonInvestigation.person_data_from_search(search, "Škoda", 1990)
      assert :ares in person.sources_truncated

      assessment = PersonInvestigation.assess_risk(person, [], [], [])
      refute assessment.complete
      refute assessment.compliance_status

      assert %{source: :ares, scope: :person_search, reason: :truncated} in assessment.incomplete_reasons
    end

    test "positive control: a complete ARES list is not a truncated source" do
      stub(route(@complete))

      search = CzechRegistryClient.search_person("Škoda Auto")

      assert {:ok, person} =
               PersonInvestigation.person_data_from_search(search, "Škoda Auto", 1990)

      refute :ares in person.sources_truncated
    end
  end

  describe "RealIntelligenceSources person intelligence" do
    test "carries the ARES truncation marker into the person's business connections" do
      stub(route(@truncated))

      assert {:ok, intel} =
               RealIntelligenceSources.gather_intelligence("Škoda", :person, timeout: 20_000)

      person = intel.intelligence.person
      assert length(person.business_connections) == 2
      assert person.business_connections_truncated == true
      assert person.business_connections_stated_count == 12
      assert intel.sources_failed == []

      # The first page is not every connection: the assessment says so.
      risk = intel.intelligence.risk
      assert risk.complete == false
      assert "Incomplete: ARES returned 2 of 12 matching subjects" in risk.factors
    end

    test "positive control: a complete ARES list leaves the assessment complete" do
      stub(route(@complete))

      assert {:ok, intel} =
               RealIntelligenceSources.gather_intelligence("Škoda Auto", :person, timeout: 20_000)

      assert intel.intelligence.person.business_connections_truncated == false
      assert intel.intelligence.risk.complete == true
    end

    # The search used to fold every ARES error into {:ok, []}: "no business
    # connections", counted as a source that answered.
    test "a failed ARES search is a failed source, not an empty list of connections" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "") end)

      assert {:ok, intel} =
               RealIntelligenceSources.gather_intelligence("Škoda", :person, timeout: 20_000)

      assert [%{source: :czech_business}] = intel.sources_failed
      refute :czech_business in intel.sources_queried
      assert intel.intelligence.person.business_connections == []
      assert intel.intelligence.person.business_connections_truncated == nil
      refute intel.intelligence.risk.complete
    end
  end
end
