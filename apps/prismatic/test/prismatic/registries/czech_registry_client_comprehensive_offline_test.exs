defmodule Prismatic.Registries.CzechRegistryClientComprehensiveOfflineTest do
  @moduledoc """
  Regression (GitLab #2093, #2094) for `CzechRegistryClient.comprehensive_search/2`.

    * #2093: the result map was built with `Enum.zip(results, keys)`, so it was
      keyed by the result maps: `results[:ares]` was `nil` for every registry
      and every search reported zero matches.
    * #2093: the summary stated `risk_level: :low` for every query; the four
      functions behind it were stubs returning `false`. No risk level is
      stated now; the summary says which registries answered.
    * #2094 item 10: every search also ran an `:additional` bundle of guessed
      professional-chamber and city-website lookups plus a VAT lookup sent as a
      bare `"CZ"` for a name query, and labelled it `:success` whatever came
      back. It is gone: no request reaches those hosts.
    * #2094 item 10: the registries ran in linked `Task.async/1` tasks under a
      bare `rescue`, which never sees an exit. One crashing registry killed the
      caller; one slow registry discarded the others' answers.
    * #2094 item 11: `:registries` selects what is read, and
      `summary.registries_searched` counts what was selected.

  No socket is opened. Any host the stub does not know answers 404.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.Registries.CzechRegistryClient

  # Hosts the removed :additional bundle and the ČÚZK owner search used to ask.
  @never_asked [
    "www.cak.cz",
    "www.lkcr.cz",
    "www.cka.cz",
    "www.ckait.cz",
    "www.praha.eu",
    "www.brno.cz",
    "www.ostrava.cz",
    "www.plzen.eu",
    "www.liberec.cz",
    "www.olomouc.eu",
    "www.c-budejovice.cz",
    "www.hradeckralove.org",
    "nahlizenidokn.cuzk.cz"
  ]

  defp route(%Plug.Conn{host: "ares.gov.cz", method: "POST"} = conn) do
    Req.Test.json(conn, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [Fixtures.ares("25725882")]})
  end

  defp route(%Plug.Conn{host: host} = conn) when host in ["or.justice.cz", "ares.gov.cz"] do
    Fixtures.route(conn)
  end

  defp route(%Plug.Conn{host: "isir.justice.cz"} = conn), do: Plug.Conn.send_resp(conn, 500, "")
  defp route(conn), do: Plug.Conn.send_resp(conn, 404, "")

  # Answers like route/1 and reports every request's host to the test. The
  # registries run in their own processes, so the pid is captured here.
  defp recording(router) do
    test_pid = self()

    fn conn ->
      send(test_pid, {:request_to, conn.host})
      router.(conn)
    end
  end

  defp hosts_asked do
    receive do
      {:request_to, host} -> [host | hosts_asked()]
    after
      0 -> []
    end
  end

  test "results are keyed by registry and the summary says which answered" do
    stub(&route/1)

    assert {:ok, results} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

    assert Enum.sort(Map.keys(results)) == [:ares, :cuzk, :isir, :justice, :summary]

    assert %{status: :success, data: [%{name: "REDACTED a.s."}]} = results.ares

    assert %{status: :success, data: [%{name: "REDACTED HOLDING, SE", ico: "27927822"}]} =
             results.justice

    assert %{status: :error, reason: {:api_error, 500}} = results.isir
    assert %{status: :error, reason: :not_publicly_searchable} = results.cuzk

    summary = results.summary
    assert summary.registries_answered == [:ares, :justice]
    assert summary.registries_failed == [:isir, :cuzk]
    assert summary.registries_searched == 4
    assert summary.total_matches == 2

    assert summary.key_findings == [
             "Business registrations found in ARES (1)",
             "Subjects found in the public register (1)"
           ]
  end

  test "no request goes to a professional chamber, a city website or ČÚZK" do
    stub(recording(&route/1))

    assert {:ok, results} = CzechRegistryClient.comprehensive_search("Jan Novák 25725882")
    refute Map.has_key?(results, :additional)

    asked = hosts_asked()
    assert "ares.gov.cz" in asked
    assert "or.justice.cz" in asked
    assert "isir.justice.cz" in asked
    assert Enum.filter(asked, &(&1 in @never_asked)) == []
  end

  test ":registries reads only the registries named, and the summary counts them" do
    stub(recording(&route/1))

    assert {:ok, results} =
             CzechRegistryClient.comprehensive_search("REDACTED HOLDING",
               registries: [:justice, :ares]
             )

    assert Enum.sort(Map.keys(results)) == [:ares, :justice, :summary]
    assert results.summary.registries_searched == 2
    assert results.summary.registries_answered == [:ares, :justice]
    assert results.summary.registries_failed == []
    refute "isir.justice.cz" in hosts_asked()
  end

  test "an unknown or empty :registries is refused before any request" do
    stub(recording(&route/1))

    assert {:error, {:invalid_registries, [:ares, :vat]}} =
             CzechRegistryClient.comprehensive_search("x", registries: [:ares, :vat])

    assert {:error, {:invalid_registries, []}} =
             CzechRegistryClient.comprehensive_search("x", registries: [])

    assert hosts_asked() == []
  end

  @tag :capture_log
  test "a registry that crashes is an error of its own; the others keep their answers" do
    stub(fn
      %Plug.Conn{host: "isir.justice.cz"} -> exit(:isir_connection_dropped)
      conn -> route(conn)
    end)

    assert {:ok, results} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

    assert %{status: :error, reason: {:registry_crashed, ":isir_connection_dropped"}} =
             results.isir

    assert %{status: :success, data: [_]} = results.ares
    assert %{status: :success, data: [_]} = results.justice
    assert :isir in results.summary.registries_failed
  end

  @tag :capture_log
  test "a registry that does not answer in time is :timeout; the others keep their answers" do
    stub(fn
      %Plug.Conn{host: "isir.justice.cz"} = conn ->
        receive do
          :never_sent -> conn
        after
          30_000 -> Plug.Conn.send_resp(conn, 200, "")
        end

      conn ->
        route(conn)
    end)

    assert {:ok, results} =
             CzechRegistryClient.comprehensive_search("REDACTED HOLDING", timeout: 2_000)

    assert %{status: :error, reason: :timeout, source: :isir} = results.isir
    assert %{status: :success, data: [_]} = results.ares
    assert %{status: :success, data: [_]} = results.justice
  end

  # ISIR lists at most 50 debtors per request; the key finding said
  # "Insolvency records found (50)" for a list ISIR stated as 60.
  test "a key finding from a list ISIR cut off says it is incomplete" do
    stub(fn
      %Plug.Conn{host: "isir.justice.cz"} = conn ->
        Req.Test.html(conn, Fixtures.isir_page(60, 50))

      conn ->
        route(conn)
    end)

    assert {:ok, %{summary: summary}} =
             CzechRegistryClient.comprehensive_search("Sberbank", registries: [:isir])

    assert summary.key_findings == [
             "Insolvency records found (50 returned of 60 stated; incomplete)"
           ]
  end

  test "a key finding from a complete ISIR list is the plain count" do
    stub(fn
      %Plug.Conn{host: "isir.justice.cz"} = conn -> Req.Test.html(conn, Fixtures.isir_page(3, 3))
      conn -> route(conn)
    end)

    assert {:ok, %{summary: summary}} =
             CzechRegistryClient.comprehensive_search("Sberbank", registries: [:isir])

    assert summary.key_findings == ["Insolvency records found (3)"]
  end

  test "no risk level or confidence is stated" do
    stub(&route/1)

    assert {:ok, %{summary: summary}} = CzechRegistryClient.comprehensive_search("REDACTED HOLDING")

    refute Map.has_key?(summary, :risk_level)
    refute Map.has_key?(summary, :confidence_score)
  end

  test "a person search carries no computed-by-nothing risk indicators" do
    stub(&route/1)

    assert {:ok, person} = CzechRegistryClient.search_person("REDACTED HOLDING")

    refute Map.has_key?(person, :risk_indicators)
    assert :isir in person.sources_failed
  end
end
