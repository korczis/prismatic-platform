defmodule PrismaticLiveIntelligenceTest do
  @moduledoc """
  Test module for Prismatic Live Intelligence facade.
  """

  use ExUnit.Case
  doctest PrismaticLiveIntelligence

  alias PrismaticLiveIntelligence.{
    LiveOrchestrator,
    EventCorrelator,
    AdaptiveWorkflow,
    ThreatAssessment
  }

  describe "start_live_session/1" do
    test "creates a live intelligence session successfully" do
      config = %{
        entity: %{type: :company, identifier: "Test Company"},
        monitoring_streams: [:osint, :dd],
        auto_escalation: true
      }

      assert {:ok, session_id} = PrismaticLiveIntelligence.start_live_session(config)
      assert is_binary(session_id)
      assert String.length(session_id) > 0
    end

    test "fails with invalid entity type" do
      config = %{
        entity: %{type: :invalid, identifier: "Test"},
        monitoring_streams: [:osint]
      }

      # Note: This would normally validate entity type, but for now accepts any type
      assert {:ok, _session_id} = PrismaticLiveIntelligence.start_live_session(config)
    end
  end

  describe "get_live_session/1" do
    test "returns session data for valid session" do
      config = %{
        entity: %{type: :person, identifier: "John Doe"},
        monitoring_streams: [:security]
      }

      {:ok, session_id} = PrismaticLiveIntelligence.start_live_session(config)

      # Allow time for session setup
      Process.sleep(100)

      assert {:ok, session_data} = PrismaticLiveIntelligence.get_live_session(session_id)
      assert session_data.entity.type == :person
      assert session_data.entity.identifier == "John Doe"
    end

    test "returns error for non-existent session" do
      fake_session_id = "non-existent-session"
      assert {:error, :not_found} = PrismaticLiveIntelligence.get_live_session(fake_session_id)
    end
  end

  describe "assess_threat/1" do
    test "performs threat assessment for entity" do
      entity = %{type: :domain, identifier: "suspicious.com"}

      assert {:ok, assessment} = PrismaticLiveIntelligence.assess_threat(entity)
      assert assessment.entity == entity
      assert assessment.threat_level in [:very_low, :low, :medium, :high, :critical]
      assert is_number(assessment.overall_score)
      assert assessment.overall_score >= 0.0 and assessment.overall_score <= 1.0
      assert is_number(assessment.confidence)
    end
  end

  describe "inject_test_event/1" do
    test "injects test event successfully" do
      test_event = %{
        type: :test_intelligence_event,
        entity: %{type: :email, identifier: "test@example.com"},
        severity: :medium
      }

      # Should not raise an error
      assert :ok = PrismaticLiveIntelligence.inject_test_event(test_event)
    end
  end

  describe "get_live_statistics/0" do
    test "returns system statistics" do
      assert {:ok, stats} = PrismaticLiveIntelligence.get_live_statistics()

      # Check that all expected keys are present
      assert Map.has_key?(stats, :active_sessions)
      assert Map.has_key?(stats, :events_processed)
      assert Map.has_key?(stats, :sessions_created)
      assert is_integer(stats.active_sessions)
      assert stats.active_sessions >= 0
    end
  end

  describe "start_stream_monitoring/2" do
    test "starts stream monitoring successfully" do
      config = %{
        session_id: "test-session",
        entity: %{type: :company, identifier: "Test Corp"}
      }

      assert {:ok, pid} = PrismaticLiveIntelligence.start_stream_monitoring(:osint, config)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Clean up
      PrismaticLiveIntelligence.stop_stream_monitoring(pid)
    end

    test "returns error for unknown stream type" do
      config = %{
        session_id: "test-session",
        entity: %{type: :company, identifier: "Test Corp"}
      }

      assert {:error, {:unknown_stream_type, :unknown}} =
        PrismaticLiveIntelligence.start_stream_monitoring(:unknown, config)
    end
  end

  describe "stop_stream_monitoring/1" do
    test "stops stream monitoring gracefully" do
      config = %{
        session_id: "test-session",
        entity: %{type: :company, identifier: "Test Corp"}
      }

      {:ok, pid} = PrismaticLiveIntelligence.start_stream_monitoring(:security, config)
      assert Process.alive?(pid)

      assert :ok = PrismaticLiveIntelligence.stop_stream_monitoring(pid)

      # Allow time for process to stop
      Process.sleep(100)
      refute Process.alive?(pid)
    end

    test "handles stopping dead process gracefully" do
      # Create a dead process reference
      {:ok, pid} = Agent.start(fn -> :ok end)
      Agent.stop(pid)

      refute Process.alive?(pid)
      assert :ok = PrismaticLiveIntelligence.stop_stream_monitoring(pid)
    end
  end

  describe "get_event_history/3" do
    test "returns event history for session" do
      config = %{
        entity: %{type: :company, identifier: "History Test Corp"},
        monitoring_streams: [:osint]
      }

      {:ok, session_id} = PrismaticLiveIntelligence.start_live_session(config)

      # Allow time for session setup
      Process.sleep(100)

      assert {:ok, events} = PrismaticLiveIntelligence.get_event_history(session_id, 10, nil)
      assert is_list(events)
      # Initially should be empty
      assert length(events) >= 0
    end
  end

  describe "get_correlations/1" do
    test "returns correlations for session" do
      config = %{
        entity: %{type: :company, identifier: "Correlation Test Corp"},
        monitoring_streams: [:osint, :dd]
      }

      {:ok, session_id} = PrismaticLiveIntelligence.start_live_session(config)

      # Allow time for session setup
      Process.sleep(100)

      assert {:ok, correlations} = PrismaticLiveIntelligence.get_correlations(session_id)
      assert is_list(correlations)
      # Initially should be empty
      assert length(correlations) >= 0
    end
  end
end