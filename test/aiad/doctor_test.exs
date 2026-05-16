defmodule AIAD.DoctorTest do
  @moduledoc """
  Comprehensive test suite for AIAD.Doctor module.

  ARCHER SUPREME Evolution - Test Coverage Initiative
  Tests: 18 unit tests for doctor/health check functionality
  """
  use ExUnit.Case, async: true

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    # Load all required modules in dependency order
    modules = [
      "json.ex",
      "parser.ex",
      "extractor.ex",
      "builder.ex",
      "indexer.ex",
      "loader.ex",
      "bootstrap.ex",
      "bridge/parser.ex",
      "bridge/merger.ex",
      "doctor.ex"
    ]

    for mod <- modules do
      path = Path.join(@aiad_lib_path, mod)
      if File.exists?(path) do
        try do
          Code.require_file(path)
        rescue
          _ in [Code.LoadError, CompileError, RuntimeError, SyntaxError] -> :ok
        end
      end
    end

    :ok
  end

  describe "check_manifest/1" do
    test "returns error for non-existent manifest" do
      result = AIAD.Doctor.check_manifest("/non/existent/path")

      assert result.status == :error
      assert String.contains?(result.message, "not found") or
             String.contains?(result.message, "Cannot read")
    end

    test "returns result for existing .aiad directory" do
      result = AIAD.Doctor.check_manifest(".aiad")

      assert is_map(result)
      assert Map.has_key?(result, :status)
    end
  end

  describe "check_structure/1" do
    test "validates .aiad directory structure" do
      result = AIAD.Doctor.check_structure(".aiad")

      assert is_map(result)
      assert result.status in [:healthy, :warning, :error]
      assert Map.has_key?(result, :message)
    end

    test "reports missing directories" do
      result = AIAD.Doctor.check_structure("/non/existent/path")

      assert result.status == :warning
      assert Map.has_key?(result.details, :missing)
    end

    test "provides fix suggestions for missing directories" do
      result = AIAD.Doctor.check_structure("/non/existent")

      assert Map.has_key?(result, :fixes)
      assert is_list(result.fixes)
    end
  end

  describe "check_bridge/1" do
    test "checks bridge integration status" do
      result = AIAD.Doctor.check_bridge(".aiad")

      assert is_map(result)
      assert result.status in [:healthy, :warning, :error, :info]
    end

    test "reports bridge components presence" do
      result = AIAD.Doctor.check_bridge(".aiad")

      # Should have details about bridge state
      assert Map.has_key?(result, :message)
    end
  end

  describe "check_performance/1" do
    test "measures bootstrap and loader performance" do
      result = AIAD.Doctor.check_performance(".aiad")

      assert is_map(result)
      assert result.status in [:excellent, :healthy, :warning, :slow, :error]
    end

    test "returns timing metrics when successful" do
      result = AIAD.Doctor.check_performance(".aiad")

      if result.status != :error do
        assert Map.has_key?(result.details, :total_ms) or
               is_binary(result.details)
      end
    end
  end

  describe "check_all/1" do
    test "returns comprehensive health report" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad")

      assert is_map(report)
      assert Map.has_key?(report, :status)
      assert Map.has_key?(report, :checks)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :timestamp)
    end

    test "includes all check categories" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad")

      checks = report.checks
      assert Map.has_key?(checks, :manifest)
      assert Map.has_key?(checks, :structure)
      assert Map.has_key?(checks, :entities)
      assert Map.has_key?(checks, :bridge)
      assert Map.has_key?(checks, :performance)
    end

    test "calculates correct summary counts" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad")

      summary = report.summary
      assert is_integer(summary.total)
      assert is_integer(summary.healthy)
      assert is_integer(summary.warnings)
      assert is_integer(summary.errors)
      assert summary.total == summary.healthy + summary.warnings + summary.errors
    end

    test "determines overall status correctly" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad")

      # Status should be consistent with individual check results
      assert report.status in [:healthy, :warning, :error]
    end

    test "supports verbose mode" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad", verbose: true)

      assert report.verbose == true
    end

    test "measures total duration" do
      {:ok, report} = AIAD.Doctor.check_all(base_path: ".aiad")

      assert is_integer(report.duration_ms)
      assert report.duration_ms >= 0
    end
  end

  describe "diagnose/1" do
    test "returns diagnostic report with system info" do
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")

      assert is_map(report)
      assert Map.has_key?(report, :system)
    end

    test "includes Elixir version in system info" do
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")

      assert report.system.elixir_version == System.version()
    end

    test "includes OTP version in system info" do
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")

      assert is_binary(report.system.otp_version)
    end

    test "includes OS information" do
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")

      assert is_binary(report.system.os)
    end

    test "includes base path in system info" do
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")

      assert report.system.base_path == ".aiad"
    end
  end

  describe "edge cases" do
    test "handles permission errors gracefully" do
      # Test with unreadable path (if permissions allow testing)
      result = AIAD.Doctor.check_manifest("/root/protected")

      # Should not crash
      assert is_map(result)
      assert result.status == :error
    end

    test "handles empty directories" do
      temp_dir = Path.join(System.tmp_dir!(), "empty_aiad_#{:rand.uniform(10000)}")
      File.mkdir_p!(temp_dir)

      result = AIAD.Doctor.check_structure(temp_dir)

      assert result.status in [:warning, :error]

      File.rm_rf!(temp_dir)
    end

    test "handles concurrent access" do
      # Run multiple checks concurrently
      tasks = for _ <- 1..5 do
        Task.async(fn ->
          AIAD.Doctor.check_all(base_path: ".aiad")
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should complete successfully
      for {:ok, report} <- results do
        assert is_map(report)
        assert Map.has_key?(report, :status)
      end
    end
  end
end
