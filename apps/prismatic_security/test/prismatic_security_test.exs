defmodule PrismaticSecurityTest do
  use ExUnit.Case
  doctest PrismaticSecurity

  describe "version/0" do
    test "returns version string" do
      version = PrismaticSecurity.version()
      assert is_binary(version)
      assert String.match?(version, ~r/^\d+\.\d+\.\d+/)
    end
  end

  describe "health_check/0" do
    test "returns ok when system is healthy" do
      # Start the application for testing
      Application.ensure_all_started(:prismatic_security)

      assert PrismaticSecurity.health_check() == :ok
    end
  end

  describe "scan_repository/2" do
    test "handles non-existent repository path" do
      assert {:error, _reason} = PrismaticSecurity.scan_repository("/non/existent/path")
    end

    test "handles empty repository" do
      # Create temporary directory for testing
      temp_dir = System.tmp_dir!() |> Path.join("test_repo_#{:rand.uniform(1000)}")
      File.mkdir_p!(temp_dir)

      try do
        {:ok, result} = PrismaticSecurity.scan_repository(temp_dir)
        assert result.status == :pass
        assert result.summary.files_scanned == 0
      after
        File.rm_rf!(temp_dir)
      end
    end
  end
end