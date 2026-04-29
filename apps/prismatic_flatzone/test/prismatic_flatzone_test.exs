defmodule PrismaticFlatzoneTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Cache

  setup do
    Cache.clear()
    :ok
  end

  describe "get_cached/1" do
    test "returns :not_cached when entry missing" do
      assert {:error, :not_cached} = PrismaticFlatzone.get_cached("missing-report")
    end

    test "returns cached data when present and within TTL" do
      Cache.put("report-001", %{rows: [%{price: 1}]}, 60_000)
      assert {:ok, %{rows: [%{price: 1}]}} = PrismaticFlatzone.get_cached("report-001")
    end
  end

  describe "fetch/1" do
    test "delegates to Reports.fetch/2 (with mock client)" do
      Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
      Process.put(:flatzone_mock_mode, :not_found)
      assert {:error, :report_not_found} = PrismaticFlatzone.fetch("missing")
    after
      Process.delete(:flatzone_mock_mode)
    end
  end

  describe "health/0" do
    test "returns :ok with mock client introspection" do
      Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
      assert :ok = PrismaticFlatzone.health()
    end
  end
end
