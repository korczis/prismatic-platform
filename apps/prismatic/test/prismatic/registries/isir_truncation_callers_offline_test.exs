defmodule Prismatic.Registries.IsirTruncationCallersOfflineTest do
  @moduledoc """
  Regression (GitLab #2094 item 6): ISIR returns at most 50 debtors per
  request and states how many it found. `JusticeClient.search_insolvency_page/1`
  carries that as `truncated` / `stated_count`, but its callers used the
  bare-list `search_insolvency/1`, so a list cut at 50 reached their results
  as if it were complete. Each test serves a page that states 60 debtors and
  lists 50 (built from the captured one-debtor page, see
  `Prismatic.OrJusticeFixtures.isir_page/2`) and asserts the marker reaches the
  caller's own result. No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Investigations.PersonInvestigation
  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.RealIntelligenceSources
  alias Prismatic.Registries.CzechRegistryClient

  # ISIR answers `isir_html`; or.justice.cz and ARES answer their captured
  # pages; every other host is unreachable.
  defp route(isir_html) do
    fn
      %Plug.Conn{host: "isir.justice.cz"} = conn ->
        Req.Test.html(conn, isir_html)

      %Plug.Conn{host: host} = conn when host in ["or.justice.cz", "ares.gov.cz"] ->
        Fixtures.route(conn)

      conn ->
        Plug.Conn.send_resp(conn, 404, "")
    end
  end

  defp truncated_page, do: Fixtures.isir_page(60, 50)

  describe "CzechRegistryClient" do
    test "comprehensive_search/1 carries truncated and stated_count in its :isir entry" do
      stub(route(truncated_page()))

      assert {:ok, %{isir: isir}} = CzechRegistryClient.comprehensive_search("Sberbank")

      assert %{status: :success, truncated: true, stated_count: 60, data: data} = isir
      assert length(data) == 50
    end

    test "comprehensive_search/1 marks a complete list as not truncated" do
      stub(route(Fixtures.isir_page(3, 3)))

      assert {:ok, %{isir: %{truncated: false, stated_count: 3, data: [_, _, _]}}} =
               CzechRegistryClient.comprehensive_search("Sberbank")
    end

    test "search_person/1 carries insolvency_truncated and insolvency_stated_count" do
      stub(route(truncated_page()))

      assert {:ok, result} = CzechRegistryClient.search_person("Martin Pavlík")

      assert result.insolvency_truncated == true
      assert result.insolvency_stated_count == 60
      assert length(result.insolvency_records) == 50
    end

    test "search_person/1 leaves both unknown when ISIR could not be read" do
      stub(route("<html><body>údržba</body></html>"))

      assert {:ok, result} = CzechRegistryClient.search_person("Martin Pavlík")

      assert :isir in result.sources_failed
      assert result.insolvency_records == []
      assert result.insolvency_truncated == nil
      assert result.insolvency_stated_count == nil
    end
  end

  describe "PersonInvestigation" do
    test "company_insolvency_records/1 reports a cut-off list as a gap" do
      stub(route(truncated_page()))

      assert {records, [gap]} =
               PersonInvestigation.company_insolvency_records([
                 %{ico: "25083325", name: "Sberbank CZ, a.s. v likvidaci"}
               ])

      assert length(records) == 50
      assert %{type: :insolvency, court: "Městského soudu v Praze"} = hd(records)

      assert gap == %{
               source: :isir,
               ico: "25083325",
               truncated: true,
               stated_count: 60,
               returned: 50
             }
    end

    test "company_insolvency_records/1 has no gap for a complete answer" do
      stub(route(Fixtures.isir("lustrace_ic_25083325_one_debtor.html")))

      assert {[record], []} =
               PersonInvestigation.company_insolvency_records([%{ico: "25083325", name: "S"}])

      assert record.case_number == "MSPH 95 INS 12575 / 2022"
    end

    test "company_insolvency_records/1 reports a failed or impossible lookup, not a clean one" do
      stub(route("<html><body>údržba</body></html>"))

      assert {[], gaps} =
               PersonInvestigation.company_insolvency_records([
                 %{ico: "25083325", name: "S"},
                 %{ico: "N/A", name: "Bez IČO s.r.o."}
               ])

      assert [
               %{source: :isir, ico: "25083325", error: {:unexpected_page, :no_result_count}},
               %{source: :isir, ico: nil, company: "Bez IČO s.r.o.", error: :no_ico}
             ] = gaps
    end

    test "company_insolvency_records/1 pads a short IČO so it is not searched as a name" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:isir_query, URI.decode_query(conn.query_string)})
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
      end)

      assert {[], []} = PersonInvestigation.company_insolvency_records([%{ico: "1234567"}])
      assert_received {:isir_query, %{"ic" => "01234567"}}
    end

    # Review finding P2-3 (#2094).
    test "company_insolvency_records/1 reduces an IČO to its digits before the lookup" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:isir_query, URI.decode_query(conn.query_string)})
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25083325_one_debtor.html"))
      end)

      for raw <- ["CZ25083325", "250 83 325", "25083325 "] do
        assert {[%{case_number: "MSPH 95 INS 12575 / 2022"}], []} =
                 PersonInvestigation.company_insolvency_records([%{ico: raw, name: "S"}])

        assert_received {:isir_query, query}
        assert query["ic"] == "25083325"
        refute Map.has_key?(query, "nazev_osoby")
      end
    end

    test "company_insolvency_records/1 does not search a value that is not an IČO" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:isir_query, URI.decode_query(conn.query_string)})
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
      end)

      assert {[], [gap]} =
               PersonInvestigation.company_insolvency_records([%{ico: "123456789", name: "S"}])

      assert gap == %{source: :isir, ico: "123456789", error: {:invalid_ico, "123456789"}}
      refute_received {:isir_query, _query}
    end

    # Review finding P2 (#2094): stripping every non-digit turned "ABC123"
    # into the IČO 00000123 and looked up an unrelated company.
    test "company_insolvency_records/1 does not search a value with letters or punctuation" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:isir_query, URI.decode_query(conn.query_string)})
        Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
      end)

      # "\u0661\u0662\u0663\u0664" is 1234 in Arabic-Indic digits: eight bytes,
      # so a byte count alone does not stop it.
      for raw <- [
            "ABC123",
            "12-345",
            "25083325/1",
            "SK25083325",
            "CZ",
            "\u0661\u0662\u0663\u0664"
          ] do
        assert {[], [gap]} =
                 PersonInvestigation.company_insolvency_records([%{ico: raw, name: "S"}])

        assert gap == %{source: :isir, ico: raw, error: {:invalid_ico, raw}}
        refute_received {:isir_query, _query}
      end

      # Positive control: a lowercase prefix and inner whitespace are an IČO.
      assert {[], []} =
               PersonInvestigation.company_insolvency_records([%{ico: "cz 257 25882"}])

      assert_received {:isir_query, %{"ic" => "25725882"}}
    end

    test "a failed lookup is logged with its reason" do
      stub(route("<html><body>údržba</body></html>"))

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          PersonInvestigation.company_insolvency_records([%{ico: "25083325", name: "S"}])
        end)

      assert log =~ "ISIR lookup failed"
      assert log =~ ":no_result_count"
    end

    # Review finding (#2094): gaps must reach the risk assessment, or an
    # unchecked company reads as minimal risk and compliant.
    test "assess_risk/4 marks a failed ISIR lookup as incomplete, not minimal" do
      person = %{confidence: 0.9, sources_failed: [], sources_truncated: []}
      company = %{ico: "25083325", name: "S", status: "Aktivni"}

      stub(route("<html><body>údržba</body></html>"))
      {[], gaps} = PersonInvestigation.company_insolvency_records([company])

      risk = PersonInvestigation.assess_risk(person, [company], [], gaps)

      assert risk.level == :incomplete
      assert risk.complete == false
      assert risk.compliance_status == false

      assert [
               %{
                 source: :isir,
                 scope: :company,
                 ico: "25083325",
                 reason: {:unexpected_page, :no_result_count}
               }
             ] = risk.incomplete_reasons

      # Positive control: the same company with ISIR's stated zero.
      stub(route(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html")))
      {[], []} = PersonInvestigation.company_insolvency_records([company])

      clean = PersonInvestigation.assess_risk(person, [company], [], [])
      assert clean.level == :minimal
      assert clean.complete == true
      assert clean.compliance_status == true
    end

    test "assess_risk/4 marks a truncated person search as incomplete" do
      person = %{confidence: 0.9, sources_failed: [], sources_truncated: [:isir]}

      risk = PersonInvestigation.assess_risk(person, [], [], [])

      assert risk.level == :incomplete

      assert [%{source: :isir, scope: :person_search, reason: :truncated}] =
               risk.incomplete_reasons
    end

    # Review finding P1-a (#2094): a :medium score kept compliance_status
    # true whenever legal_history was empty, even when it was empty because
    # the lookups behind it failed. Low confidence plus one dissolved company
    # scores 0.30, :medium, with no legal records.
    test "assess_risk/4 does not call a :medium score with gaps compliant" do
      person = %{confidence: 0.4, sources_failed: [], sources_truncated: []}
      companies = [%{ico: "25083325", name: "S", status: "Zanikla"}]
      gaps = [%{source: :isir, ico: "25083325", error: {:unexpected_page, :no_result_count}}]

      risk = PersonInvestigation.assess_risk(person, companies, [], gaps)

      assert risk.level == :medium
      assert risk.complete == false
      assert risk.compliance_status == false
      assert hd(risk.recommendations) =~ "Assessment incomplete"

      # Positive control: the same findings with every lookup whole.
      clean = PersonInvestigation.assess_risk(person, companies, [], [])
      assert clean.level == :medium
      assert clean.complete == true
      assert clean.compliance_status == true
    end

    test "assess_risk/4 does not call a :medium score with a failed or truncated person source compliant" do
      companies = [%{ico: "25083325", name: "S", status: "Zanikla"}]

      for {failed, truncated, reason} <- [{[:ares], [], :failed}, {[], [:isir], :truncated}] do
        person = %{confidence: 0.4, sources_failed: failed, sources_truncated: truncated}

        risk = PersonInvestigation.assess_risk(person, companies, [], [])

        assert risk.level == :medium
        assert risk.complete == false
        assert risk.compliance_status == false
        assert [%{scope: :person_search, reason: ^reason}] = risk.incomplete_reasons
      end
    end

    test "person_data_from_search/3 lists ISIR as truncated" do
      stub(route(truncated_page()))

      assert {:ok, person} =
               "Martin Pavlík"
               |> CzechRegistryClient.search_person()
               |> PersonInvestigation.person_data_from_search("Martin Pavlík", 1980)

      assert person.sources_truncated == [:isir]
    end
  end

  describe "RealIntelligenceSources" do
    test "the insolvency result carries truncated and stated_count" do
      stub(route(truncated_page()))

      assert {:ok, intel} =
               RealIntelligenceSources.gather_intelligence("25725882", :ico, timeout: 20_000)

      insolvency = intel.intelligence.legal.insolvency
      assert insolvency.truncated == true
      assert insolvency.stated_count == 60
      assert length(insolvency.records) == 50
      assert intel.intelligence.legal.has_insolvency_record == true
    end

    test "a complete answer is not truncated" do
      stub(route(Fixtures.isir("lustrace_ic_25725882_zero_debtors.html")))

      assert {:ok, intel} =
               RealIntelligenceSources.gather_intelligence("25725882", :ico, timeout: 20_000)

      assert %{truncated: false, stated_count: 0, records: []} =
               intel.intelligence.legal.insolvency
    end
  end
end
