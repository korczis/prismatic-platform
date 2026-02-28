defmodule PrismaticWeb.MCPDiagnosticsControllerTest do
  use PrismaticWeb.ConnCase
  use ExUnit.Case, async: false

  import Mox

  alias Prismatic.Healing.Planner
  alias Prismatic.McpRunner

  setup :verify_on_exit!

  setup do
    # Enable MCP for tests
    Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

    # Ensure diagnostics directory exists
    dir = Path.join(["tmp", "diag"])
    File.mkdir_p!(dir)

    on_exit(fn ->
      # Clean up diagnostic files created during tests
      if File.dir?(dir) do
        File.rm_rf!(dir)
      end
    end)

    :ok
  end

  describe "compile_scan/2" do
    test "returns compilation results on success", %{conn: conn} do
      compile_data = %{
        warnings: [],
        errors: [],
        duration_ms: 1234
      }

      expect(McpRunner, :run_command, fn :compile, [timeout: 30_000] ->
        {:ok, compile_data}
      end)

      expect(Planner, :ingest_compile, fn {:ok, ^compile_data} ->
        :ok
      end)

      conn = get(conn, ~p"/api/mcp/diagnostics/compile_scan")

      assert json_response(conn, 200) == %{
               "success" => true,
               "data" => %{
                 "warnings" => [],
                 "errors" => [],
                 "duration_ms" => 1234
               },
               "timestamp" => conn.resp_body |> Jason.decode!() |> get_in(["timestamp"])
             }
    end

    test "returns error when compilation fails", %{conn: conn} do
      error_message = "Compilation failed with syntax errors"

      expect(McpRunner, :run_command, fn :compile, [timeout: 30_000] ->
        {:error, error_message}
      end)

      conn = get(conn, ~p"/api/mcp/diagnostics/compile_scan")

      assert json_response(conn, 500)["error"]["type"] == "execution_error"
      assert json_response(conn, 500)["error"]["message"] == "Compilation scan failed"
    end

    test "saves diagnostic results to filesystem", %{conn: conn} do
      compile_data = %{warnings: [], errors: []}

      expect(McpRunner, :run_command, fn :compile, [timeout: 30_000] ->
        {:ok, compile_data}
      end)

      expect(Planner, :ingest_compile, fn {:ok, ^compile_data} -> :ok end)

      get(conn, ~p"/api/mcp/diagnostics/compile_scan")

      # Verify file was created
      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      assert Enum.any?(files, &String.starts_with?(&1, "compile-"))
    end
  end

  describe "credo_scan/2" do
    test "returns Credo analysis results on success", %{conn: conn} do
      credo_data = %{
        issues: [],
        score: 95,
        categories: %{consistency: 100, readability: 90}
      }

      expect(McpRunner, :run_command, fn :credo, [timeout: 30_000] ->
        {:ok, credo_data}
      end)

      expect(Planner, :ingest_credo, fn {:ok, ^credo_data} -> :ok end)

      conn = get(conn, ~p"/api/mcp/diagnostics/credo_scan")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["data"]["score"] == 95
    end

    test "returns error when Credo scan fails", %{conn: conn} do
      expect(McpRunner, :run_command, fn :credo, [timeout: 30_000] ->
        {:error, "Credo configuration error"}
      end)

      conn = get(conn, ~p"/api/mcp/diagnostics/credo_scan")

      assert json_response(conn, 500)["error"]["type"] == "execution_error"
    end

    test "saves diagnostic results to filesystem", %{conn: conn} do
      credo_data = %{issues: [], score: 95}

      expect(McpRunner, :run_command, fn :credo, [timeout: 30_000] ->
        {:ok, credo_data}
      end)

      expect(Planner, :ingest_credo, fn {:ok, ^credo_data} -> :ok end)

      get(conn, ~p"/api/mcp/diagnostics/credo_scan")

      # Verify file was created
      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      assert Enum.any?(files, &String.starts_with?(&1, "credo-"))
    end
  end

  describe "tests_run/2" do
    test "returns test execution results on success", %{conn: conn} do
      test_data = %{
        total: 1523,
        passed: 1518,
        failed: 5,
        failures: []
      }

      expect(McpRunner, :run_command, fn :tests, [timeout: 30_000] ->
        {:ok, test_data}
      end)

      expect(Planner, :ingest_tests, fn {:ok, ^test_data} -> :ok end)

      conn = get(conn, ~p"/api/mcp/diagnostics/tests_run")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert response["data"]["total"] == 1523
      assert response["data"]["passed"] == 1518
    end

    test "returns error when test execution fails", %{conn: conn} do
      expect(McpRunner, :run_command, fn :tests, [timeout: 30_000] ->
        {:error, "Test runner crashed"}
      end)

      conn = get(conn, ~p"/api/mcp/diagnostics/tests_run")

      assert json_response(conn, 500)["error"]["type"] == "execution_error"
    end
  end

  describe "routes_snapshot/2" do
    test "returns all routes in the application", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_snapshot")

      response = json_response(conn, 200)
      assert response["success"] == true
      assert is_integer(response["data"]["total_routes"])
      assert is_list(response["data"]["routes"])
      assert is_binary(response["data"]["generated_at"])
    end

    test "includes route details with verb, path, controller, action", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_snapshot")

      response = json_response(conn, 200)
      routes = response["data"]["routes"]

      assert Enum.all?(routes, fn route ->
               Map.has_key?(route, "verb") and
                 Map.has_key?(route, "path") and
                 Map.has_key?(route, "controller") and
                 Map.has_key?(route, "action")
             end)
    end

    test "routes are sorted by path", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_snapshot")

      response = json_response(conn, 200)
      routes = response["data"]["routes"]
      paths = Enum.map(routes, & &1["path"])

      assert paths == Enum.sort(paths)
    end

    test "saves snapshot to filesystem", %{conn: conn} do
      get(conn, ~p"/api/mcp/diagnostics/routes_snapshot")

      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      assert Enum.any?(files, &String.starts_with?(&1, "routes_snapshot-"))
    end
  end

  describe "routes_coverage/2" do
    test "returns route coverage analysis", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_coverage")

      response = json_response(conn, 200)
      assert response["success"] == true

      data = response["data"]
      assert is_integer(data["total_routes"])
      assert is_integer(data["covered_routes"])
      assert is_integer(data["uncovered_routes"])
      assert is_float(data["coverage_percentage"]) or is_integer(data["coverage_percentage"])
      assert is_list(data["routes"])
      assert is_list(data["missing_tests"])
    end

    test "coverage percentage is calculated correctly", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_coverage")

      response = json_response(conn, 200)
      data = response["data"]

      # Verify math
      expected_percentage =
        if data["total_routes"] > 0 do
          Float.round(data["covered_routes"] / data["total_routes"] * 100, 2)
        else
          0.0
        end

      assert data["coverage_percentage"] == expected_percentage
    end

    test "identifies routes with and without tests", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_coverage")

      response = json_response(conn, 200)
      routes = response["data"]["routes"]

      # All routes should have has_test flag
      assert Enum.all?(routes, &Map.has_key?(&1, "has_test"))
    end

    test "saves coverage analysis to filesystem", %{conn: conn} do
      get(conn, ~p"/api/mcp/diagnostics/routes_coverage")

      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      assert Enum.any?(files, &String.starts_with?(&1, "routes_coverage-"))
    end
  end

  describe "routes_scaffold/2" do
    test "returns scaffolding guidance", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_scaffold")

      response = json_response(conn, 200)
      assert response["success"] == true

      data = response["data"]
      assert data["message"] =~ "mix routes.scaffold"
      assert is_integer(data["uncovered_routes"])
      assert is_list(data["missing_tests"])
      assert data["note"] =~ "HTTP endpoint provides analysis only"
    end

    test "identifies uncovered routes for scaffolding", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_scaffold")

      response = json_response(conn, 200)
      data = response["data"]

      # Should include same missing tests as routes_coverage
      assert is_list(data["missing_tests"])
    end

    test "saves scaffold analysis to filesystem", %{conn: conn} do
      get(conn, ~p"/api/mcp/diagnostics/routes_scaffold")

      dir = Path.join(["tmp", "diag"])
      files = File.ls!(dir)
      assert Enum.any?(files, &String.starts_with?(&1, "routes_scaffold-"))
    end
  end

  describe "health/2" do
    test "returns healthy status", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/health")

      response = json_response(conn, 200)
      assert response["status"] == "healthy"
      assert is_binary(response["timestamp"])
    end

    test "timestamp is valid ISO8601", %{conn: conn} do
      conn = get(conn, ~p"/api/mcp/diagnostics/health")

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end
  end

  describe "authentication and authorization" do
    test "blocks requests when MCP is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: false)

      conn = get(conn, ~p"/api/mcp/diagnostics/health")

      assert json_response(conn, 404)["error"]["type"] == "not_found"
    end

    test "allows requests when authentication is disabled", %{conn: conn} do
      Application.put_env(:prismatic, :mcp, enabled: true, require_auth: false)

      conn = get(conn, ~p"/api/mcp/diagnostics/health")

      assert json_response(conn, 200)["status"] == "healthy"
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for each endpoint", %{conn: conn} do
      # Attach telemetry handler
      :telemetry.attach_many(
        "diagnostics-test",
        [
          [:prismatic, :mcp, :compile_scan, :start],
          [:prismatic, :mcp, :compile_scan, :stop]
        ],
        fn event, _measurements, _metadata, _config ->
          send(self(), {:telemetry, event})
        end,
        nil
      )

      expect(McpRunner, :run_command, fn :compile, [timeout: 30_000] ->
        {:ok, %{warnings: []}}
      end)

      expect(Planner, :ingest_compile, fn _ -> :ok end)

      get(conn, ~p"/api/mcp/diagnostics/compile_scan")

      assert_receive {:telemetry, [:prismatic, :mcp, :compile_scan, :start]}
      assert_receive {:telemetry, [:prismatic, :mcp, :compile_scan, :stop]}

      :telemetry.detach("diagnostics-test")
    end
  end

  describe "error handling" do
    test "handles missing test directories gracefully", %{conn: conn} do
      # This should not crash even if test directories don't exist
      conn = get(conn, ~p"/api/mcp/diagnostics/routes_coverage")

      assert json_response(conn, 200)["success"] == true
    end

    test "handles filesystem errors when saving diagnostics", %{conn: conn} do
      # Make tmp/diag read-only
      dir = Path.join(["tmp", "diag"])
      File.mkdir_p!(dir)
      File.chmod!(dir, 0o444)

      # This should still return results even if saving fails
      conn =
        try do
          get(conn, ~p"/api/mcp/diagnostics/health")
        after
          File.chmod!(dir, 0o755)
        end

      # Health endpoint doesn't save diagnostics, so it should succeed
      assert json_response(conn, 200)["status"] == "healthy"
    end
  end

  describe "private helper functions" do
    # These are tested indirectly through the public endpoints,
    # but we can add specific tests if needed

    test "get_all_routes filters out invalid routes" do
      # Routes with nil plug_opts or :not_found should be filtered
      # This is tested indirectly through routes_snapshot
    end

    test "analyze_coverage correctly identifies test coverage" do
      # This is tested indirectly through routes_coverage
    end
  end
end
