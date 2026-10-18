defmodule Prismatic.OSINT.CzechLegal.Clients.ExecutorsTest do
  @moduledoc """
  Regression tests for GitLab #2094 (package E): the enforcement client queried
  endpoints that do not exist and mapped a parse failure to `{:ok, []}`.

  Captured 2026-10-18 (`test/fixtures/exekuce/README.md`): `www.exekuce.cz` is a
  WordPress article site; `/vyhledavani-search` and `/exekutorske-urady` answer
  `404`. The client now answers `{:error, :not_implemented}` for every lookup
  and makes no request.

  Every host is a `Req.Test` stub (`Prismatic.Registries.OfflineCase`) that
  replays the captured answers.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.{Base, Executors}

  doctest Executors

  @fixtures Path.expand("../../../../fixtures/exekuce", __DIR__)
  @old_search_url "https://www.exekuce.cz/vyhledavani-search"

  defp fixture(name), do: File.read!(Path.join(@fixtures, name))

  # Replays what www.exekuce.cz answered on 2026-10-18 and reports every request.
  defp stub_live_host do
    test = self()
    not_found = fixture("vyhledavani_search_404.html")
    home = fixture("home_search_form.html")

    stub(fn conn ->
      send(test, {:request, conn.method, conn.host, conn.request_path})

      case conn.request_path do
        "/" ->
          Req.Test.html(conn, home)

        _ ->
          conn
          |> Plug.Conn.put_resp_content_type("text/html")
          |> Plug.Conn.send_resp(404, not_found)
      end
    end)
  end

  describe "the captured pages" do
    test "the 404 page and the home page carry no result markup" do
      for name <- ["vyhledavani_search_404.html", "home_search_form.html"] do
        page = fixture(name)
        refute page =~ "<tr", name
        refute page =~ "<table", name
      end

      assert fixture("vyhledavani_search_404.html") =~ "Page Not Found"
    end

    test "the site's only form is the WordPress site search" do
      assert fixture("home_search_form.html") =~ ~s(name="s")
      assert fixture("home_search_form.html") =~ ~s(content="WordPress 7.0.2")
    end
  end

  describe "positive control: the stub sees a request that is made" do
    test "the old search endpoint answers 404" do
      stub_live_host()

      assert Base.get(@old_search_url, params: [jmeno: "ACME s.r.o.", typ: "debtor"]) ==
               {:error, :not_found}

      assert_received {:request, "GET", "www.exekuce.cz", "/vyhledavani-search"}
    end
  end

  describe "every lookup reports :not_implemented and makes no request" do
    setup do
      stub_live_host()
      :ok
    end

    test "search_debtor/1" do
      assert Executors.search_debtor("ACME s.r.o.") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "get_proceeding_details/1" do
      assert Executors.get_proceeding_details("120 EX 1/24") == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "list_executor_offices/0" do
      assert Executors.list_executor_offices() == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end

    test "health_check/0 does not report a client that cannot answer as healthy" do
      assert Executors.health_check() == {:error, :not_implemented}
      refute_received {:request, _, _, _}
    end
  end

  test "no public function answers {:ok, []}" do
    stub_live_host()

    results = [
      Executors.search_debtor("ACME s.r.o."),
      Executors.get_proceeding_details("120 EX 1/24"),
      Executors.list_executor_offices(),
      Executors.health_check()
    ]

    for result <- results do
      assert {:error, _reason} = result
    end
  end
end
