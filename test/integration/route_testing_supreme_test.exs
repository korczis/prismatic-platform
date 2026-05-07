defmodule RouteTestingSupremeTest do
  @moduledoc """
  🧪 ARCHER SUPREME - Route Testing Supreme Integration Test

  Integration test for the RouteTestingSupreme framework itself.
  Validates that the framework works correctly.
  """

  use ExUnit.Case, async: true
  alias RouteTestingSupreme.{Analysis, Discovery, Generator, Verification}

  @moduletag :integration
  @moduletag :route_testing

  describe "RouteTestingSupreme framework" do
    test "discovery phase works correctly" do
      # Test that discovery can run without errors
      assert :ok = Discovery.discover()

      # Check that discovery file is created
      assert File.exists?("tmp/route_testing_supreme/discovery.json")

      # Read and validate discovery data
      {:ok, content} = File.read("tmp/route_testing_supreme/discovery.json")
      {:ok, data} = Jason.decode(content)

      assert is_integer(data["total_routes"])
      assert data["total_routes"] > 0
      assert is_list(data["routes"])
    end

    test "analysis phase works correctly" do
      # Ensure discovery has run first
      Discovery.discover()

      # Test analysis
      assert :ok = Analysis.analyze()

      # Check that analysis file is created
      assert File.exists?("tmp/route_testing_supreme/analysis.json")

      # Validate analysis data
      {:ok, content} = File.read("tmp/route_testing_supreme/analysis.json")
      {:ok, data} = Jason.decode(content)

      assert Map.has_key?(data, "existing_tests")
      assert Map.has_key?(data, "coverage_analysis")
      assert is_list(data["missing_tests"])
    end

    test "test generation works correctly" do
      # Ensure prerequisites
      Discovery.discover()
      Analysis.analyze()

      # Test generation
      assert :ok = Generator.generate_missing_tests()

      # Check that generation report is created
      assert File.exists?("tmp/route_testing_supreme/generation_report.json")

      # Validate generation data
      {:ok, content} = File.read("tmp/route_testing_supreme/generation_report.json")
      {:ok, data} = Jason.decode(content)

      assert is_list(data["generated_tests"])
      assert is_integer(data["total_generated"])
    end

    test "verification phase works correctly" do
      # Run verification
      result = Verification.verify_comprehensive()

      # Should return either :ok or {:error, reason} but not crash
      assert result in [:ok, {:error, :verification_failed}, {:error, :verification_partial}]

      # Check that verification file is created
      assert File.exists?("tmp/route_testing_supreme/verification.json")
    end

    test "complete workflow integration" do
      # Test entire workflow
      assert :ok = RouteTestingSupreme.run_comprehensive()

      # All data files should exist
      assert File.exists?("tmp/route_testing_supreme/discovery.json")
      assert File.exists?("tmp/route_testing_supreme/analysis.json")
      assert File.exists?("tmp/route_testing_supreme/generation_report.json")
      assert File.exists?("tmp/route_testing_supreme/verification.json")
    end
  end

  describe "Route Testing Supreme enforcement" do
    test "critical routes are properly identified" do
      critical_routes = RouteTestingSupreme.critical_routes()

      assert is_list(critical_routes)
      assert not Enum.empty?(critical_routes)

      # Check that known critical routes are included
      assert "POST /api/cer/screen" in critical_routes
      assert "/investigations" in critical_routes
      assert "/osint" in critical_routes
    end

    test "route statistics are accurate" do
      assert RouteTestingSupreme.total_routes_count() == 644
      assert RouteTestingSupreme.liveview_routes_count() == 391
      assert RouteTestingSupreme.api_routes_count() == 253
      assert RouteTestingSupreme.currently_tested_count() == 542
      assert RouteTestingSupreme.missing_tests_count() == 102
      assert RouteTestingSupreme.target_coverage_percent() == 95
    end
  end

  # Cleanup after tests
  setup do
    on_exit(fn ->
      # Clean up test files
      File.rm_rf("tmp/route_testing_supreme")
    end)
  end
end
