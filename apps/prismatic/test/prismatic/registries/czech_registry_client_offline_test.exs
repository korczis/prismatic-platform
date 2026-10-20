defmodule Prismatic.Registries.CzechRegistryClientOfflineTest do
  @moduledoc """
  Offline regression coverage for `CzechRegistryClient.search_person/1`
  (no socket is opened; see `Prismatic.Registries.OfflineCase`).

  Pins the 2026-07-29 error-surfacing change: a source whose lookup FAILED is
  listed under `errors` / `sources_failed`, so an empty field is a clean
  negative only when its source is absent from `errors`. Before, every failure
  collapsed into `[]` and a bot-walled ČÚZK or a 500 from ISIR read as "no
  records". The four sources run in unlinked supervised tasks; `Req.Test`
  stubs follow the `$callers` chain, so one stub routed by host serves all of
  them.

  GitLab #2124: InfoSoud (`:justice`) has no party-name search and is asked no
  more. It used to answer through a 301 with an application shell that parsed
  into `court_records: []`, "no court records" for a source never read; it is
  now an error of every person search, like ČÚZK.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.CzechRegistryClient

  defp route(conn) do
    case conn.host do
      "ares.gov.cz" ->
        Req.Test.json(conn, %{
          "pocetCelkem" => 1,
          "ekonomickeSubjekty" => [
            %{
              "ico" => "11111111",
              "obchodniJmeno" => "Martin Pavlík",
              "sidlo" => %{"nazevObce" => "Brno"}
            }
          ]
        })

      "isir.justice.cz" ->
        Plug.Conn.send_resp(conn, 500, "")

      "nahlizenidokn.cuzk.cz" ->
        redirect(conn, "https://validate.perfdrive.com/challenge")
    end
  end

  describe "search_person/2" do
    test "failed sources are named in errors/sources_failed while successful ones keep their data" do
      stub(&route/1)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Martin Pavlík")

      assert [%{name: "Martin Pavlík", ico: "11111111"}] = consolidated.business_connections
      assert consolidated.court_records == []
      assert consolidated.insolvency_records == []
      assert consolidated.property_ownership == []

      assert Enum.sort(consolidated.sources_failed) == [:cuzk, :isir, :justice]

      assert %{source: :isir, reason: {:api_error, 500}} =
               Enum.find(consolidated.errors, &(&1.source == :isir))

      assert %{source: :cuzk, reason: :not_publicly_searchable} =
               Enum.find(consolidated.errors, &(&1.source == :cuzk))

      assert consolidated.search_term == "Martin Pavlík"
    end

    # GitLab #2094 item 11 and #2124: ČÚZK has no public owner search and
    # InfoSoud no party-name search. Neither is asked, so even with every
    # other source answering they are the two sources reported as not read,
    # never an empty property or court list.
    test "with every readable source answering, only ČÚZK and InfoSoud are not read" do
      test_pid = self()

      stub(fn conn ->
        send(test_pid, {:request_to, conn.host})

        case conn.host do
          "ares.gov.cz" ->
            Req.Test.json(conn, %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []})

          # The register's real zero-debtor page. A bare "<td>nic</td>" page
          # stood here; it carries no stated count and is now, correctly, an
          # unread source rather than an answer.
          "isir.justice.cz" ->
            Req.Test.html(
              conn,
              Prismatic.OrJusticeFixtures.isir("lustrace_ic_25725882_zero_debtors.html")
            )

          _ ->
            Req.Test.html(conn, "<html><body></body></html>")
        end
      end)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Nikdo Neznámý")

      assert consolidated.errors == [
               %{source: :justice, reason: :not_implemented},
               %{source: :cuzk, reason: :not_publicly_searchable}
             ]

      assert consolidated.sources_failed == [:justice, :cuzk]
      assert consolidated.business_connections == []
      assert consolidated.court_records == []
      assert consolidated.property_ownership == []
      assert_received {:request_to, "ares.gov.cz"}
      refute_received {:request_to, "nahlizenidokn.cuzk.cz"}
      refute_received {:request_to, "infosoud.justice.cz"}
    end

    # GitLab #2094: the sources ran in linked Task.async tasks under
    # Task.await_many/2 and a bare `rescue`, which never sees an exit. A source
    # that crashed killed the caller (the test process here), and one past the
    # 45 s await did the same with a timeout exit.
    @tag :capture_log
    test "a source that crashes is listed as not read; the others keep their answers" do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} -> exit(:isir_connection_dropped)
        conn -> route(conn)
      end)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Martin Pavlík")

      assert %{source: :isir, reason: {:registry_crashed, ":isir_connection_dropped"}} =
               Enum.find(consolidated.errors, &(&1.source == :isir))

      assert [%{name: "Martin Pavlík", ico: "11111111"}] = consolidated.business_connections
      assert Enum.sort(consolidated.sources_failed) == [:cuzk, :isir, :justice]
      assert consolidated.insolvency_stated_count == nil
    end

    # The crash summary is logged, returned and shown; an exception message
    # can carry the query, which here is a person's name.
    @tag :capture_log
    test "a crash summary names the kind of failure, never the query" do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} -> raise ArgumentError, "no debtor Martin Pavlík"
        conn -> route(conn)
      end)

      assert {:ok, consolidated} = CzechRegistryClient.search_person("Martin Pavlík")

      assert %{source: :isir, reason: {:registry_crashed, "ArgumentError"}} =
               Enum.find(consolidated.errors, &(&1.source == :isir))
    end

    test "a caller that traps exits gets no stray exit message from the search" do
      stub(&route/1)
      Process.flag(:trap_exit, true)

      assert {:ok, _consolidated} = CzechRegistryClient.search_person("Martin Pavlík")
      refute_receive {:EXIT, _pid, _reason}, 200
    end

    @tag :capture_log
    test "a source that does not answer in time is :timeout; the others keep their answers" do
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

      assert {:ok, consolidated} =
               CzechRegistryClient.search_person("Martin Pavlík", timeout: 2_000)

      assert %{source: :isir, reason: :timeout} =
               Enum.find(consolidated.errors, &(&1.source == :isir))

      assert [%{name: "Martin Pavlík", ico: "11111111"}] = consolidated.business_connections
      assert :isir in consolidated.sources_failed
    end
  end

  # GitLab #2124: it sent a ČÚZK address request that the host answers only
  # with its bot-protection challenge, then always failed on the owner search
  # (`:not_publicly_searchable`). Nothing called it.
  test "search_property/1 is gone" do
    Code.ensure_loaded!(CzechRegistryClient)
    refute function_exported?(CzechRegistryClient, :search_property, 1)
  end
end
