defmodule PrismaticSecurity.Regression.GenServerDependenciesTest do
  @moduledoc """
  Regression test for PrismaticSecurity GenServer dependencies.

  This test ensures that the health_check/0 function properly handles
  missing GenServers and that the scanner correctly handles non-existent
  repository paths.

  Bug Fixed: health_check/0 expects AlertManager and ComplianceReporter
  GenServers running but they're not started in test setup.

  Date Fixed: 2026-02-28
  """
  use ExUnit.Case

  describe "regression: GenServer dependencies" do
    test "health_check works with properly started GenServers" do
      # Start the application
      Application.ensure_all_started(:prismatic_security)

      # Ensure GenServers are running
      unless GenServer.whereis(PrismaticSecurity.AlertManager) do
        start_supervised!(PrismaticSecurity.AlertManager)
      end

      unless GenServer.whereis(PrismaticSecurity.ComplianceReporter) do
        start_supervised!(PrismaticSecurity.ComplianceReporter)
      end

      # This should not fail anymore
      assert PrismaticSecurity.health_check() == :ok
    end

    test "scan_repository returns error for non-existent paths" do
      # This should return an error, not a successful scan
      assert {:error, "Repository path does not exist: /non/existent/path"} =
               PrismaticSecurity.scan_repository("/non/existent/path")
    end

    test "scan_repository returns :safe status for empty directories" do
      # Create temporary directory for testing
      temp_dir = System.tmp_dir!() |> Path.join("test_repo_#{:rand.uniform(1000)}")
      File.mkdir_p!(temp_dir)

      try do
        {:ok, result} = PrismaticSecurity.scan_repository(temp_dir)
        assert result.status == :safe
        assert result.scanned_files == 0
      after
        File.rm_rf!(temp_dir)
      end
    end
  end
end