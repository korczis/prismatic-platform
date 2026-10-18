defmodule Prismatic.OSINT.CzechLegal.Clients.CourtCasesTest do
  @moduledoc """
  Regression tests for GitLab #2094 (package E): the Infosoud client returned
  `{:ok, []}` for a page it never read.

  Captured 2026-10-18 (`test/fixtures/infosoud/README.md`): the client's search
  endpoint answers `301` to `https://infosoud.gov.cz/InfoSoud`, which answers
  `200` with an Angular application shell and no result rows. Infosoud has no
  party-name search. The client now answers `{:error, :not_implemented}` for
  every lookup and makes no request.

  Every host is a `Req.Test` stub (`Prismatic.Registries.OfflineCase`) that
  replays the captured answers, so a request the client should not make is both
  observable and harmless.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.{Base, CourtCases}

  doctest CourtCases

  @fixtures Path.expand("../../../../fixtures/infosoud", __DIR__)
  @old_search_url "https://infosoud.justice.cz/InfoSoud/public/search.do"

  defp fixture(name), do: File.read!(Path.join(@fixtures, name))

  # Replays what the live hosts answered on 2026-10-18 and reports every request.
  defp stub_live_hosts do
    test = self()
    shell = fixture("app_shell.html")
    moved = fixture("search_do_post_301.html")

    stub(fn conn ->
      send(test, {:request, conn.method, conn.host, conn.request_path})

      case conn.host do
        "infosoud.justice.cz" ->
          conn
          |> Plug.Conn.put_resp_header("location", "https://infosoud.gov.cz/InfoSoud")
          |> Plug.Conn.put_resp_content_type("text/html")
          |> Plug.Conn.send_resp(301, moved)

        "infosoud.gov.cz" ->
          Req.Test.html(conn, shell)
      end
    end)
  end

  describe "the captured pages" do
    test "the application shell carries no result markup" do
      shell = fixture("app_shell.html")

      assert shell =~ "<app-root></app-root>"
      refute shell =~ "<tr"
      refute shell =~ "<table"
    end

    test "the old search endpoint redirects to the new host" do
      assert fixture("search_do_post_301.html") =~ ~s(href="https://infosoud.gov.cz/InfoSoud")
    end
  end

  describe "positive control: the stub sees a request that is made" do
    # Without this, `refute_received` below could pass because the stub never
    # receives anything. This is also the old failure mode: following the 301
    # yields a 200 page from which no row can be read.
    test "posting to the old endpoint follows the 301 and receives the shell with status 200" do
      stub_live_hosts()

      assert {:ok, body} = Base.post(@old_search_url, %{"partyName" => "ACME s.r.o."})
      assert body == fixture("app_shell.html")

      assert_received {:request, "POST", "infosoud.justice.cz", "/InfoSoud/public/search.do"}
      assert_received {:request, _method, "infosoud.gov.cz", "/InfoSoud"}
    end
  end

  describe "every lookup reports :not_implemented and makes no request" do
    setup do
      stub_live_hosts()
      :ok
    end

    test "search_civil/1" do
      assert CourtCases.search_civil("ACME s.r.o.") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "search_criminal/1" do
      assert CourtCases.search_criminal("ACME s.r.o.") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "search_administrative/1" do
      assert CourtCases.search_administrative("ACME s.r.o.") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "get_case_details/1" do
      assert CourtCases.get_case_details("5 C 123/2024") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "health_check/0 does not report a client that cannot answer as healthy" do
      assert CourtCases.health_check() == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end
  end

  test "no public function answers {:ok, []}" do
    stub_live_hosts()

    results = [
      CourtCases.search_civil("ACME s.r.o."),
      CourtCases.search_criminal("ACME s.r.o."),
      CourtCases.search_administrative("ACME s.r.o."),
      CourtCases.get_case_details("5 C 123/2024"),
      CourtCases.health_check()
    ]

    for result <- results do
      assert {:error, _reason} = result
    end
  end
end
