defmodule Prismatic.Registries.CuzkClientOfflineTest do
  @moduledoc """
  Offline regression coverage for the ČÚZK client (no socket is opened; see
  `Prismatic.Registries.OfflineCase`).

  Invariant under test (verified live 2026-07-29, see the client moduledoc):
  nahlizenidokn.cuzk.cz answers every request with a redirect that ends at a
  Radware bot-protection challenge. The client therefore does not follow
  redirects at all and reports any redirect as `:not_publicly_searchable`
  instead of following it and Floki-parsing the challenge page as an empty
  result. The live-network suite in `cuzk_client_test.exs` proves the same
  against the real host when run with `--include live_network`.
  """

  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.CuzkClient

  defp counting_redirect(location) do
    fn conn ->
      send(self(), {:cuzk_request, conn.method, conn.host, conn.request_path})
      redirect(conn, location)
    end
  end

  describe "redirects are reported, never followed" do
    test "a direct redirect into the bot challenge is :not_publicly_searchable after exactly one request" do
      stub(counting_redirect("https://validate.perfdrive.com/challenge?ssa=1"))

      assert {:error, :not_publicly_searchable} = CuzkClient.search_by_owner("Martin Pavlík")

      assert_received {:cuzk_request, "GET", "nahlizenidokn.cuzk.cz",
                       "/StrankaVlastnika/Vlastnici/VlastniciVyhledat"}

      refute_received {:cuzk_request, _, _, _}
    end

    test "a same-organisation successor-host redirect is not chased either" do
      stub(
        counting_redirect(
          "https://nahlizenidokn.cuzk.gov.cz/StrankaVlastnika/Vlastnici/VlastniciVyhledat"
        )
      )

      assert {:error, :not_publicly_searchable} =
               CuzkClient.search_by_address("Katlářská", "Brno")

      assert_received {:cuzk_request, "GET", "nahlizenidokn.cuzk.cz", _}
      refute_received {:cuzk_request, _, _, _}
    end

    test "a redirect without a Location header is still reported honestly" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 302, "") end)
      assert {:error, :not_publicly_searchable} = CuzkClient.search_by_owner("Jan Novák")
    end
  end

  describe "non-redirect answers" do
    test "a 200 page is parsed (an unrecognised layout yields no owners, not an error)" do
      stub(fn conn -> Req.Test.html(conn, "<html><body><p>žádný výsledek</p></body></html>") end)
      assert {:ok, []} = CuzkClient.search_by_owner("Nikdo Neznámý")
    end

    test "404 is :not_found and other statuses are API errors" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)
      assert {:error, :not_found} = CuzkClient.search_by_owner("x")

      stub(fn conn -> Plug.Conn.send_resp(conn, 503, "busy") end)
      assert {:error, {:api_error, 503, "busy"}} = CuzkClient.search_by_owner("x")
    end
  end
end
