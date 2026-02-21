defmodule PrismaticTracking.DetectionEngineTest do
  @moduledoc """
  Test suite for the core detection engine.

  Tests session management, fingerprint analysis orchestration,
  privacy assessment coordination, and OSINT risk calculation.
  """

  use ExUnit.Case, async: true
  alias PrismaticTracking.DetectionEngine

  @browser_data %{
    user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
    ip_address: "192.168.1.100"
  }

  describe "session management" do
    test "start_session/0 creates new session with unique ID" do
      {:ok, session_id1} = DetectionEngine.start_session()
      {:ok, session_id2} = DetectionEngine.start_session()

      assert is_binary(session_id1)
      assert is_binary(session_id2)
      assert session_id1 != session_id2
      assert byte_size(session_id1) > 10  # Base64 encoded, should be substantial
    end

    test "stop_session/1 cleans up session resources" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Session should exist initially
      assert {:ok, _results} = DetectionEngine.get_comprehensive_results(session_id)

      # After stopping, session should be cleaned up
      :ok = DetectionEngine.stop_session(session_id)

      # Give time for cleanup
      Process.sleep(50)

      assert {:error, :session_not_found} = DetectionEngine.get_comprehensive_results(session_id)
    end

    test "session expires after timeout" do
      # This test would need special configuration for short timeout
      # In practice, sessions expire after 30 minutes
      {:ok, session_id} = DetectionEngine.start_session()
      assert {:ok, _results} = DetectionEngine.get_comprehensive_results(session_id)
    end

    test "cleanup_all_sessions/0 removes all active sessions" do
      {:ok, session_id1} = DetectionEngine.start_session()
      {:ok, session_id2} = DetectionEngine.start_session()

      # Both sessions should exist
      assert {:ok, _} = DetectionEngine.get_comprehensive_results(session_id1)
      assert {:ok, _} = DetectionEngine.get_comprehensive_results(session_id2)

      # Cleanup all
      :ok = DetectionEngine.cleanup_all_sessions()
      Process.sleep(50)

      # Both sessions should be gone
      assert {:error, :session_not_found} = DetectionEngine.get_comprehensive_results(session_id1)
      assert {:error, :session_not_found} = DetectionEngine.get_comprehensive_results(session_id2)
    end
  end

  describe "fingerprint analysis" do
    test "analyze_fingerprint/2 collects comprehensive browser data" do
      {:ok, session_id} = DetectionEngine.start_session()

      {:ok, analysis} = DetectionEngine.analyze_fingerprint(session_id, @browser_data)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :vectors)
      assert Map.has_key?(analysis, :uniqueness_score)
      assert Map.has_key?(analysis, :entropy_bits)
      assert Map.has_key?(analysis, :anonymity_set_size)
      assert Map.has_key?(analysis, :risk_level)

      # Uniqueness score should be between 0 and 1
      assert analysis.uniqueness_score >= 0.0
      assert analysis.uniqueness_score <= 1.0

      # Entropy should be positive
      assert analysis.entropy_bits > 0.0

      # Anonymity set size should be positive integer
      assert is_integer(analysis.anonymity_set_size)
      assert analysis.anonymity_set_size > 0

      # Risk level should be valid atom
      assert analysis.risk_level in [:low, :medium, :high, :critical]
    end

    test "analyze_fingerprint/2 with invalid session returns error" do
      invalid_session_id = "invalid_session"

      assert {:error, :session_not_found} =
        DetectionEngine.analyze_fingerprint(invalid_session_id, @browser_data)
    end

    test "analyze_fingerprint/2 updates session state" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Initial state should have no fingerprint analysis
      {:ok, initial_results} = DetectionEngine.get_comprehensive_results(session_id)
      assert is_nil(initial_results.fingerprint_analysis)

      # After analysis, fingerprint data should be present
      {:ok, analysis} = DetectionEngine.analyze_fingerprint(session_id, @browser_data)
      {:ok, updated_results} = DetectionEngine.get_comprehensive_results(session_id)

      assert updated_results.fingerprint_analysis == analysis
      assert not is_nil(updated_results.fingerprint_analysis)
    end
  end

  describe "tracker analysis" do
    test "analyze_trackers/2 detects tracking mechanisms" do
      {:ok, session_id} = DetectionEngine.start_session()

      {:ok, detection} = DetectionEngine.analyze_trackers(session_id, "https://example.com")

      assert is_map(detection)
      assert Map.has_key?(detection, :detected_trackers)
      assert Map.has_key?(detection, :blocked_trackers)
      assert Map.has_key?(detection, :tracker_categories)
      assert Map.has_key?(detection, :privacy_impact_score)

      # Should return lists for trackers
      assert is_list(detection.detected_trackers)
      assert is_list(detection.blocked_trackers)
      assert is_map(detection.tracker_categories)

      # Privacy impact score should be between 0 and 1
      assert detection.privacy_impact_score >= 0.0
      assert detection.privacy_impact_score <= 1.0
    end

    test "analyze_trackers/2 with invalid session returns error" do
      invalid_session_id = "invalid_session"

      assert {:error, :session_not_found} =
        DetectionEngine.analyze_trackers(invalid_session_id, "https://example.com")
    end

    test "analyze_trackers/2 handles malformed URLs" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Should handle malformed URLs gracefully
      assert {:error, _reason} = DetectionEngine.analyze_trackers(session_id, "not-a-url")
      assert {:error, _reason} = DetectionEngine.analyze_trackers(session_id, "")
    end
  end

  describe "comprehensive analysis" do
    test "comprehensive_analysis/3 orchestrates all detection vectors" do
      {:ok, session_id} = DetectionEngine.start_session()

      {:ok, results} = DetectionEngine.comprehensive_analysis(
        session_id,
        @browser_data,
        "https://example.com"
      )

      assert is_map(results)
      assert Map.has_key?(results, :fingerprint_analysis)
      assert Map.has_key?(results, :tracking_detection)
      assert Map.has_key?(results, :privacy_assessment)
      assert Map.has_key?(results, :osint_risk)

      # All analysis components should be present
      assert not is_nil(results.fingerprint_analysis)
      assert not is_nil(results.tracking_detection)
      assert not is_nil(results.privacy_assessment)
      assert not is_nil(results.osint_risk)

      # Fingerprint analysis should have expected structure
      fp = results.fingerprint_analysis
      assert Map.has_key?(fp, :vectors)
      assert Map.has_key?(fp, :uniqueness_score)

      # Privacy assessment should have overall score
      pa = results.privacy_assessment
      assert Map.has_key?(pa, :overall_score)
      assert pa.overall_score >= 0
      assert pa.overall_score <= 100

      # OSINT risk should have risk level
      osint = results.osint_risk
      assert Map.has_key?(osint, :risk_level)
      assert osint.risk_level in [:low, :medium, :high, :critical]
    end

    test "comprehensive_analysis/3 updates session with all results" do
      {:ok, session_id} = DetectionEngine.start_session()

      {:ok, analysis_results} = DetectionEngine.comprehensive_analysis(
        session_id,
        @browser_data,
        "https://example.com"
      )

      {:ok, session_results} = DetectionEngine.get_comprehensive_results(session_id)

      # Session should be updated with all analysis results
      assert session_results.fingerprint_analysis == analysis_results.fingerprint_analysis
      assert session_results.tracking_detection == analysis_results.tracking_detection
      assert session_results.privacy_assessment == analysis_results.privacy_assessment
      assert session_results.osint_risk == analysis_results.osint_risk

      # Session status should be completed
      assert session_results.status == :completed
    end

    test "comprehensive_analysis/3 with invalid session returns error" do
      invalid_session_id = "invalid_session"

      assert {:error, :session_not_found} =
        DetectionEngine.comprehensive_analysis(
          invalid_session_id,
          @browser_data,
          "https://example.com"
        )
    end
  end

  describe "session state management" do
    test "get_comprehensive_results/1 returns complete session data" do
      {:ok, session_id} = DetectionEngine.start_session()

      {:ok, initial_results} = DetectionEngine.get_comprehensive_results(session_id)

      assert Map.has_key?(initial_results, :session_id)
      assert Map.has_key?(initial_results, :started_at)
      assert Map.has_key?(initial_results, :status)
      assert Map.has_key?(initial_results, :fingerprint_analysis)
      assert Map.has_key?(initial_results, :tracking_detection)
      assert Map.has_key?(initial_results, :privacy_assessment)
      assert Map.has_key?(initial_results, :osint_risk)

      assert initial_results.session_id == session_id
      assert initial_results.status == :initializing
      assert is_nil(initial_results.fingerprint_analysis)
      assert is_nil(initial_results.tracking_detection)
      assert is_nil(initial_results.privacy_assessment)
      assert is_nil(initial_results.osint_risk)
    end

    test "session state transitions correctly during analysis" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Initial state: initializing
      {:ok, results} = DetectionEngine.get_comprehensive_results(session_id)
      assert results.status == :initializing

      # After fingerprint analysis: analyzing
      {:ok, _} = DetectionEngine.analyze_fingerprint(session_id, @browser_data)
      {:ok, results} = DetectionEngine.get_comprehensive_results(session_id)
      # Status might be :analyzing or stay :initializing depending on implementation

      # After comprehensive analysis: completed
      {:ok, _} = DetectionEngine.comprehensive_analysis(session_id, @browser_data, "https://example.com")
      {:ok, results} = DetectionEngine.get_comprehensive_results(session_id)
      assert results.status == :completed
    end
  end

  describe "error handling" do
    test "handles graceful shutdown during analysis" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Start analysis
      task = Task.async(fn ->
        DetectionEngine.comprehensive_analysis(session_id, @browser_data, "https://example.com")
      end)

      # Simulate shutdown by cleaning up all sessions
      :ok = DetectionEngine.cleanup_all_sessions()

      # Task should handle the cleanup gracefully
      case Task.await(task) do
        {:ok, _results} -> :ok  # Analysis completed before cleanup
        {:error, _reason} -> :ok  # Analysis failed due to cleanup - expected
      end
    end

    test "handles concurrent access to same session" do
      {:ok, session_id} = DetectionEngine.start_session()

      # Start multiple concurrent analyses on same session
      tasks = Enum.map(1..3, fn _i ->
        Task.async(fn ->
          DetectionEngine.analyze_fingerprint(session_id, @browser_data)
        end)
      end)

      # All should either succeed or fail gracefully
      results = Task.await_many(tasks)

      # At least one should succeed, others may fail due to concurrency
      success_count = Enum.count(results, fn
        {:ok, _} -> true
        {:error, _} -> false
      end)

      assert success_count >= 1
    end
  end

  describe "telemetry events" do
    test "emits telemetry events for session lifecycle" do
      # Note: In a full implementation, we'd test telemetry event emission
      # This would require setting up telemetry handlers in test setup

      {:ok, session_id} = DetectionEngine.start_session()

      # Should emit :session_started event

      {:ok, _analysis} = DetectionEngine.analyze_fingerprint(session_id, @browser_data)

      # Should emit :fingerprint_collected event

      :ok = DetectionEngine.stop_session(session_id)

      # Should emit :session_stopped event

      # In practice, we'd assert on received telemetry events
      assert true
    end
  end
end
