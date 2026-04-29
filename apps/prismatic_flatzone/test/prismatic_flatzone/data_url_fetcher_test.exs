defmodule PrismaticFlatzone.DataUrlFetcherTest do
  use ExUnit.Case, async: true

  alias PrismaticFlatzone.DataUrlFetcher

  setup do
    bypass = Bypass.open()
    {:ok, bypass: bypass, base: "http://localhost:#{bypass.port}"}
  end

  describe "fetch/2 — JSON content" do
    test "parses JSON body", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/data.json", fn conn ->
        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, ~s({"rows":[{"price":1000}]}))
      end)

      assert {:ok, %{format: :json, data: %{"rows" => [%{"price" => 1000}]}, bytes: bytes}} =
               DataUrlFetcher.fetch("#{base}/data.json")

      assert bytes > 0
    end

    test "returns :invalid_json on malformed payload", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/bad.json", fn conn ->
        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, "{not-json")
      end)

      assert {:error, {:invalid_json, _}} = DataUrlFetcher.fetch("#{base}/bad.json")
    end
  end

  describe "fetch/2 — CSV content" do
    test "parses CSV with header row", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/data.csv", fn conn ->
        body = "price,units\n1000,5\n2000,3\n"

        conn
        |> Plug.Conn.put_resp_header("content-type", "text/csv")
        |> Plug.Conn.resp(200, body)
      end)

      assert {:ok, %{format: :csv, data: rows}} = DataUrlFetcher.fetch("#{base}/data.csv")
      assert [%{"price" => "1000", "units" => "5"}, %{"price" => "2000", "units" => "3"}] = rows
    end
  end

  describe "fetch/2 — binary content" do
    test "returns raw binary for unknown content-type", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/data.bin", fn conn ->
        conn
        |> Plug.Conn.put_resp_header("content-type", "application/octet-stream")
        |> Plug.Conn.resp(200, <<1, 2, 3, 4>>)
      end)

      assert {:ok, %{format: :binary, data: <<1, 2, 3, 4>>, bytes: 4}} =
               DataUrlFetcher.fetch("#{base}/data.bin")
    end
  end

  describe "fetch/2 — error paths" do
    test "returns :signed_url_expired on 403", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/expired", fn conn ->
        Plug.Conn.resp(conn, 403, "expired")
      end)

      assert {:error, :signed_url_expired} = DataUrlFetcher.fetch("#{base}/expired")
    end

    test "returns http_error tuple on other failures", %{bypass: bypass, base: base} do
      Bypass.expect_once(bypass, "GET", "/server-err", fn conn ->
        Plug.Conn.resp(conn, 500, "broken")
      end)

      assert {:error, {:http_error, 500, _}} = DataUrlFetcher.fetch("#{base}/server-err")
    end

    test "returns connection_error when server is down", %{bypass: bypass} do
      Bypass.down(bypass)

      assert {:error, {:connection_error, _}} =
               DataUrlFetcher.fetch("http://localhost:#{bypass.port}/whatever")
    end
  end
end
