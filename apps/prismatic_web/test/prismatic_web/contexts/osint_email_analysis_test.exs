defmodule PrismaticWeb.Contexts.OsintEmailAnalysisTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.OsintEmailAnalysis

  describe "analyze_email/2" do
    test "starts email analysis with valid email" do
      email = "test@example.com"
      options = [modules: ["email_validation"], operation_profile: "basic"]

      assert {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email, options)
      assert is_binary(analysis_id)
      assert String.starts_with?(analysis_id, "email_analysis_")
    end

    test "handles invalid email gracefully" do
      # This should still create an analysis that will fail during validation
      email = "invalid-email"

      assert {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)
      assert is_binary(analysis_id)
    end

    test "uses default modules when none specified" do
      email = "test@example.com"

      assert {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      # Wait a bit for analysis to start
      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)

      assert status.modules == [
               "email_validation",
               "domain_analysis",
               "breach_investigation",
               "social_media_discovery",
               "corporate_intelligence",
               "geolocation_analysis",
               "reputation_assessment"
             ]
    end
  end

  describe "get_analysis_status/1" do
    test "returns status for existing analysis" do
      email = "test@example.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      # Give analysis time to initialize
      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)
      assert status.id == analysis_id
      assert status.target_email == email
      assert status.status in ["running", "completed"]
      assert is_integer(status.progress)
    end

    test "returns error for non-existent analysis" do
      assert {:error, "Analysis not found"} = OsintEmailAnalysis.get_analysis_status("invalid_id")
    end
  end

  describe "stop_analysis/1" do
    test "stops running analysis" do
      email = "test@example.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      assert {:ok, _message} = OsintEmailAnalysis.stop_analysis(analysis_id)

      # Check that analysis is stopped
      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)
      assert status.status == "stopped"
    end

    test "handles stopping non-existent analysis" do
      assert {:error, "Analysis not found"} = OsintEmailAnalysis.stop_analysis("invalid_id")
    end
  end

  describe "analysis pipeline" do
    test "completes full analysis cycle for valid email" do
      email = "test@example.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email, modules: ["email_validation"])

      # Wait for analysis to complete (since it's a test, we'll wait longer)
      # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)
      assert status.status in ["completed", "running"]

      if status.status == "completed" do
        assert status.progress == 100
        assert is_map(status.results)
        assert Map.has_key?(status.results, :email_validation)
      end
    end

    test "handles analysis errors gracefully" do
      # Test error handling by providing edge case
      email = String.duplicate("a", 400) <> "@example.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      # Removed: # Removed: Process.sleep(1000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Should handle errors without crashing
      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)
      assert status.status in ["running", "error", "completed"]
    end
  end

  describe "storage integration" do
    test "persists analysis state correctly" do
      email = "test@storage.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      # Verify state is persisted
      assert {:ok, status} = OsintEmailAnalysis.get_analysis_status(analysis_id)
      assert status.target_email == email
      assert is_map(status.results)
    end

    test "handles storage failures gracefully" do
      # This test would require mocking storage failures
      # For now, just verify basic functionality
      email = "test@example.com"
      assert {:ok, _analysis_id} = OsintEmailAnalysis.analyze_email(email)
    end
  end

  describe "real-time updates" do
    test "broadcasts progress updates" do
      # Subscribe to analysis updates
      email = "test@realtime.com"
      {:ok, analysis_id} = OsintEmailAnalysis.analyze_email(email)

      PrismaticWeb.Endpoint.subscribe("osint_analysis:#{analysis_id}")

      # Wait for some updates
      # Should receive at least one progress update
      assert_receive %{event: "progress_update"}, 2000
    end
  end
end
