defmodule PrismaticWeb.Live.Routes.EnterpriseRoutesTest do
  @moduledoc """
  Route mount tests for enterprise pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /enterprise mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/consolidation mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/consolidation")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/financial mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/financial")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/financial/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/enterprise/financial/fin-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/revenue mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/revenue")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/revenue/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/enterprise/revenue/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/revenue sub-resources mount", %{conn: conn} do
    paths = [
      "/enterprise/revenue/streams/stream-1",
      "/enterprise/revenue/metrics/metric-1",
      "/enterprise/revenue/forecasts/forecast-1",
      "/enterprise/revenue/cohorts/cohort-1",
      "/enterprise/revenue/channels/channel-1"
    ]

    for path <- paths do
      result = live(conn, path)

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for path: #{path}"
    end
  end

  @tag :skip_db
  test "GET /enterprise/risk mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/risk")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/risk/:tab mounts with sample tab", %{conn: conn} do
    result = live(conn, "/enterprise/risk/overview")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/market mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/market")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise/market sub-resources mount", %{conn: conn} do
    paths = [
      "/enterprise/market/segments/segment-1",
      "/enterprise/market/competitors/competitor-1",
      "/enterprise/market/trends/trend-1",
      "/enterprise/market/regions/region-1",
      "/enterprise/market/analysis/swot"
    ]

    for path <- paths do
      result = live(conn, path)

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for path: #{path}"
    end
  end

  @tag :skip_db
  test "GET /enterprise/dependencies mounts successfully", %{conn: conn} do
    result = live(conn, "/enterprise/dependencies")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /enterprise-intelligence/:target mounts", %{conn: conn} do
    result = live(conn, "/enterprise-intelligence/acme-corp")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /financial-intelligence/:target mounts", %{conn: conn} do
    result = live(conn, "/financial-intelligence/acme-corp")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
