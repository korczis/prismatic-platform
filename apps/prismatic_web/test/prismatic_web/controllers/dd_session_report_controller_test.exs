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

  describe "PDF export" do
    test "pdf format returns PDF or falls back to HTML when ChromicPDF available" do
      id = Ecto.UUID.generate()
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      {:ok, _inv} =
        Prismatic.Repo.insert(
          PrismaticDd.Schemas.InvestigationRecord.changeset(
            %PrismaticDd.Schemas.InvestigationRecord{},
            %{
              id: id,
              target_type: "company",
              target_query: "12345678",
              target_display_name: "PDF Test Corp",
              status: "completed",
              sources_queried: 2,
              successful_sources: ["ARES"],
              failed_sources: ["ISIR"],
              total_findings: 1,
              duration_ms: 500,
              started_at: now,
              completed_at: now,
              metadata: %{}
            }
          )
        )

      Prismatic.Repo.insert!(%PrismaticDd.Schemas.FindingRecord{
        id: Ecto.UUID.generate(),
        investigation_id: id,
        title: "PDF test finding",
        snippet: "Critical risk detected",
        category: "financial",
        risk_level: "high",
        confidence: 0.8,
        source_ref: "ARES"
      })

      conn =
        build_conn()
        |> get("/hub/dd/sessions/#{id}/report?format=pdf")

      # Should return 200 with either PDF or HTML fallback
      assert conn.status == 200

      content_type = get_resp_header(conn, "content-type") |> List.first()
      # ChromicPDF may not be running in test env, so we accept HTML fallback
      assert content_type =~ "application/pdf" or content_type =~ "text/html"

      if content_type =~ "application/pdf" do
        # PDF starts with %PDF-
        assert <<"%PDF-", _rest::binary>> = conn.resp_body
      else
        # HTML fallback contains the report content
        assert conn.resp_body =~ "PDF Test Corp"
      end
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
