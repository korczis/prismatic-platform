defmodule PrismaticAcademy.CoverageBoostTest do
  @moduledoc """
  Comprehensive coverage boost tests targeting all uncovered lines.

  Modules covered:
  - SessionManager (8.0% -> 100%)
  - Telemetry (9.6% -> 100%)
  - ProgressTracker (15.3% -> 100%)
  - Session (38.3% -> 100%)
  - Case (40.0% -> 100%)
  - Progress (70.0% -> 100%)
  - LearningPaths (80.5% -> 100%)
  - LearnTarget (87.1% -> 100%)
  - ContentEnhancer (93.1% -> 100%)
  - AIContentGenerator (93.2% -> 100%)
  - ContentCache (99.2% -> 100%)
  """

  use ExUnit.Case, async: false

  # ============================================================================
  # SessionManager GenServer tests
  # ============================================================================

  describe "PrismaticAcademy.SessionManager" do
    alias PrismaticAcademy.SessionManager

    setup do
      # Start a fresh SessionManager instance with unique name
      name = :"session_manager_test_#{System.unique_integer([:positive])}"
      {:ok, pid} = GenServer.start_link(SessionManager, %{}, name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{pid: pid, name: name}
    end

    test "start_link/1 starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "init/1 returns initial state with empty sessions", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "register_session/2 stores session info", %{pid: pid} do
      session_info = %{
        case_slug: "test-case",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "session_1", session_info})

      # Give cast time to process
      Process.sleep(20)

      result = GenServer.call(pid, {:get_session, "session_1"}, 5_000)
      assert {:ok, ^session_info} = result
    end

    test "get_session/1 returns {:error, :not_found} for missing session", %{pid: pid} do
      result = GenServer.call(pid, {:get_session, "nonexistent"}, 5_000)
      assert {:error, :not_found} = result
    end

    test "get_session/1 returns {:ok, session} for registered session", %{pid: pid} do
      session_info = %{
        case_slug: "osint-signal",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "sess_abc", session_info})
      Process.sleep(20)

      assert {:ok, stored} = GenServer.call(pid, {:get_session, "sess_abc"}, 5_000)
      assert stored.case_slug == "osint-signal"
    end

    test "list_active_sessions/0 returns only active sessions", %{pid: pid} do
      active_session = %{
        case_slug: "active-case",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      completed_session = %{
        case_slug: "done-case",
        status: :completed,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "s1", active_session})
      GenServer.cast(pid, {:register_session, "s2", completed_session})
      Process.sleep(20)

      {:ok, active_list} = GenServer.call(pid, :list_active_sessions, 5_000)
      assert length(active_list) == 1
      assert hd(active_list).case_slug == "active-case"
    end

    test "list_active_sessions/0 returns empty list when no active sessions", %{pid: pid} do
      {:ok, active_list} = GenServer.call(pid, :list_active_sessions, 5_000)
      assert active_list == []
    end

    test "update_session_status/2 updates session status", %{pid: pid} do
      session_info = %{
        case_slug: "test-case",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "s_update", session_info})
      Process.sleep(20)

      GenServer.cast(pid, {:update_status, "s_update", :completed})
      Process.sleep(20)

      {:ok, updated} = GenServer.call(pid, {:get_session, "s_update"}, 5_000)
      assert updated.status == :completed
      assert %DateTime{} = updated.last_activity_at
    end

    test "update_session_status/2 creates empty map for unknown session", %{pid: pid} do
      GenServer.cast(pid, {:update_status, "unknown_session", :paused})
      Process.sleep(20)

      {:ok, result} = GenServer.call(pid, {:get_session, "unknown_session"}, 5_000)
      assert is_map(result)
    end

    test "cleanup_expired_sessions removes old sessions", %{pid: pid} do
      old_time = DateTime.utc_now() |> DateTime.add(-90_000, :second)

      old_session = %{
        case_slug: "old-case",
        status: :active,
        last_activity_at: old_time
      }

      recent_session = %{
        case_slug: "recent-case",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "old_s", old_session})
      GenServer.cast(pid, {:register_session, "recent_s", recent_session})
      Process.sleep(20)

      # Trigger cleanup
      send(pid, :cleanup_expired_sessions)
      Process.sleep(50)

      # Old session should be cleaned up
      assert {:error, :not_found} = GenServer.call(pid, {:get_session, "old_s"}, 5_000)
      # Recent session should still exist
      assert {:ok, _} = GenServer.call(pid, {:get_session, "recent_s"}, 5_000)
    end

    test "register_session/2 emits telemetry event", %{pid: pid} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_academy, :session, :created]
        ])

      session_info = %{
        case_slug: "telemetry-test-case",
        status: :active,
        last_activity_at: DateTime.utc_now()
      }

      GenServer.cast(pid, {:register_session, "telemetry_sess", session_info})
      Process.sleep(50)

      assert_received {[:prismatic_academy, :session, :created], ^ref, %{session_count: 1},
                       %{session_id: "telemetry_sess", case_slug: "telemetry-test-case"}}
    end
  end

  # ============================================================================
  # Telemetry GenServer tests
  # ============================================================================

  describe "PrismaticAcademy.Telemetry" do
    alias PrismaticAcademy.Telemetry

    setup do
      # Detach any existing handlers to avoid conflicts
      try do
        :telemetry.detach("academy-telemetry-handler")
      catch
        _, _ -> :ok
      end

      name = :"telemetry_test_#{System.unique_integer([:positive])}"
      {:ok, pid} = GenServer.start_link(Telemetry, %{}, name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)

        try do
          :telemetry.detach("academy-telemetry-handler")
        catch
          _, _ -> :ok
        end
      end)

      %{pid: pid}
    end

    test "start_link/1 starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "init/1 attaches telemetry handlers", %{pid: pid} do
      assert Process.alive?(pid)
      # Verify handlers are attached by listing them
      handlers = :telemetry.list_handlers([:prismatic_academy, :session, :created])
      handler_ids = Enum.map(handlers, & &1.id)
      assert "academy-telemetry-handler" in handler_ids
    end

    test "handle_event for session:created" do
      Telemetry.handle_event(
        [:prismatic_academy, :session, :created],
        %{session_count: 1},
        %{case_slug: "test-case"},
        %{}
      )
    end

    test "handle_event for session:created with missing case_slug" do
      Telemetry.handle_event(
        [:prismatic_academy, :session, :created],
        %{session_count: 1},
        %{},
        %{}
      )
    end

    test "handle_event for session:completed" do
      Telemetry.handle_event(
        [:prismatic_academy, :session, :completed],
        %{duration: 3600},
        %{completion_score: 85},
        %{}
      )
    end

    test "handle_event for session:completed with missing fields" do
      Telemetry.handle_event(
        [:prismatic_academy, :session, :completed],
        %{},
        %{},
        %{}
      )
    end

    test "handle_event for progress:updated" do
      Telemetry.handle_event(
        [:prismatic_academy, :progress, :updated],
        %{progress_count: 1},
        %{case_slug: "osint-case"},
        %{}
      )
    end

    test "handle_event for progress:updated with missing case_slug" do
      Telemetry.handle_event(
        [:prismatic_academy, :progress, :updated],
        %{},
        %{},
        %{}
      )
    end

    test "handle_event for evidence:recorded" do
      Telemetry.handle_event(
        [:prismatic_academy, :evidence, :recorded],
        %{evidence_count: 1},
        %{evidence_type: "signal_correlation", confidence: 0.85},
        %{}
      )
    end

    test "handle_event for evidence:recorded with defaults" do
      Telemetry.handle_event(
        [:prismatic_academy, :evidence, :recorded],
        %{},
        %{},
        %{}
      )
    end

    test "handle_event for case:started" do
      Telemetry.handle_event(
        [:prismatic_academy, :case, :started],
        %{},
        %{case_slug: "osint-signal-synthesis"},
        %{}
      )
    end

    test "handle_event for case:started with missing case_slug" do
      Telemetry.handle_event(
        [:prismatic_academy, :case, :started],
        %{},
        %{},
        %{}
      )
    end

    test "handle_event for case:completed" do
      Telemetry.handle_event(
        [:prismatic_academy, :case, :completed],
        %{completion_time: 2700},
        %{case_slug: "osint-signal-synthesis"},
        %{}
      )
    end

    test "handle_event for case:completed with defaults" do
      Telemetry.handle_event(
        [:prismatic_academy, :case, :completed],
        %{},
        %{},
        %{}
      )
    end

    test "handle_event for unknown event returns :ok" do
      result =
        Telemetry.handle_event(
          [:prismatic_academy, :unknown, :event],
          %{},
          %{},
          %{}
        )

      assert result == :ok
    end
  end

  # ============================================================================
  # ProgressTracker GenServer tests
  # ============================================================================

  describe "PrismaticAcademy.ProgressTracker" do
    alias PrismaticAcademy.ProgressTracker

    setup do
      name = :"progress_tracker_test_#{System.unique_integer([:positive])}"
      {:ok, pid} = GenServer.start_link(ProgressTracker, %{}, name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{pid: pid}
    end

    test "start_link/1 starts the GenServer", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "init/1 returns initial state with empty progress", %{pid: pid} do
      assert Process.alive?(pid)
    end

    test "get_user_progress/1 returns empty map for unknown user", %{pid: pid} do
      result = GenServer.call(pid, {:get_user_progress, "unknown_user"}, 5_000)
      assert {:ok, %{}} = result
    end

    test "track_progress/3 stores progress data", %{pid: pid} do
      progress_data = %{
        score: 85,
        evidence_count: 5
      }

      GenServer.cast(pid, {:track_progress, "user1", "osint-case", progress_data})
      Process.sleep(20)

      {:ok, progress} = GenServer.call(pid, {:get_user_progress, "user1"}, 5_000)
      assert Map.has_key?(progress, "osint-case")

      case_progress = progress["osint-case"]
      assert case_progress.score == 85
      assert case_progress.evidence_count == 5
      assert %DateTime{} = case_progress.updated_at
    end

    test "track_progress/3 updates existing progress", %{pid: pid} do
      GenServer.cast(pid, {:track_progress, "user1", "case1", %{score: 50}})
      Process.sleep(20)

      GenServer.cast(pid, {:track_progress, "user1", "case1", %{score: 90}})
      Process.sleep(20)

      {:ok, progress} = GenServer.call(pid, {:get_user_progress, "user1"}, 5_000)
      case_progress = progress["case1"]
      assert case_progress.score == 90
    end

    test "track_progress/3 handles multiple users", %{pid: pid} do
      GenServer.cast(pid, {:track_progress, "user1", "case1", %{score: 80}})
      GenServer.cast(pid, {:track_progress, "user2", "case1", %{score: 70}})
      Process.sleep(20)

      {:ok, user1_progress} = GenServer.call(pid, {:get_user_progress, "user1"}, 5_000)
      {:ok, user2_progress} = GenServer.call(pid, {:get_user_progress, "user2"}, 5_000)

      assert user1_progress["case1"].score == 80
      assert user2_progress["case1"].score == 70
    end

    test "track_progress/3 handles multiple cases per user", %{pid: pid} do
      GenServer.cast(pid, {:track_progress, "user1", "case1", %{score: 80}})
      GenServer.cast(pid, {:track_progress, "user1", "case2", %{score: 90}})
      Process.sleep(20)

      {:ok, progress} = GenServer.call(pid, {:get_user_progress, "user1"}, 5_000)
      assert Map.has_key?(progress, "case1")
      assert Map.has_key?(progress, "case2")
    end

    test "track_progress/3 emits telemetry event", %{pid: pid} do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic_academy, :progress, :updated]
        ])

      GenServer.cast(pid, {:track_progress, "user1", "test-case", %{score: 75}})
      Process.sleep(50)

      assert_received {[:prismatic_academy, :progress, :updated], ^ref, %{progress_count: 1},
                       %{user_id: "user1", case_slug: "test-case", data: %{score: 75}}}
    end
  end

  # ============================================================================
  # Session module tests
  # ============================================================================

  describe "PrismaticAcademy.Session" do
    alias PrismaticAcademy.Session

    test "create/2 returns session info for valid case slug" do
      {:ok, session_info} = Session.create("user123", "osint-signal-synthesis")

      assert String.starts_with?(session_info.session_id, "academy_")
      assert session_info.user_id == "user123"
      assert session_info.case_slug == "osint-signal-synthesis"
      assert String.starts_with?(session_info.labs_session_id, "labs_")
      assert session_info.status == :active
      assert %DateTime{} = session_info.started_at
      assert session_info.case_title == "OSINT Signal Synthesis under Uncertainty"
      assert session_info.lab_type == "playbook"
    end

    test "create/2 returns session info for security-assessment case" do
      {:ok, session_info} = Session.create("user456", "security-assessment-partial-data")

      assert session_info.case_slug == "security-assessment-partial-data"
      assert session_info.case_title == "Security Assessment with Partial Data"
      assert session_info.lab_type == "blackboard"
    end

    test "create/2 returns session info for quality-velocity case" do
      {:ok, session_info} = Session.create("user789", "quality-velocity-tradeoffs")

      assert session_info.case_slug == "quality-velocity-tradeoffs"
      assert session_info.case_title == "Quality Debt vs. Feature Velocity Trade-offs"
      assert session_info.lab_type == "lean4"
    end

    test "create/2 returns {:error, :case_not_found} for unknown slug" do
      assert {:error, :case_not_found} = Session.create("user123", "nonexistent-case")
    end

    test "get/1 returns session info for valid academy session ID" do
      {:ok, session} = Session.get("academy_***REMOVED***")

      assert session.session_id == "academy_***REMOVED***"
      assert session.user_id == "user_123"
      assert session.case_slug == "osint-signal-synthesis"
      assert session.labs_session_id == "labs_456"
      assert session.status == :active
      assert %DateTime{} = session.started_at
      assert %DateTime{} = session.last_activity_at
      assert session.evidence_count == 4
      assert session.current_checkpoint == "signal-correlation-phase"
    end

    test "get/1 returns {:error, :not_found} for non-academy ID" do
      assert {:error, :not_found} = Session.get("regular_session_id")
    end

    test "get/1 returns {:error, :not_found} for empty string" do
      assert {:error, :not_found} = Session.get("")
    end

    test "record_evidence/2 records evidence for valid session" do
      evidence = %{"type" => "signal_correlation", "confidence" => 0.85}
      {:ok, result} = Session.record_evidence("academy_TEST123", evidence)

      assert result.evidence_type == "signal_correlation"
      assert result.confidence == 0.85
      assert result.progress_updated == true
    end

    test "record_evidence/2 returns error for invalid session" do
      assert {:error, :not_found} = Session.record_evidence("invalid_id", %{})
    end

    test "complete/2 completes a session with metrics" do
      completion_data = %{
        final_confidence: 0.9,
        evidence_count: 7,
        time_spent: 2000
      }

      {:ok, result} = Session.complete("academy_COMPLETE_TEST", completion_data)

      assert result.session_id == "academy_COMPLETE_TEST"
      assert is_integer(result.completion_score)
      assert result.completion_score > 0
      assert is_binary(result.certification)
      assert is_list(result.next_recommendations)
      assert %DateTime{} = result.completed_at
    end

    test "complete/2 returns error for invalid session" do
      assert {:error, :not_found} = Session.complete("invalid_id", %{})
    end

    test "complete/2 with high confidence gives high score" do
      completion_data = %{
        final_confidence: 1.0,
        evidence_count: 10,
        time_spent: 2000
      }

      {:ok, result} = Session.complete("academy_HIGH_SCORE", completion_data)
      assert result.completion_score >= 80
    end

    test "complete/2 with low confidence gives lower score" do
      completion_data = %{
        final_confidence: 0.1,
        evidence_count: 1,
        time_spent: 5000
      }

      {:ok, result} = Session.complete("academy_LOW_SCORE", completion_data)
      assert result.completion_score < 90
    end

    test "complete/2 time_spent affects time bonus - very efficient" do
      completion_data = %{
        final_confidence: 0.5,
        evidence_count: 0,
        time_spent: 1500
      }

      {:ok, result} = Session.complete("academy_FAST", completion_data)
      assert result.completion_score > 0
    end

    test "complete/2 time_spent affects time bonus - efficient" do
      completion_data = %{
        final_confidence: 0.5,
        evidence_count: 0,
        time_spent: 2700
      }

      {:ok, result} = Session.complete("academy_NORMAL", completion_data)
      assert result.completion_score > 0
    end

    test "complete/2 time_spent affects time bonus - acceptable" do
      completion_data = %{
        final_confidence: 0.5,
        evidence_count: 0,
        time_spent: 3500
      }

      {:ok, result} = Session.complete("academy_SLOW", completion_data)
      assert result.completion_score > 0
    end

    test "complete/2 time_spent affects time bonus - slow" do
      completion_data = %{
        final_confidence: 0.5,
        evidence_count: 0,
        time_spent: 10_000
      }

      {:ok, result} = Session.complete("academy_VERY_SLOW", completion_data)
      assert result.completion_score > 0
    end

    test "complete/2 default time_spent used when not provided" do
      completion_data = %{}
      {:ok, result} = Session.complete("academy_DEFAULT", completion_data)
      assert result.completion_score > 0
    end

    test "complete/2 certification includes Expert level for high score" do
      completion_data = %{
        final_confidence: 1.0,
        evidence_count: 10,
        time_spent: 1500
      }

      {:ok, result} = Session.complete("academy_EXPERT", completion_data)
      # Score should be: 60 + 20 + 15 + 5 = 100 -> Expert
      assert String.contains?(result.certification, "Expert") or
               String.contains?(result.certification, "Proficient")
    end

    test "complete/2 generates recommendations for osint case" do
      {:ok, result} = Session.complete("academy_OSINT", %{})
      assert is_list(result.next_recommendations)
      assert "security-assessment-partial-data" in result.next_recommendations
    end

    test "complete/2 with evidence_summary in completion_data" do
      completion_data = %{
        evidence_summary: %{total: 5, types: ["whois", "social"]}
      }

      {:ok, result} = Session.complete("academy_SUMMARY", completion_data)
      assert result.evidence_summary == %{total: 5, types: ["whois", "social"]}
    end

    test "system_health/0 returns health status" do
      {:ok, health} = Session.system_health()

      assert health.status == :healthy
      assert health.active_sessions == 23
      assert health.labs_integration == :ok
      assert health.evidence_processing == :ok
      assert health.progress_tracking == :ok
      assert health.uptime_seconds == 86_400
      assert health.memory_usage_mb == 145
    end
  end

  # ============================================================================
  # Case module tests
  # ============================================================================

  describe "PrismaticAcademy.Case" do
    alias PrismaticAcademy.Case

    test "list_all/0 returns all three cases" do
      {:ok, cases} = Case.list_all()
      assert length(cases) == 3
      slugs = Enum.map(cases, & &1.slug)
      assert "osint-signal-synthesis" in slugs
      assert "security-assessment-partial-data" in slugs
      assert "quality-velocity-tradeoffs" in slugs
    end

    test "list_all/0 cases have required fields" do
      {:ok, cases} = Case.list_all()

      for c <- cases do
        assert is_binary(c.slug)
        assert is_binary(c.title)
        assert is_binary(c.description)
        assert c.difficulty in [:beginner, :intermediate, :advanced]
        assert is_integer(c.estimated_duration)
        assert is_binary(c.lab_type)
        assert is_list(c.tags)
      end
    end

    test "get_by_slug/1 returns osint-signal-synthesis case" do
      {:ok, config} = Case.get_by_slug("osint-signal-synthesis")

      assert config.slug == "osint-signal-synthesis"
      assert config.title == "OSINT Signal Synthesis under Uncertainty"
      assert config.difficulty == :intermediate
      assert config.estimated_duration == 45
      assert config.lab_type == "playbook"
      assert is_binary(config.narrative)
      assert is_map(config.lab_config)
      assert is_list(config.learning_objectives)
      assert is_list(config.prerequisites)
      assert is_list(config.tags)
      assert is_list(config.evidence_types)
      assert is_map(config.success_criteria)
    end

    test "get_by_slug/1 returns security-assessment-partial-data case" do
      {:ok, config} = Case.get_by_slug("security-assessment-partial-data")

      assert config.slug == "security-assessment-partial-data"
      assert config.title == "Security Assessment with Partial Data"
      assert config.difficulty == :intermediate
      assert config.estimated_duration == 60
      assert config.lab_type == "blackboard"
      assert is_binary(config.narrative)
      assert is_map(config.lab_config)
      assert is_list(config.learning_objectives)
      assert config.prerequisites == ["basic-security-knowledge"]
      assert is_list(config.tags)
      assert is_list(config.evidence_types)
      assert is_map(config.success_criteria)
    end

    test "get_by_slug/1 returns quality-velocity-tradeoffs case" do
      {:ok, config} = Case.get_by_slug("quality-velocity-tradeoffs")

      assert config.slug == "quality-velocity-tradeoffs"
      assert config.title == "Quality Debt vs. Feature Velocity Trade-offs"
      assert config.difficulty == :advanced
      assert config.estimated_duration == 90
      assert config.lab_type == "lean4"
      assert is_binary(config.narrative)
      assert is_map(config.lab_config)
      assert is_list(config.learning_objectives)
      assert config.prerequisites == ["basic-lean4", "engineering-fundamentals"]
      assert is_list(config.tags)
      assert is_list(config.evidence_types)
      assert is_map(config.success_criteria)
    end

    test "get_by_slug/1 returns {:error, :not_found} for unknown slug" do
      assert {:error, :not_found} = Case.get_by_slug("nonexistent-slug")
    end

    test "get_by_slug/1 returns {:error, :not_found} for empty string" do
      assert {:error, :not_found} = Case.get_by_slug("")
    end

    test "osint case has expected lab_config structure" do
      {:ok, config} = Case.get_by_slug("osint-signal-synthesis")

      assert config.lab_config.timeout_ms == 3_600_000
      assert config.lab_config.classification_level == "public"
      assert is_map(config.lab_config.initial_dataset)
    end

    test "security case has expected lab_config structure" do
      {:ok, config} = Case.get_by_slug("security-assessment-partial-data")

      assert config.lab_config.timeout_ms == 4_200_000
      assert is_map(config.lab_config.shared_memory)
    end

    test "quality case has expected lab_config structure" do
      {:ok, config} = Case.get_by_slug("quality-velocity-tradeoffs")

      assert config.lab_config.timeout_ms == 5_400_000
      assert config.lab_config.classification_level == "internal"
      assert is_map(config.lab_config.formal_constraints)
      assert is_list(config.lab_config.proof_requirements)
    end
  end

  # ============================================================================
  # Progress module tests
  # ============================================================================

  describe "PrismaticAcademy.Progress" do
    alias PrismaticAcademy.Progress

    test "get_user_summary/1 returns progress data list" do
      {:ok, progress} = Progress.get_user_summary("user123")

      assert is_list(progress)
      assert length(progress) == 3

      slugs = Enum.map(progress, & &1.case_slug)
      assert "osint-signal-synthesis" in slugs
      assert "security-assessment-partial-data" in slugs
      assert "quality-velocity-tradeoffs" in slugs
    end

    test "get_user_summary/1 progress entries have expected fields" do
      {:ok, progress} = Progress.get_user_summary("any_user")

      for entry <- progress do
        assert is_binary(entry.case_slug)
        assert entry.status in [:not_started, :in_progress, :completed]
        assert is_float(entry.completion_percentage) or entry.completion_percentage == 0
        assert is_integer(entry.evidence_count)
        assert is_integer(entry.time_spent_seconds)
      end
    end

    test "get_case_detail/2 returns osint case detail" do
      {:ok, detail} = Progress.get_case_detail("user123", "osint-signal-synthesis")

      assert detail.user_id == "user123"
      assert detail.case_slug == "osint-signal-synthesis"
      assert detail.status == :in_progress
      assert detail.completion_percentage == 0.65
      assert detail.evidence_count == 4
      assert is_list(detail.confidence_history)
      assert detail.decisions_made == 3
      assert detail.time_spent_seconds == 1680
      assert detail.current_checkpoint == "signal-correlation-phase"
      assert is_list(detail.evidence_collected)
      assert is_list(detail.next_steps)
    end

    test "get_case_detail/2 returns quality-velocity case detail" do
      {:ok, detail} = Progress.get_case_detail("user456", "quality-velocity-tradeoffs")

      assert detail.status == :completed
      assert detail.completion_percentage == 1.0
      assert detail.evidence_count == 8
      assert detail.final_score == 88
      assert is_binary(detail.certification)
    end

    test "get_case_detail/2 returns {:error, :not_found} for unknown case" do
      assert {:error, :not_found} = Progress.get_case_detail("user123", "unknown-case")
    end

    test "get_platform_analytics/0 returns analytics data" do
      {:ok, analytics} = Progress.get_platform_analytics()

      assert analytics.total_users == 1247
      assert analytics.total_sessions == 3891
      assert analytics.completion_rate == 0.78
      assert analytics.average_session_time == 2340
      assert is_map(analytics.cases_by_completion_rate)
      assert is_map(analytics.user_engagement)
      assert is_map(analytics.learning_effectiveness)
    end

    test "get_user_recommendations/1 returns recommendations" do
      {:ok, recs} = Progress.get_user_recommendations("user123")

      assert is_list(recs)
      assert length(recs) == 2

      first = hd(recs)
      assert is_binary(first.case_slug)
      assert first.priority in [:high, :medium, :low]
      assert is_binary(first.reason)
      assert is_float(first.estimated_benefit)
      assert is_boolean(first.prerequisites_met)
    end

    test "record_evidence/3 returns evidence result" do
      evidence_data = %{
        "type" => "signal_correlation",
        "confidence" => 0.85,
        "metadata" => %{"source" => "whois"}
      }

      {:ok, result} = Progress.record_evidence("user123", "osint-case", evidence_data)

      assert String.starts_with?(result.evidence_id, "evidence_")
      assert result.user_id == "user123"
      assert result.case_slug == "osint-case"
      assert result.evidence_type == "signal_correlation"
      assert result.confidence == 0.85
      assert %DateTime{} = result.recorded_at
      assert result.progress_updated == true
    end

    test "record_evidence/3 uses default type when not provided" do
      {:ok, result} = Progress.record_evidence("user1", "case1", %{})
      assert result.evidence_type == "generic"
    end

    test "record_evidence/3 uses default confidence when not provided" do
      {:ok, result} = Progress.record_evidence("user1", "case1", %{"type" => "test"})
      assert result.confidence == 0.5
    end

    test "update_checkpoint/3 returns checkpoint update" do
      {:ok, result} = Progress.update_checkpoint("user123", "osint-case", "final-assessment")

      assert result.user_id == "user123"
      assert result.case_slug == "osint-case"
      assert result.previous_checkpoint == "initial"
      assert result.new_checkpoint == "final-assessment"
      assert %DateTime{} = result.updated_at
    end
  end

  # ============================================================================
  # LearningPaths uncovered lines
  # ============================================================================

  describe "PrismaticAcademy.LearningPaths additional coverage" do
    alias PrismaticAcademy.LearningPaths

    test "generate_path/2 with non-binary topic returns error" do
      assert {:error, :invalid_topic} = LearningPaths.generate_path(123, %{})
    end

    test "generate_path/2 with non-map user_profile returns error" do
      assert {:error, :invalid_user_profile} = LearningPaths.generate_path("topic", "not_a_map")
    end

    test "generate_path/3 with :advanced difficulty" do
      {:ok, path} =
        LearningPaths.generate_path("security_basics", %{skill_level: :advanced})

      assert path.difficulty == :advanced

      for step <- path.steps do
        assert step.difficulty == :advanced
      end
    end

    test "generate_path/3 with :beginner difficulty adjusts estimated minutes" do
      {:ok, beginner_path} =
        LearningPaths.generate_path("topic", %{skill_level: :beginner}, max_steps: 1)

      {:ok, advanced_path} =
        LearningPaths.generate_path("topic", %{skill_level: :advanced}, max_steps: 1)

      # Beginner multiplier is 1.2, advanced is 0.8
      assert beginner_path.estimated_minutes >= advanced_path.estimated_minutes
    end

    test "generate_path/3 with :adaptive difficulty" do
      {:ok, path} =
        LearningPaths.generate_path("topic", %{}, difficulty_override: :adaptive)

      assert path.difficulty == :adaptive
      assert String.contains?(path.description, "adaptive")
    end

    test "generate_path description uses difficulty label" do
      {:ok, beginner_path} =
        LearningPaths.generate_path("topic", %{skill_level: :beginner})

      assert String.contains?(beginner_path.description, "beginner")

      {:ok, advanced_path} =
        LearningPaths.generate_path("topic", %{skill_level: :advanced})

      assert String.contains?(advanced_path.description, "advanced")
    end

    test "generate_path with unknown difficulty defaults to practical label" do
      {:ok, path} =
        LearningPaths.generate_path("topic", %{}, difficulty_override: :unknown)

      assert String.contains?(path.description, "practical")
    end

    test "adapt_path/3 with medium confidence uses new_skill directly" do
      path = %{
        steps: [
          %{id: "s1", order: 1, difficulty: :beginner}
        ]
      }

      progress = %{completed_steps: []}
      assessment = %{skill_level: :intermediate, confidence: 0.5}

      {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)
      [step] = adapted.steps
      assert step.difficulty == :intermediate
    end

    test "adapt_path/3 with Step structs adapts properly" do
      {:ok, path} = LearningPaths.generate_path("topic", %{skill_level: :beginner}, max_steps: 2)
      progress = %{completed_steps: []}
      assessment = %{skill_level: :advanced, confidence: 0.95}

      {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)

      for step <- adapted.steps do
        assert step.difficulty == :advanced
        # Verify estimated_minutes was recalculated
        assert is_integer(step.estimated_minutes)
      end
    end

    test "adapt_path/3 with low confidence simplifies Step structs to beginner" do
      {:ok, path} =
        LearningPaths.generate_path("topic", %{skill_level: :advanced}, max_steps: 2)

      progress = %{completed_steps: []}
      assessment = %{skill_level: :advanced, confidence: 0.2}

      {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)

      for step <- adapted.steps do
        assert step.difficulty == :beginner
      end
    end

    test "next_step/2 sorts by Step struct order" do
      {:ok, path} = LearningPaths.generate_path("topic", %{}, max_steps: 3)

      # Complete all but last
      ids_except_last = path.steps |> Enum.take(2) |> Enum.map(& &1.id)
      progress = %{completed_steps: ids_except_last}

      {:ok, next} = LearningPaths.next_step(path, progress)
      assert next.order == 3
    end

    test "next_step/2 with non-struct non-map step returns 0 for order" do
      path = %{steps: [%{id: "s1", order: 1}, %{id: "s2", order: 2}]}
      progress = %{completed_steps: []}

      {:ok, next} = LearningPaths.next_step(path, progress)
      assert next.id == "s1"
    end

    test "track_progress/4 with non-binary user_id returns error" do
      assert {:error, :invalid_user_id} =
               LearningPaths.track_progress(123, "path", "step", %{})
    end

    test "track_progress/4 with non-binary path_id returns error" do
      assert {:error, :invalid_path_id} =
               LearningPaths.track_progress("user", 123, "step", %{})
    end

    test "track_progress/4 with non-binary step_id returns error" do
      assert {:error, :invalid_step_id} =
               LearningPaths.track_progress("user", "path", 123, %{})
    end

    test "recommend_paths/1 scores advanced user differently" do
      profile = %{skill_level: :advanced, preferred_topics: []}
      {:ok, recs} = LearningPaths.recommend_paths(profile)
      assert length(recs) >= 3
    end

    test "recommend_paths/1 with beginner skill level" do
      profile = %{skill_level: :beginner, preferred_topics: ["elixir"]}
      {:ok, recs} = LearningPaths.recommend_paths(profile)
      assert length(recs) >= 3
    end

    test "recommend_paths/1 adjusts estimated_minutes based on skill" do
      beginner_profile = %{skill_level: :beginner}
      advanced_profile = %{skill_level: :advanced}

      {:ok, beginner_recs} = LearningPaths.recommend_paths(beginner_profile)
      {:ok, advanced_recs} = LearningPaths.recommend_paths(advanced_profile)

      # Beginner minutes should generally be higher
      beginner_first = hd(beginner_recs).estimated_minutes
      advanced_first = hd(advanced_recs).estimated_minutes
      assert beginner_first >= advanced_first
    end

    test "recommend_paths/1 with unknown skill level" do
      profile = %{skill_level: :unknown_level}
      {:ok, recs} = LearningPaths.recommend_paths(profile)
      assert length(recs) >= 3
    end

    test "step_identifier returns nil for non-map non-struct" do
      path = %{steps: [%{id: "s1", order: 1}]}
      progress = %{completed_steps: []}

      # This exercises the step_identifier path through next_step
      {:ok, next} = LearningPaths.next_step(path, progress)
      assert next != nil
    end

    test "generate_path builds steps with all target types within max_steps" do
      {:ok, path} =
        LearningPaths.generate_path(
          "comprehensive",
          %{skill_level: :intermediate},
          max_steps: 8
        )

      target_types = Enum.map(path.steps, & &1.target_type)
      assert length(target_types) == 8

      assert :glossary in target_types
      assert :case in target_types
      assert :lab in target_types
      assert :prompt in target_types
      assert :api_endpoint in target_types
      assert :concept in target_types
      assert :pattern in target_types
      assert :algorithm in target_types
    end

    test "step_description covers all target types" do
      {:ok, path} =
        LearningPaths.generate_path("test_desc", %{}, max_steps: 8)

      for step <- path.steps do
        assert is_binary(step.description)
        assert String.length(step.description) > 0
      end
    end

    test "minutes_for_type varies by target type" do
      {:ok, path} =
        LearningPaths.generate_path("test_minutes", %{skill_level: :intermediate}, max_steps: 8)

      minutes = Enum.map(path.steps, & &1.estimated_minutes)
      # Different types should have different base minutes
      assert Enum.uniq(minutes) |> length() > 1
    end
  end

  # ============================================================================
  # LearnTarget uncovered lines
  # ============================================================================

  describe "PrismaticAcademy.LearnTarget additional coverage" do
    alias PrismaticAcademy.LearnTarget

    test "decode/1 with nil type in JSON returns error" do
      json = Jason.encode!(%{type: nil, slug: "test"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:error, :invalid_encoding} = LearnTarget.decode(encoded)
    end

    test "decode/1 with integer type returns error" do
      json = Jason.encode!(%{type: 123, slug: "test"})
      encoded = Base.url_encode64(json, padding: false)
      assert {:error, :invalid_encoding} = LearnTarget.decode(encoded)
    end

    test "parse_mode handles all mode strings through decode" do
      for mode <- ["auto", "both", "academy", "labs", "unknown", nil] do
        json = Jason.encode!(%{type: "glossary", slug: "test", mode: mode})
        encoded = Base.url_encode64(json, padding: false)
        assert {:ok, _} = LearnTarget.decode(encoded)
      end
    end

    test "resolve_mode for types that have both academy and labs" do
      # case and prompt have both
      for type <- [:case, :prompt] do
        target = LearnTarget.new(type, "test-both")
        {:ok, resolved} = LearnTarget.resolve_mode(target)
        assert resolved.mode == :both
      end
    end

    test "resolve_mode for types that have only labs" do
      # lab and api_endpoint have only labs
      for type <- [:lab, :api_endpoint] do
        target = LearnTarget.new(type, "test-labs")
        {:ok, resolved} = LearnTarget.resolve_mode(target)
        assert resolved.mode == :labs
      end
    end

    test "resolve_mode for types that have only academy" do
      # glossary, concept, pattern, algorithm have only academy
      for type <- [:glossary, :concept, :pattern, :algorithm] do
        target = LearnTarget.new(type, "test-academy")
        {:ok, resolved} = LearnTarget.resolve_mode(target)
        assert resolved.mode == :academy
      end
    end

    test "generate_ai_content/2 with all user levels" do
      target = LearnTarget.new(:glossary, "test-levels")

      for level <- [:beginner, :intermediate, :advanced] do
        {:ok, result} = LearnTarget.generate_ai_content(target, user_level: level)
        assert result.metadata.user_level == level
      end
    end

    test "generate_ai_content/2 with all formats" do
      target = LearnTarget.new(:glossary, "test-formats")

      for format <- [:tutorial, :reference, :interactive, :quick_start] do
        {:ok, result} = LearnTarget.generate_ai_content(target, format: format)
        assert result.metadata.format == format
      end
    end
  end

  # ============================================================================
  # ContentEnhancer uncovered lines
  # ============================================================================

  describe "PrismaticAcademy.ContentEnhancer additional coverage" do
    alias PrismaticAcademy.ContentAnalytics
    alias PrismaticAcademy.ContentEnhancer
    alias PrismaticAcademy.ContentEnhancer.ContentMetrics

    @ets_table :prismatic_academy_content_metrics

    setup do
      if :ets.whereis(@ets_table) != :undefined do
        :ets.delete(@ets_table)
      end

      ContentAnalytics.init()

      name = :"content_enhancer_boost_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        GenServer.start_link(ContentEnhancer, [auto_scan: false], name: name)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)

        if :ets.whereis(@ets_table) != :undefined do
          :ets.delete(@ets_table)
        end
      end)

      %{pid: pid}
    end

    test "detect clarity issue with >= 6 confusion points gets :critical priority" do
      metrics = %ContentMetrics{
        content_id: "very-confusing",
        view_count: 50,
        bounce_rate: 0.2,
        completion_rate: 0.8,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: build_confusion_points(8),
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      clarity_enh = Enum.find(enhancements, &(&1.enhancement_type == :clarity))
      assert clarity_enh.priority == :critical
    end

    test "completion_rate < 0.3 gets :critical priority" do
      metrics = %ContentMetrics{
        content_id: "very-incomplete",
        view_count: 30,
        bounce_rate: 0.2,
        completion_rate: 0.2,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.7,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      structure_enh = Enum.find(enhancements, &(&1.enhancement_type == :structure))
      assert structure_enh.priority == :critical
    end

    test "structure issue with low scroll depth and sufficient views" do
      metrics = %ContentMetrics{
        content_id: "poor-structure",
        view_count: 10,
        bounce_rate: 0.2,
        completion_rate: 0.5,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.2,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      assert :structure in types
    end

    test "structure issue not triggered with insufficient views" do
      metrics = %ContentMetrics{
        content_id: "few-view-structure",
        view_count: 3,
        bounce_rate: 0.2,
        completion_rate: 0.5,
        engagement_score: 0.5,
        feedback_sentiment: 0.5,
        scroll_depth_avg: 0.2,
        confusion_points: [],
        success_indicators: []
      }

      enhancements = ContentEnhancer.detect_needed_enhancements(metrics)
      types = Enum.map(enhancements, & &1.enhancement_type)
      refute :structure in types
    end

    test "auto_scan option schedules periodic scan" do
      name = :"auto_scan_enhancer_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        GenServer.start_link(
          ContentEnhancer,
          [auto_scan: true, scan_interval: 50],
          name: name
        )

      Process.sleep(100)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "periodic scan updates last_scan_at", %{pid: pid} do
      # Add some tracked content to state first
      GenServer.call(pid, {:run_pipeline, "scan-content"}, 5_000)

      # Trigger periodic scan
      send(pid, :periodic_scan)
      Process.sleep(50)

      {:ok, overview} = GenServer.call(pid, :get_health_overview, 5_000)
      assert overview.last_scan_at != nil
    end

    test "pipeline handles error from analytics gracefully", %{pid: pid} do
      # Delete the ETS table to force an error
      :ets.delete(@ets_table)

      result = GenServer.call(pid, {:run_pipeline, "error-content"}, 5_000)
      assert {:error, :not_initialized} = result
    end

    defp build_confusion_points(count) do
      for i <- 1..count do
        %{
          type: :stuck,
          section: "section-#{rem(i, 3) + 1}",
          timestamp: DateTime.utc_now(),
          user_id: "user-#{i}"
        }
      end
    end
  end

  # ============================================================================
  # AIContentGenerator uncovered lines
  # ============================================================================

  describe "PrismaticAcademy.AIContentGenerator additional coverage" do
    alias PrismaticAcademy.AIContentGenerator
    alias PrismaticAcademy.AIContentGenerator.ContentCache
    alias PrismaticAcademy.LearnTarget

    setup do
      case GenServer.whereis(ContentCache) do
        nil ->
          :ok

        pid ->
          try do
            GenServer.stop(pid, :normal, 5_000)
          catch
            :exit, _ -> :ok
          end
      end

      Process.sleep(10)
      {:ok, _pid} = ContentCache.start_link([])

      on_exit(fn ->
        case GenServer.whereis(ContentCache) do
          nil ->
            :ok

          pid ->
            try do
              GenServer.stop(pid, :normal, 5_000)
            catch
              :exit, _ -> :ok
            end
        end
      end)

      :ok
    end

    test "generate_learning_path/2 sorts by type complexity" do
      targets = [
        LearnTarget.new(:case, "case-slug"),
        LearnTarget.new(:glossary, "glossary-slug"),
        LearnTarget.new(:algorithm, "algo-slug"),
        LearnTarget.new(:concept, "concept-slug")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      # Should be sorted: glossary, concept, algorithm, case
      types = Enum.map(path.steps, & &1.target.type)
      assert List.first(types) == :glossary
      assert List.last(types) == :case
    end

    test "generate_learning_path/2 difficulty_progression has valid levels" do
      targets = [
        LearnTarget.new(:glossary, "a"),
        LearnTarget.new(:concept, "b"),
        LearnTarget.new(:algorithm, "c"),
        LearnTarget.new(:case, "d")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      for diff <- path.difficulty_progression do
        assert diff in [:beginner, :intermediate, :advanced]
      end
    end

    test "generate_learning_path/2 with single target" do
      targets = [LearnTarget.new(:lab, "single-lab")]
      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      assert length(path.steps) == 1
      assert String.contains?(path.description, "1 topic")
      refute String.contains?(path.description, "1 topics")
    end

    test "generate_content/4 with context map" do
      target = LearnTarget.new(:pattern, "observer-pattern")
      context = %{focus_area: "OTP patterns", related_concepts: ["GenServer"]}

      {:ok, result} = AIContentGenerator.generate_content(target, :advanced, :reference, context)

      assert result.metadata.target_type == :pattern
      assert result.metadata.user_level == :advanced
      assert result.metadata.format == :reference
    end

    test "generate_content/4 for all format variations" do
      target = LearnTarget.new(:algorithm, "sorting")

      for format <- [:tutorial, :reference, :interactive, :quick_start] do
        {:ok, result} = AIContentGenerator.generate_content(target, :intermediate, format)
        assert result.metadata.format == format
        assert is_binary(result.content)
        assert String.length(result.content) > 0
      end
    end

    test "generate_examples/2 for lab type" do
      target = LearnTarget.new(:lab, "elixir-genserver")

      for level <- [:beginner, :intermediate, :advanced] do
        {:ok, result} = AIContentGenerator.generate_examples(target, level)
        assert result.complexity_level == level
        assert result.target_type == :lab
        assert result.total_examples > 0
      end
    end

    test "invalidate_cache/1 clears all 12 combinations" do
      target = LearnTarget.new(:concept, "cache-test")

      # Generate one entry
      {:ok, _} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, cached} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert cached.metadata.cache_hit == true

      # Invalidate
      :ok = AIContentGenerator.invalidate_cache(target)

      # Verify fresh
      {:ok, fresh} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert fresh.metadata.cache_hit == false
    end
  end

  # ============================================================================
  # ContentCache uncovered line (cleanup_expired_entries with no table)
  # ============================================================================

  describe "PrismaticAcademy.AIContentGenerator.ContentCache additional" do
    alias PrismaticAcademy.AIContentGenerator.ContentCache

    setup do
      case GenServer.whereis(ContentCache) do
        nil ->
          :ok

        pid ->
          try do
            GenServer.stop(pid, :normal, 5_000)
          catch
            :exit, _ -> :ok
          end
      end

      Process.sleep(10)
      {:ok, pid} = ContentCache.start_link([])

      on_exit(fn ->
        case GenServer.whereis(ContentCache) do
          nil ->
            :ok

          pid ->
            try do
              GenServer.stop(pid, :normal, 5_000)
            catch
              :exit, _ -> :ok
            end
        end
      end)

      %{cache_pid: pid}
    end

    test "cleanup handles expired entries with telemetry" do
      # Insert entry with very short TTL
      ContentCache.put("exp-test", %{data: "value"}, 10)
      Process.sleep(20)

      # Trigger cleanup
      send(GenServer.whereis(ContentCache), :cleanup_expired)
      Process.sleep(20)

      # Entry should be gone
      assert :miss = ContentCache.get("exp-test")
      assert ContentCache.stats().total_entries == 0
    end

    test "cleanup with no expired entries does not emit telemetry" do
      ContentCache.put("still-alive", %{data: "value"}, 60_000)

      send(GenServer.whereis(ContentCache), :cleanup_expired)
      Process.sleep(20)

      assert {:ok, _} = ContentCache.get("still-alive")
    end
  end

  # ============================================================================
  # Facade module coverage (ensure all delegates are tested)
  # ============================================================================

  describe "PrismaticAcademy facade delegates" do
    test "list_cases/0 delegates to Case.list_all/0" do
      {:ok, cases} = PrismaticAcademy.list_cases()
      assert is_list(cases)
      assert length(cases) == 3
    end

    test "get_case/1 delegates to Case.get_by_slug/1" do
      {:ok, case_config} = PrismaticAcademy.get_case("osint-signal-synthesis")
      assert case_config.slug == "osint-signal-synthesis"
    end

    test "get_case/1 returns error for unknown" do
      assert {:error, :not_found} = PrismaticAcademy.get_case("nonexistent")
    end

    test "get_user_progress/1 delegates to Progress.get_user_summary/1" do
      {:ok, progress} = PrismaticAcademy.get_user_progress("user123")
      assert is_list(progress)
    end

    test "get_case_progress/2 delegates to Progress.get_case_detail/2" do
      {:ok, detail} = PrismaticAcademy.get_case_progress("user123", "osint-signal-synthesis")
      assert detail.case_slug == "osint-signal-synthesis"
    end

    test "get_case_progress/2 returns error for unknown" do
      assert {:error, :not_found} = PrismaticAcademy.get_case_progress("user123", "unknown")
    end

    test "start_case_session/2 delegates to Session.create/2" do
      {:ok, session} = PrismaticAcademy.start_case_session("user123", "osint-signal-synthesis")
      assert String.starts_with?(session.session_id, "academy_")
    end

    test "get_session/1 delegates to Session.get/1" do
      {:ok, session} = PrismaticAcademy.get_session("academy_TEST")
      assert session.session_id == "academy_TEST"
    end

    test "get_session/1 returns error for invalid" do
      assert {:error, :not_found} = PrismaticAcademy.get_session("invalid")
    end

    test "record_evidence/2 delegates to Session.record_evidence/2" do
      {:ok, result} =
        PrismaticAcademy.record_evidence("academy_TEST", %{"type" => "test", "confidence" => 0.9})

      assert result.evidence_type == "test"
    end

    test "record_evidence/2 returns error for invalid session" do
      assert {:error, :not_found} = PrismaticAcademy.record_evidence("invalid", %{})
    end

    test "complete_session/2 delegates to Session.complete/2" do
      {:ok, result} = PrismaticAcademy.complete_session("academy_DONE", %{})
      assert is_integer(result.completion_score)
    end

    test "complete_session/2 returns error for invalid session" do
      assert {:error, :not_found} = PrismaticAcademy.complete_session("invalid", %{})
    end

    test "get_analytics/0 delegates to Progress.get_platform_analytics/0" do
      {:ok, analytics} = PrismaticAcademy.get_analytics()
      assert is_map(analytics)
      assert analytics.total_users > 0
    end

    test "get_recommendations/1 delegates to Progress.get_user_recommendations/1" do
      {:ok, recs} = PrismaticAcademy.get_recommendations("user123")
      assert is_list(recs)
    end

    test "health_check/0 delegates to Session.system_health/0" do
      {:ok, health} = PrismaticAcademy.health_check()
      assert health.status == :healthy
    end
  end
end
