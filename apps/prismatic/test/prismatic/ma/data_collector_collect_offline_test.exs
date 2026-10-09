defmodule Prismatic.MA.DataCollectorCollectOfflineTest do
  @moduledoc """
  `DataCollector.collect/1` end to end without a socket
  (`Prismatic.Registries.OfflineCase`; every host is a `Req.Test` stub).

  Regressions (GitLab #2093):

    * the register was searched a second time although the resolver had
      already returned the `subjektId`;
    * the first hit was taken without checking its IČO;
    * one source raising took the whole collection down (linked tasks).
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.MA.DataCollector
  alias Prismatic.OrJusticeFixtures, as: Fixtures

  @resolved %{
    name: "REDACTED a.s.",
    ico: "25725882",
    confidence: 1.0,
    subjekt_id: "515574",
    struck_off: false
  }

  defp stub_sources(overrides \\ %{}) do
    test = self()

    stub(fn conn ->
      conn = Plug.Conn.fetch_query_params(conn)
      send(test, {:request, conn.host, conn.request_path, conn.query_params})

      case Map.fetch(overrides, conn.host) do
        {:ok, respond} -> respond.(conn)
        :error -> default(conn)
      end
    end)
  end

  defp default(%Plug.Conn{host: host} = conn) when host in ["or.justice.cz", "isir.justice.cz"] do
    Fixtures.route(conn)
  end

  # What the live hosts do: the court search answers with an application
  # shell, the enforcement search with 404.
  defp default(%Plug.Conn{host: "infosoud.justice.cz"} = conn) do
    Req.Test.html(conn, "<html><body><app-root></app-root></body></html>")
  end

  defp default(conn), do: Plug.Conn.send_resp(conn, 404, "")

  defp register_requests do
    receive do
      {:request, "or.justice.cz", path, params} -> [{path, params} | register_requests()]
      {:request, _host, _path, _params} -> register_requests()
    after
      0 -> []
    end
  end

  test "a resolved subject is read by its subjektId, without a second search" do
    stub_sources()

    assert {:ok, report} = DataCollector.collect(@resolved)

    assert register_requests() == [
             {"/ias/ui/rejstrik-firma.vysledky", %{"subjektId" => "515574", "typ" => "PLATNY"}}
           ]

    assert report.sources.commercial_register.status == :ok
    assert report.subject.legal_form == "Akciová společnost"
    assert report.subject.registration.subjekt_id == "515574"
    assert report.sources.isir == %{status: :ok, records: [], error: nil}
    assert report.sources.court_cases.status == :unavailable
    assert report.sources.executors.status == :unavailable
    assert report.risk.unavailable_sources == [:court_cases, :executors]
    assert report.risk.risk_level == :incomplete
  end

  test "without a subjektId the register is searched by IČO, then the extract is read" do
    stub_sources()

    assert {:ok, report} = DataCollector.collect(Map.drop(@resolved, [:subjekt_id, :struck_off]))

    assert [
             {"/ias/ui/rejstrik-$firma", %{"ico" => "25725882"}},
             {"/ias/ui/rejstrik-firma.vysledky", %{"subjektId" => "515574"}}
           ] = register_requests()

    assert report.sources.commercial_register.status == :ok
    assert report.subject.address == "Havlíčkova 1030/1, Nové Město, 110 00 Praha 1"
  end

  test "a search hit for another IČO is not taken as the subject" do
    stub_sources(%{
      "or.justice.cz" => fn conn ->
        Req.Test.html(conn, Fixtures.html("search_ico_27927822.html"))
      end
    })

    assert {:ok, report} = DataCollector.collect(Map.drop(@resolved, [:subjekt_id, :struck_off]))

    assert %{status: :unavailable, error: error} = report.sources.commercial_register
    assert error =~ "ico_mismatch"
    assert report.subject.legal_form == nil
    assert :commercial_register in report.risk.unavailable_sources
  end

  test "an extract that belongs to another IČO is not merged into the subject" do
    stub_sources(%{
      "or.justice.cz" => fn conn ->
        Req.Test.html(conn, Fixtures.html("extract_platny_329650.html"))
      end
    })

    assert {:ok, report} = DataCollector.collect(@resolved)

    assert %{status: :partial, error: error} = report.sources.commercial_register
    assert error =~ "ico_mismatch"
    assert report.subject.legal_form == nil
    assert report.risk.partial_sources == [:commercial_register]
  end

  test "a source that raises is recorded as unavailable and the others are still collected" do
    stub_sources(%{"isir.justice.cz" => fn _conn -> raise ArgumentError, "boom in ISIR" end})

    assert {:ok, report} = DataCollector.collect(@resolved)

    assert %{status: :unavailable, error: error} = report.sources.isir
    assert error =~ "source_crashed"
    assert report.sources.commercial_register.status == :ok
    assert :isir in report.risk.unavailable_sources
  end

  test "a struck-off subject is searched (it has no current extract) and flagged" do
    stub_sources()

    subject = %{
      name: "FH INVEST SE",
      ico: "28194306",
      confidence: 1.0,
      subjekt_id: "692192",
      struck_off: true
    }

    assert {:ok, report} = DataCollector.collect(subject)

    assert [{"/ias/ui/rejstrik-$firma", %{"ico" => "28194306"}}] = register_requests()
    assert report.subject.registration.state == "Vymazáno"
    assert "Subject is struck off the Commercial Register (Vymazáno)" in report.red_flags
  end

  test "an ISIR list cut off at 50 debtors makes the insolvency source :partial" do
    stub_sources(%{
      "isir.justice.cz" => fn conn -> Req.Test.html(conn, Fixtures.isir_page(60, 50)) end
    })

    assert {:ok, report} = DataCollector.collect(@resolved)

    assert %{status: :partial, error: error, records: records} = report.sources.isir
    assert error == "ISIR states 60 debtors and returned only the first 50"
    assert length(records) == 50
    assert :isir in report.risk.partial_sources
  end
end
