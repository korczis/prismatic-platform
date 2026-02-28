defmodule PrismaticWeb.Live.Routes.OsintRoutesTest do
  @moduledoc """
  Route mount tests for OSINT and intelligence pages.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @tag :skip_db
  test "GET /osint mounts successfully", %{conn: conn} do
    result = live(conn, "/osint")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/investigate mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/investigate")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/investigate/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/investigate/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/analyze mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/analyze")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/analyze types mount successfully", %{conn: conn} do
    types = ["email", "domain", "ip", "text", "phone", "social", "bulk"]

    for type <- types do
      result = live(conn, "/osint/analyze/#{type}")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for analyze type: #{type}"
    end
  end

  @tag :skip_db
  test "GET /osint/analyze/results/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/analyze/results/result-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/breach mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/breach")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/social mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/social")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/email mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/email")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/email/:email mounts with sample email", %{conn: conn} do
    result = live(conn, "/osint/email/test@example.com")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/darkweb mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/darkweb")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/darkweb sub-routes mount successfully", %{conn: conn} do
    sub_routes = ["monitoring", "threats", "marketplace", "credentials", "forums", "reports"]

    for sub <- sub_routes do
      result = live(conn, "/osint/darkweb/#{sub}/entity-1")

      assert match?({:ok, _, _}, result) or
               match?({:error, {:redirect, _}}, result) or
               match?({:error, {:live_redirect, _}}, result),
             "Failed for darkweb sub-route: #{sub}"
    end
  end

  @tag :skip_db
  test "GET /osint/czech-legal mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/czech-legal")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/czech-legal/results/:id mounts", %{conn: conn} do
    result = live(conn, "/osint/czech-legal/results/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/google-dorks mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/google-dorks")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/google-dorks/:slug mounts with sample slug", %{conn: conn} do
    result = live(conn, "/osint/google-dorks/site-enumeration")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/eu/providers mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/eu/providers")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/eu/providers/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/eu/providers/provider-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/graph mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/graph")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/graph/:investigation_id mounts", %{conn: conn} do
    result = live(conn, "/osint/graph/inv-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/link-analysis mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/link-analysis")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/link-analysis/:case_id mounts", %{conn: conn} do
    result = live(conn, "/osint/link-analysis/case-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/person/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/person/person-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/relationships/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/relationships/rel-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/timeline/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/timeline/timeline-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/cases mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/cases")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/cases/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/cases/case-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/runs/:id/progress mounts", %{conn: conn} do
    result = live(conn, "/osint/runs/run-1/progress")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/runs/:id/results mounts", %{conn: conn} do
    result = live(conn, "/osint/runs/run-1/results")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/reports mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/reports")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/reports/new mounts successfully", %{conn: conn} do
    result = live(conn, "/osint/reports/new")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/reports/:id mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/reports/report-1")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint/reports/:id/edit mounts with sample id", %{conn: conn} do
    result = live(conn, "/osint/reports/report-1/edit")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint-analytics mounts successfully", %{conn: conn} do
    result = live(conn, "/osint-analytics")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /osint-intelligence mounts successfully", %{conn: conn} do
    result = live(conn, "/osint-intelligence")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /czech-registries mounts successfully", %{conn: conn} do
    result = live(conn, "/czech-registries")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /czech-registries/:registry mounts with sample", %{conn: conn} do
    result = live(conn, "/czech-registries/ares")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /czech-crawler mounts successfully", %{conn: conn} do
    result = live(conn, "/czech-crawler")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end

  @tag :skip_db
  test "GET /czech-entities mounts successfully", %{conn: conn} do
    result = live(conn, "/czech-entities")

    assert match?({:ok, _, _}, result) or
             match?({:error, {:redirect, _}}, result) or
             match?({:error, {:live_redirect, _}}, result)
  end
end
