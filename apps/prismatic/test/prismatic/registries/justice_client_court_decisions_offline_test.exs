defmodule Prismatic.Registries.JusticeClientCourtDecisionsOfflineTest do
  @moduledoc """
  Regression for GitLab #2124: `JusticeClient.search_court_decisions/1`
  returned `{:ok, []}` ("no court records") for a page it never read.

  Captured on 2026-10-18 (`test/fixtures/infosoud/README.md`): the client's
  endpoint, `https://infosoud.justice.cz/InfoSoud/public/search.do`, answers
  `301` to `https://infosoud.gov.cz/InfoSoud`, an Angular application shell
  with no result markup. `Req` followed the redirect and the
  `div.result-item` parser matched nothing. InfoSoud has no party-name
  search, so the function now answers `{:error, :not_implemented}` and makes
  no request.

  Every host is a `Req.Test` stub (`Prismatic.Registries.OfflineCase`) that
  replays the captured answers and reports each request, so a request the
  client should not make is both observable and harmless.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Registries.JusticeClient
  alias Prismatic.Registries.ReqOptions

  @fixtures Path.expand("../../fixtures/infosoud", __DIR__)
  @old_search_url "https://infosoud.justice.cz/InfoSoud/public/search.do"

  defp fixture(name), do: File.read!(Path.join(@fixtures, name))

  defp stub_live_hosts do
    test = self()
    shell = fixture("app_shell.html")
    moved = fixture("search_do_post_301.html")

    stub(fn conn ->
      send(test, {:request, conn.host, conn.request_path})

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

  setup do
    stub_live_hosts()
    :ok
  end

  # Without this, the `refute_received` below could pass because the stub
  # never receives anything. It is also the old failure: the request the
  # client used to send ends, after the redirect, at a 200 page without rows.
  test "positive control: the old request follows the 301 and receives the app shell" do
    params = %{"druhRizeni" => "", "nazev" => "Jan Novák", "typHledani" => "obsahuje"}

    assert {:ok, %Req.Response{status: 200, body: body}} =
             Req.get(ReqOptions.merge(url: @old_search_url, params: params))

    assert body =~ "<app-root></app-root>"
    refute body =~ "result-item"
    assert_received {:request, "infosoud.justice.cz", "/InfoSoud/public/search.do"}
    assert_received {:request, "infosoud.gov.cz", "/InfoSoud"}
  end

  test "search_court_decisions/1 is :not_implemented and sends no request" do
    assert JusticeClient.search_court_decisions("Jan Novák") == {:error, :not_implemented}
    refute_received {:request, _host, _path}
  end
end
