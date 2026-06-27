defmodule PrismaticReSources.SrealityTest do
  @moduledoc """
  Fail-closed regression tests for the Sreality `/api/v1` connector.

  Guiding invariant: **empty-because-error ≠ empty-because-no-listings**. A soft
  error (HTTP 200 with an in-body `status_code: 500`) or a degraded endpoint must
  surface as `{:error, _}`, never as a silent `{:ok, []}` that downstream reads
  as "no competition".

  HTTP is mocked with `bypass`; the connector's base URL is redirected to the
  bypass server via the `:sreality_base_url` app-env override (the live default
  is untouched).
  """

  use ExUnit.Case, async: false

  alias PrismaticReSources.Sreality

  # The connector issues GET against the configured base URL with query params.
  # Bypass needs a concrete request path, so we point the override at a `/search`
  # path and register handlers on it (mirrors the live `.../estates/search`).
  @path "/search"

  setup do
    bypass = Bypass.open()

    Application.put_env(
      :prismatic_re_sources,
      :sreality_base_url,
      "http://localhost:#{bypass.port}#{@path}"
    )

    on_exit(fn -> Application.delete_env(:prismatic_re_sources, :sreality_base_url) end)

    {:ok, bypass: bypass}
  end

  # A minimal estate JSON map with the fields the parser reads.
  defp estate(overrides) do
    Map.merge(
      %{
        "hash_id" => 974_356_556,
        "advert_name" => "Prodej pozemku",
        "price_czk" => 4_650_000.0,
        "price_czk_m2" => 5000,
        "category_main_cb" => %{"name" => "Pozemky", "value" => 3},
        "locality" => %{
          "gps_lat" => 50.1337,
          "gps_lon" => 14.6608,
          "city" => "Zeleneč",
          "district" => "Praha-východ"
        }
      },
      overrides
    )
  end

  defp body(results, extra \\ %{}) do
    Map.merge(%{"results" => results, "pagination" => %{"total" => length(results)}}, extra)
  end

  defp json(conn, status, map) do
    conn
    |> Plug.Conn.put_resp_header("content-type", "application/json")
    |> Plug.Conn.resp(status, Jason.encode!(map))
  end

  describe "C1 — soft error (200 body with status_code 500)" do
    test "is surfaced as {:error, _}, not {:ok, []}", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, %{
          "results" => [],
          "status_code" => 500,
          "status_message" => "internal server error"
        })
      end)

      assert {:error, {:api_status, 500, "internal server error"}} = Sreality.observations([])
    end

    test "a genuine empty success (status_code 200, results []) is {:ok, []}", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([], %{"status_code" => 200}))
      end)

      assert {:ok, []} = Sreality.observations([])
    end

    test "an empty success with no status_code is {:ok, []}", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([]))
      end)

      assert {:ok, []} = Sreality.observations([])
    end
  end

  describe "C2 — string / zero price parsing" do
    test "a numeric STRING price is parsed, not dropped", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{"price_czk_m2" => "96875"})]))
      end)

      assert {:ok, [obs]} = Sreality.observations([])
      assert obs.price_per_m2 == 96_875
    end

    test "a float string price is parsed and rounded", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{"price_czk_m2" => "96875.6"})]))
      end)

      assert {:ok, [obs]} = Sreality.observations([])
      assert obs.price_per_m2 == 96_876
    end

    test "zero price stays nil (price-on-request, not fabricated)", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{"price_czk_m2" => 0})]))
      end)

      assert {:ok, [obs]} = Sreality.observations([])
      assert is_nil(obs.price_per_m2)
    end

    test "non-numeric string price stays nil", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{"price_czk_m2" => "cena na dotaz"})]))
      end)

      assert {:ok, [obs]} = Sreality.observations([])
      assert is_nil(obs.price_per_m2)
    end
  end

  describe "C4 — health_check/0" do
    test "200 with empty results and no usable data is :empty_or_degraded", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, %{"results" => [], "pagination" => %{"total" => 0}})
      end)

      assert {:error, :empty_or_degraded} = Sreality.health_check()
    end

    test "200 with a soft status_code error is surfaced", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, %{"results" => [], "status_code" => 500, "status_message" => "boom"})
      end)

      assert {:error, {:api_status, 500, "boom"}} = Sreality.health_check()
    end

    test "200 with pagination.total > 0 is :ok even if this page is empty", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, %{"results" => [], "pagination" => %{"total" => 1234}})
      end)

      assert :ok = Sreality.health_check()
    end

    test "200 with non-empty results is :ok", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{})]))
      end)

      assert :ok = Sreality.health_check()
    end
  end

  describe "C5 — multi-page accumulation preserves order (and is not O(n²))" do
    test "two full pages then a short page accumulate in fetch order", %{bypass: bypass} do
      # Page size is 100; first two pages are "full" (100 each) so pagination
      # continues, the third is short (< 100) so it terminates.
      page1 = for i <- 1..100, do: estate(%{"hash_id" => 100_000 + i})
      page2 = for i <- 1..100, do: estate(%{"hash_id" => 200_000 + i})
      page3 = for i <- 1..3, do: estate(%{"hash_id" => 300_000 + i})

      pages = %{1 => page1, 2 => page2, 3 => page3}

      Bypass.expect(bypass, "GET", @path, fn conn ->
        conn = Plug.Conn.fetch_query_params(conn)
        page = String.to_integer(conn.query_params["page"] || "1")
        json(conn, 200, body(Map.fetch!(pages, page)))
      end)

      assert {:ok, observations} = Sreality.observations(radius_km: 50, max_pages: 5)
      assert length(observations) == 203

      ids = Enum.map(observations, & &1.raw["hash_id"])
      expected = Enum.map(page1 ++ page2 ++ page3, &to_string(&1["hash_id"]))
      assert ids == expected
    end
  end

  describe "C6 — observed_at determinism" do
    test "a fixed :observed_at yields identical structs across calls", %{bypass: bypass} do
      fixed = ~U[2026-06-16 12:00:00Z]

      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{})]))
      end)

      assert {:ok, [obs1]} = Sreality.observations(observed_at: fixed)
      assert {:ok, [obs2]} = Sreality.observations(observed_at: fixed)

      assert obs1.observed_at == fixed
      assert obs1 == obs2
    end

    test "without :observed_at the timestamp defaults to now (non-nil DateTime)", %{bypass: bypass} do
      Bypass.expect(bypass, "GET", @path, fn conn ->
        json(conn, 200, body([estate(%{})]))
      end)

      assert {:ok, [obs]} = Sreality.observations([])
      assert %DateTime{} = obs.observed_at
    end
  end
end
