defmodule PrismaticWeb.DdStaticCasesApiControllerTest do
  @moduledoc """
  Tests for the canonical static-cases REST API.

  Routes under test:
  - GET /api/v1/dd/static-cases — list of public cases (canonical summaries)
  - GET /api/v1/dd/static-cases/:slug — single canonical map for one case

  Loadbearing assertions:
  - Both anonymised fixture cases (`apps/prismatic_dd/test/fixtures/cases`, the test-env
    `:dd_cases_root`) appear in the index response; real cases are never committed
  - The full fixture returns :static_manifest, the research-only fixture :stub_manifest
  - 404 for non-existent slug; 400 for unsafe slug (path traversal protection)
  - The single-case response carries the canonical migration_metadata block
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /api/v1/dd/static-cases" do
    test "returns 200 with envelope + non-empty data array", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases")

      assert %{"ok" => true, "data" => data, "count" => count} = json_response(conn, 200)
      assert is_list(data)
      assert count == length(data)
      assert count == 2, "expected the 2 fixture cases, got #{count}"
    end

    test "lists the full fixture as :static_manifest", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases")
      %{"data" => data} = json_response(conn, 200)

      full = Enum.find(data, &(&1["slug"] == "DD-EXAMPLE-Advokatni-Brno-2026-01-15"))

      assert full, "expected the full fixture case in list"
      assert full["source_format"] == "static_manifest"
    end

    test "lists the research-only fixture as :stub_manifest", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases")
      %{"data" => data} = json_response(conn, 200)

      stub = Enum.find(data, &(&1["slug"] == "2026-01-20-example-person-background-investigation"))

      assert stub, "expected the stub fixture case in list"
      assert stub["source_format"] == "stub_manifest"
      assert stub["status"] == "research_only"
    end
  end

  describe "GET /api/v1/dd/static-cases/:slug" do
    test "returns canonical map for the full fixture with migration_metadata", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/DD-EXAMPLE-Advokatni-Brno-2026-01-15")

      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert data["case_id"] == "DD-EXAMPLE-Advokatni-Brno-2026-01-15"
      assert data["schema_version"] == "1.0"

      assert is_map(data["migration_metadata"])
      assert data["migration_metadata"]["schema_version"] == "1.0"
      assert is_list(data["migration_metadata"]["unsupported_legacy_fields"])
    end

    test "returns canonical map for the full fixture with normalized Czech keys", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/DD-EXAMPLE-Advokatni-Brno-2026-01-15")

      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert data["subject"]["address"] =~ "Testovací"
      assert data["subject"]["court_file"] == "C 000001 KS Brno"
      assert data["subject"]["data_box_id"] == "abc1234"
      assert data["risk_level"] == "low"
      assert data["risk_score"] == 6.4
      assert data["verdict"] == "GREEN_WITH_CONDITIONS"
    end

    test "returns 404 for non-existent slug", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/no-such-case-slug")

      assert %{"ok" => false, "error" => "case_not_found"} = json_response(conn, 404)
    end

    test "rejects unsafe slug with 400", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/..%2Fetc%2Fpasswd")

      assert json_response(conn, 400)["ok"] == false
    end
  end
end
