defmodule PrismaticFlatzone.Integration.GraphqlRoundtripTest do
  @moduledoc """
  End-to-end test: simuluje Flat Zone GraphQL endpoint + signed-URL CDN přes
  Bypass server. Ověřuje plný stack `PrismaticFlatzone.fetch/1` →
  `Reports.fetch/2` → `Client.fetch_results/3` → `HttpDefault.post_graphql/3`
  → Bypass GraphQL endpoint → `DataUrlFetcher.fetch/2` → Bypass JSON CDN
  endpoint → `Cache.put/3`.

  Cílem je zachytit regrese v rozhraních mezi vrstvami, které unit testy
  s `HttpMock` neodhalí. Používá `HttpDefault` (skutečný `Req` klient).
  """

  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports

  @moduletag :integration

  setup do
    bypass = Bypass.open()
    base = "http://localhost:#{bypass.port}"

    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpDefault)
    Application.put_env(:prismatic_flatzone, :base_url, base)
    Application.put_env(:prismatic_flatzone, :graphql_path, "/graphql/")
    Application.put_env(:prismatic_flatzone, :api_token, "integration-test-token")
    Cache.clear()

    on_exit(fn ->
      Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
      Application.delete_env(:prismatic_flatzone, :base_url)
      Application.delete_env(:prismatic_flatzone, :graphql_path)
      Application.put_env(:prismatic_flatzone, :api_token, "test-token")
    end)

    {:ok, bypass: bypass, base: base}
  end

  describe "full stack roundtrip" do
    test "fetches report, downloads dataUrl, caches result", %{bypass: bypass, base: base} do
      report_id = "rep-integration-001"
      data_url_path = "/data/component-units.json"

      # Stub 1: GraphQL endpoint receives ReportResults query, returns lastRun
      # with dataUrl pointing to bypass server (different path).
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        decoded = Jason.decode!(body)

        # Verify Bearer token is sent
        auth = Plug.Conn.get_req_header(conn, "authorization")
        assert auth == ["Bearer integration-test-token"]

        # Verify query has report_id variable
        assert get_in(decoded, ["variables", "id"]) == report_id

        response = %{
          "data" => %{
            "report" => %{
              "id" => report_id,
              "lastRun" => %{
                "runId" => "run-int-001",
                "status" => "SUCCEEDED",
                "dateStarted" => "2026-04-29T08:00:00Z",
                "dateFinished" => "2026-04-29T08:00:30Z",
                "results" => [
                  %{
                    "__typename" => "ReportComponentInvariantResults",
                    "componentId" => "c-units-offered",
                    "dataUrl" => "#{base}#{data_url_path}",
                    "dataLimit" => 1000
                  }
                ]
              }
            }
          }
        }

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      # Stub 2: signed-URL CDN endpoint returns raw market data (JSON)
      Bypass.expect(bypass, "GET", data_url_path, fn conn ->
        # Signed URLs typically have NO Authorization header — verify we don't leak
        auth = Plug.Conn.get_req_header(conn, "authorization")
        assert auth == [] or auth == nil

        market_data = %{
          "units" => [
            %{"id" => "u1", "price_per_m2" => 73_000, "location" => "Zeleneč"},
            %{"id" => "u2", "price_per_m2" => 76_000, "location" => "Mochov"},
            %{"id" => "u3", "price_per_m2" => 75_000, "location" => "Kostelec n.Č.l."}
          ]
        }

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(market_data))
      end)

      # Execute the full stack
      assert {:ok, result} = Reports.fetch(report_id)

      # Verify aggregated structure
      assert result.report_id == report_id
      assert result.run_id == "run-int-001"
      assert result.status == "SUCCEEDED"
      assert Map.has_key?(result.components, "c-units-offered")

      # Verify component data was fetched and parsed as JSON
      component = result.components["c-units-offered"]
      assert component.kind == :invariant
      assert %{format: :json, data: %{"units" => units}} = component.payload
      assert length(units) == 3
      assert Enum.any?(units, &(&1["price_per_m2"] == 73_000))

      # Verify cache was populated
      assert {:ok, ^result} = Cache.get(report_id)
    end

    test "propagates GraphQL errors from API to caller", %{bypass: bypass} do
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        response = %{
          "errors" => [%{"message" => "Permission denied", "path" => ["report"]}]
        }

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      assert {:error, {:graphql_errors, [%{"message" => "Permission denied"} | _]}} =
               Reports.fetch("rep-x")
    end

    test "returns :unauthorized when API rejects token", %{bypass: bypass} do
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        Plug.Conn.resp(conn, 401, "")
      end)

      assert {:error, :unauthorized} = Reports.fetch("rep-x")
    end

    test "returns :signed_url_expired when dataUrl returns 403", %{bypass: bypass, base: base} do
      report_id = "rep-expired"

      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        response = %{
          "data" => %{
            "report" => %{
              "id" => report_id,
              "lastRun" => %{
                "runId" => "run-x",
                "status" => "SUCCEEDED",
                "dateStarted" => "now",
                "dateFinished" => "now",
                "results" => [
                  %{
                    "__typename" => "ReportComponentInvariantResults",
                    "componentId" => "c1",
                    "dataUrl" => "#{base}/expired-data.json",
                    "dataLimit" => 1000
                  }
                ]
              }
            }
          }
        }

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      Bypass.expect(bypass, "GET", "/expired-data.json", fn conn ->
        Plug.Conn.resp(conn, 403, "expired")
      end)

      assert {:error, :signed_url_expired} = Reports.fetch(report_id)
    end

    test "returns :report_not_found when API returns nil report", %{bypass: bypass} do
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        response = %{"data" => %{"report" => nil}}

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      assert {:error, :report_not_found} = Reports.fetch("rep-missing")
    end

    test "returns :run_not_succeeded when lastRun.status is FAILED", %{bypass: bypass} do
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        response = %{
          "data" => %{
            "report" => %{
              "id" => "rep-failed",
              "lastRun" => %{
                "runId" => "r",
                "status" => "FAILED",
                "dateStarted" => "now",
                "dateFinished" => "now",
                "results" => []
              }
            }
          }
        }

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      assert {:error, {:run_not_succeeded, "FAILED"}} = Reports.fetch("rep-failed")
    end
  end

  describe "health/0 against bypass" do
    test "returns :ok when GraphQL endpoint responds with __schema", %{bypass: bypass} do
      Bypass.expect(bypass, "POST", "/graphql/", fn conn ->
        response = %{"data" => %{"__schema" => %{"queryType" => %{"name" => "Query"}}}}

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      assert :ok = Reports.health()
    end

    test "returns connection_error when bypass is down", %{bypass: bypass} do
      Bypass.down(bypass)
      assert {:error, {:connection_error, _}} = Reports.health()
    end
  end
end
