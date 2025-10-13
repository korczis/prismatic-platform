defmodule PrismaticWeb.McpControllerRoutesTest do
  use PrismaticWeb.ConnCase, async: true

  describe "POST /mcp/diag/routes_snapshot" do
    test "returns routes snapshot using BEAM introspection", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_snapshot")

      assert %{"status" => "success", "data" => data} = json_response(conn, 200)
      assert Map.has_key?(data, "generated_at")
      assert Map.has_key?(data, "total_routes")
      assert Map.has_key?(data, "routes")

      # Verify it's using BEAM introspection (should have many routes)
      assert data["total_routes"] > 100

      # Verify routes structure
      assert is_list(data["routes"])
      [first_route | _] = data["routes"]
      assert Map.has_key?(first_route, "verb")
      assert Map.has_key?(first_route, "path")
      assert Map.has_key?(first_route, "controller")
      assert Map.has_key?(first_route, "action")
      assert Map.has_key?(first_route, "helper")
    end

    test "routes are sorted by path", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_snapshot")

      %{"data" => %{"routes" => routes}} = json_response(conn, 200)

      paths = Enum.map(routes, & &1["path"])
      assert paths == Enum.sort(paths)
    end

    test "saves diagnostic file", %{conn: conn} do
      post(conn, ~p"/mcp/diag/routes_snapshot")

      # Check that diagnostic file was saved
      assert File.exists?("tmp/diag")

      # Find the most recent routes_snapshot file
      files = Path.wildcard("tmp/diag/routes_snapshot-*.json")
      assert length(files) > 0
    end
  end

  describe "POST /mcp/diag/routes_coverage" do
    test "returns coverage analysis using BEAM introspection", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_coverage")

      assert %{"status" => "success", "data" => data} = json_response(conn, 200)
      assert Map.has_key?(data, "total_routes")
      assert Map.has_key?(data, "covered_routes")
      assert Map.has_key?(data, "uncovered_routes")
      assert Map.has_key?(data, "coverage_percentage")
      assert Map.has_key?(data, "routes")
      assert Map.has_key?(data, "missing_tests")
      assert Map.has_key?(data, "generated_at")
    end

    test "coverage data is accurate", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_coverage")

      %{"data" => data} = json_response(conn, 200)

      # Verify math is correct
      total = data["total_routes"]
      covered = data["covered_routes"]
      uncovered = data["uncovered_routes"]

      assert total == covered + uncovered

      # Verify percentage calculation
      expected_percentage = Float.round(covered / total * 100, 2)
      assert data["coverage_percentage"] == expected_percentage
    end

    test "routes have test coverage flags", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_coverage")

      %{"data" => %{"routes" => routes}} = json_response(conn, 200)

      # All routes should have has_test field
      Enum.each(routes, fn route ->
        assert Map.has_key?(route, "has_test")
        assert is_boolean(route["has_test"])
      end)
    end

    test "missing_tests matches uncovered count", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_coverage")

      %{"data" => data} = json_response(conn, 200)

      assert length(data["missing_tests"]) == data["uncovered_routes"]
    end

    test "saves diagnostic file", %{conn: conn} do
      post(conn, ~p"/mcp/diag/routes_coverage")

      # Check that diagnostic file was saved
      files = Path.wildcard("tmp/diag/routes_coverage-*.json")
      assert length(files) > 0
    end
  end

  describe "POST /mcp/diag/routes_scaffold" do
    test "returns scaffold info without generating files via HTTP", %{conn: conn} do
      conn = post(conn, ~p"/mcp/diag/routes_scaffold")

      assert %{"status" => "success", "data" => data} = json_response(conn, 200)
      assert Map.has_key?(data, "message")
      assert Map.has_key?(data, "uncovered_routes")
      assert Map.has_key?(data, "missing_tests")
      assert Map.has_key?(data, "note")

      # Verify message indicates CLI usage
      assert data["message"] =~ "CLI task"
      assert data["note"] =~ "HTTP endpoint provides analysis only"
    end

    test "uncovered routes count matches coverage data", %{conn: conn} do
      # Get coverage data
      coverage_conn = post(conn, ~p"/mcp/diag/routes_coverage")
      %{"data" => coverage_data} = json_response(coverage_conn, 200)

      # Get scaffold data
      scaffold_conn = post(conn, ~p"/mcp/diag/routes_scaffold")
      %{"data" => scaffold_data} = json_response(scaffold_conn, 200)

      # Should match
      assert scaffold_data["uncovered_routes"] == coverage_data["uncovered_routes"]
      assert length(scaffold_data["missing_tests"]) == length(coverage_data["missing_tests"])
    end

    test "saves diagnostic file", %{conn: conn} do
      post(conn, ~p"/mcp/diag/routes_scaffold")

      # Check that diagnostic file was saved
      files = Path.wildcard("tmp/diag/routes_scaffold-*.json")
      assert length(files) > 0
    end
  end

  describe "BEAM introspection integration" do
    test "all endpoints use Phoenix.Router.routes/1 directly", %{conn: conn} do
      # This test verifies that we're using BEAM introspection
      # by checking response times are fast (no Mix task spawning)

      # routes_snapshot
      {time1, _} =
        :timer.tc(fn ->
          post(conn, ~p"/mcp/diag/routes_snapshot")
        end)

      # Should be < 500ms (previously timed out at 10s)
      # microseconds
      assert time1 < 500_000

      # routes_coverage
      {time2, _} =
        :timer.tc(fn ->
          post(conn, ~p"/mcp/diag/routes_coverage")
        end)

      # Should be < 2s (filesystem analysis included)
      # microseconds
      assert time2 < 2_000_000

      # routes_scaffold
      {time3, _} =
        :timer.tc(fn ->
          post(conn, ~p"/mcp/diag/routes_scaffold")
        end)

      # Should be < 2s
      # microseconds
      assert time3 < 2_000_000
    end
  end

  describe "diagnostic file management" do
    test "diagnostic files are saved with timestamps", %{conn: conn} do
      # Clear existing files
      File.rm_rf!("tmp/diag")

      # Call all three endpoints
      post(conn, ~p"/mcp/diag/routes_snapshot")
      post(conn, ~p"/mcp/diag/routes_coverage")
      post(conn, ~p"/mcp/diag/routes_scaffold")

      # Verify files exist
      assert File.exists?("tmp/diag")

      snapshot_files = Path.wildcard("tmp/diag/routes_snapshot-*.json")
      coverage_files = Path.wildcard("tmp/diag/routes_coverage-*.json")
      scaffold_files = Path.wildcard("tmp/diag/routes_scaffold-*.json")

      assert length(snapshot_files) >= 1
      assert length(coverage_files) >= 1
      assert length(scaffold_files) >= 1
    end

    test "diagnostic files contain valid JSON", %{conn: conn} do
      post(conn, ~p"/mcp/diag/routes_snapshot")

      [file | _] = Path.wildcard("tmp/diag/routes_snapshot-*.json")
      {:ok, content} = File.read(file)
      {:ok, _data} = Jason.decode(content)
    end
  end
end
