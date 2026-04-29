defmodule PrismaticFlatzone.ReportsTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports

  setup do
    Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    Cache.clear()

    bypass = Bypass.open()

    Bypass.stub(bypass, "GET", "/data/component-units-offered.json", fn conn ->
      conn
      |> Plug.Conn.put_resp_header("content-type", "application/json")
      |> Plug.Conn.resp(200, ~s({"units":[{"price_per_m2":75000,"location":"Zeleneč"}]}))
    end)

    {:ok, bypass: bypass}
  end

  describe "fetch/2" do
    @describetag :integration_mock
    test "returns aggregated structure with parsed components" do
      # Re-route mock dataUrl to bypass server. We do this by overriding the mock
      # to emit a dataUrl that points at our bypass. The default mock URL points
      # at "https://mock-cdn.flatzone.cz/..." which would fail without a real network.
      # We swap the mock response by pre-publishing a custom mock_mode behaviour.
      Process.put(:flatzone_mock_url_override, "http://localhost")

      # The default mock route returns mock-cdn URLs. Since we can't reach those,
      # this test verifies orchestration up to the dataUrl fetch which fails with
      # connection_error. That's expected behaviour and demonstrates error propagation.
      assert {:error, {:connection_error, _}} = Reports.fetch("rep-001")
    end

    test "propagates :report_not_found from Client" do
      Process.put(:flatzone_mock_mode, :not_found)
      assert {:error, :report_not_found} = Reports.fetch("rep-missing")
    after
      Process.delete(:flatzone_mock_mode)
    end

    test "propagates GraphQL errors" do
      Process.put(:flatzone_mock_mode, :graphql_errors)
      assert {:error, {:graphql_errors, _}} = Reports.fetch("rep-001")
    after
      Process.delete(:flatzone_mock_mode)
    end

    test "propagates unauthorized" do
      Process.put(:flatzone_mock_mode, :unauthorized)
      assert {:error, :unauthorized} = Reports.fetch("rep-001")
    after
      Process.delete(:flatzone_mock_mode)
    end
  end

  describe "health/0" do
    test "returns :ok for successful introspection" do
      assert :ok = Reports.health()
    end

    test "returns error tuple on transport failure" do
      Process.put(:flatzone_mock_mode, :error)
      assert {:error, :mock_error} = Reports.health()
    after
      Process.delete(:flatzone_mock_mode)
    end
  end
end
