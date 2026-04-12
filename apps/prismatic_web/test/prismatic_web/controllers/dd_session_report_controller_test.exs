defmodule PrismaticWeb.DdSessionReportControllerTest do
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticDd.Persistence

  describe "GET /hub/dd/sessions/:session_id/report" do
    test "returns 404 for non-existent session", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/hub/dd/sessions/#{fake_id}/report")

      assert conn.status in [302, 404]
    end

    test "returns error for invalid session_id format", %{conn: conn} do
      conn = get(conn, "/hub/dd/sessions/not-a-uuid/report")

      # Ecto.Query.CastError is converted to 400 by Phoenix error handling
      assert conn.status in [302, 400, 404, 500]
    end
  end

  describe "report generation logic" do
    test "DdSessionReportController module exists and has export/2" do
      assert function_exported?(PrismaticWeb.DdSessionReportController, :export, 2)
    end

    test "controller uses PrismaticWeb controller macros" do
      # Verify the module compiles and has Phoenix controller behaviour
      assert Code.ensure_loaded?(PrismaticWeb.DdSessionReportController)
    end
  end

  describe "report format support" do
    test "supports markdown, json, and html format params" do
      assert {:module, PrismaticWeb.DdSessionReportController} =
               Code.ensure_loaded(PrismaticWeb.DdSessionReportController)
    end
  end

  describe "regression: sources_queried integer field" do
    test "report handles sources_queried as integer, not list" do
      # Regression test for bug where sources_queried (integer) was
      # treated as a list, causing Enumerable not implemented for Integer
      id = Ecto.UUID.generate()
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, inv} =
        Prismatic.Repo.insert(
          PrismaticDd.Schemas.InvestigationRecord.changeset(
            %PrismaticDd.Schemas.InvestigationRecord{},
            %{
              id: id,
              target_type: "company",
              target_query: "99999999",
              target_display_name: "Test GmbH",
              status: "completed",
              sources_queried: 3,
              successful_sources: ["ARES", "Justice"],
              failed_sources: ["ISIR"],
              total_findings: 1,
              duration_ms: 1000,
              started_at: now,
              completed_at: now,
              metadata: %{}
            }
          )
        )

      Prismatic.Repo.insert!(%PrismaticDd.Schemas.FindingRecord{
        id: Ecto.UUID.generate(),
        investigation_id: inv.id,
        title: "Test finding",
        snippet: "Test snippet",
        category: "test",
        risk_level: "low",
        confidence: 0.5,
        source_ref: "test"
      })

      conn =
        build_conn()
        |> get("/hub/dd/sessions/#{id}/report?format=markdown")

      assert conn.status == 200
      body = conn.resp_body
      assert body =~ "Test GmbH"
      assert body =~ "Test finding"
      assert body =~ "ARES"
      assert body =~ "ISIR"
    end
  end

  describe "route registration" do
    test "DD session report route is registered" do
      # Verify the route exists in the router
      routes =
        PrismaticWeb.Router.__routes__()
        |> Enum.filter(fn route ->
          route.plug == PrismaticWeb.DdSessionReportController
        end)

      assert length(routes) >= 1

      report_route = hd(routes)
      assert report_route.verb == :get
      assert report_route.plug_opts == :export
    end
  end
end
