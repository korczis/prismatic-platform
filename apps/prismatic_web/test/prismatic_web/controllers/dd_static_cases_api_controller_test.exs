defmodule PrismaticWeb.DdStaticCasesApiControllerTest do
  @moduledoc """
  Tests for the canonical static-cases REST API.

  Routes under test:
  - GET /api/v1/dd/static-cases — list of all 6 cases (canonical summaries)
  - GET /api/v1/dd/static-cases/:slug — single canonical map for one case

  Loadbearing assertions:
  - All 6 cases listed in `cases/index.yaml` appear in the index response
  - The kellner case (real data, :static_manifest) returns expected source_format
  - The REDACTED case (stub) returns :stub_manifest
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
      assert count >= 6, "expected at least 6 static cases, got #{count}"
    end

    test "lists kellner-cluster as :static_manifest", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases")
      %{"data" => data} = json_response(conn, 200)

      kellner = Enum.find(data, &(&1["slug"] == "2026-04-28-kellner-cluster-amalar"))

      assert kellner, "expected kellner case in list"
      assert kellner["source_format"] == "static_manifest"
      assert "uhnw" in kellner["tags"]
    end

    test "lists REDACTED as :stub_manifest", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases")
      %{"data" => data} = json_response(conn, 200)

      REDACTED = Enum.find(data, &(&1["slug"] == "2026-03-07-REDACTED-background-investigation"))

      assert REDACTED, "expected REDACTED case in list"
      assert REDACTED["source_format"] == "stub_manifest"
      assert REDACTED["status"] == "research_only"
    end
  end

  describe "GET /api/v1/dd/static-cases/:slug" do
    test "returns canonical map for kellner with migration_metadata", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/2026-04-28-kellner-cluster-amalar")

      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert data["case_id"] == "2026-04-28-kellner-cluster-amalar"
      assert data["schema_version"] == "1.0"
      assert data["subject"]["type"] == "cluster"

      assert is_map(data["migration_metadata"])
      assert data["migration_metadata"]["schema_version"] == "1.0"
      assert is_list(data["migration_metadata"]["unsupported_legacy_fields"])
    end

    test "returns canonical map for AK REDACTED with normalized Czech keys", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/dd/static-cases/DD-AK-REDACTED-Brno-2026-05-03")

      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert data["subject"]["address"] =~ "Kobližná"
      assert data["subject"]["court_file"] == "C 121872 KS Brno"
      assert data["subject"]["data_box_id"] == "s6r9vfn"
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
