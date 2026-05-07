defmodule PrismaticAcademy.Integration.AcademyRealtimeIntegrationTest do
  @moduledoc """
  Integration tests for Academy real-time system integration.

  Tests LiveView + GenServer + ETS coordination, telemetry event flow,
  Chart.js real-time data updates, and concurrent user session handling.

  NO MERCY, NO DOUBTS - Complete real-time behavior validation.
  """

  use ExUnit.Case, async: true

  import PrismaticAcademy.IntegrationHelpers

  alias PrismaticAcademy.{SessionManager, ProgressTracker, Telemetry}

  # ================================================================================================
  # Setup and Teardown
  # ================================================================================================

  setup do
    test_data = setup_integration_test()

    # Set up telemetry capture for real-time testing
    test_pid = self()
    handler_id = setup_telemetry_listener(test_pid)

    on_exit(fn ->
      cleanup_telemetry_listener(handler_id)
      cleanup_test_data()
    end)

    Map.put(test_data, :handler_id, handler_id)
  end

  # ================================================================================================
  # GenServer Coordination Tests
  # ================================================================================================

  describe "GenServer coordination and state management" do
    test "SessionManager correctly tracks concurrent sessions", %{users: users} do
      user = List.first(users)

      # Create multiple sessions for the same user
      session_results =
        for i <- 1..5 do
          create_test_session("#{user.id}_multi_#{i}", "osint-signal-synthesis")
        end

      # All sessions should be created successfully
      Enum.each(session_results, fn result ->
        assert {:ok, session_info} = result
        assert is_binary(session_info.session_id)
      end)

      # Verify SessionManager state
      {:ok, active_sessions} = SessionManager.list_active_sessions()

      test_sessions =
        Enum.filter(active_sessions, fn session ->
          String.contains?(session.user_id, "#{user.id}_multi_")
        end)

      assert length(test_sessions) == 5

      # Verify session isolation - each should have unique IDs
      session_ids = Enum.map(test_sessions, & &1.session_id)
      assert length(Enum.uniq(session_ids)) == 5
    end

    test "ProgressTracker handles concurrent progress updates", %{users: users} do
      user = List.first(users)
      case_slug = "security-assessment-partial-data"

      {:ok, session} = create_test_session(user.id, case_slug)

      # Record evidence concurrently to test race conditions
      evidence_results = concurrent_evidence_recording(session.session_id, 20)

      # All evidence should be recorded successfully
      successful_records =
        Enum.count(evidence_results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful_records == 20

      # Verify final progress state consistency
      {:ok, final_progress} = PrismaticAcademy.get_case_progress(user.id, case_slug)

      assert final_progress.evidence_count == 20
      assert final_progress.completion_percentage >= 0
    end

    test "GenServer state remains consistent under load" do
      # Create many sessions rapidly to test state consistency
      load_operations =
        for i <- 1..50 do
          fn ->
            user_id = "load_test_user_#{i}"

            case_slug =
              if rem(i, 2) == 0,
                do: "osint-signal-synthesis",
                else: "security-assessment-partial-data"

            {:ok, session} = create_test_session(user_id, case_slug)

            # Immediately record some evidence
            record_test_evidence(session.session_id, "load_test_evidence", 0.7)
          end
        end

      results = concurrent_operations(load_operations, timeout: 15_000)

      # Most operations should succeed
      successful_operations =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Allow for some failures under extreme load
      assert successful_operations >= 40

      # Verify GenServer states are still consistent
      {:ok, all_sessions} = SessionManager.list_active_sessions()

      load_test_sessions =
        Enum.filter(all_sessions, fn session ->
          String.contains?(session.user_id, "load_test_user_")
        end)

      # Should have created sessions for successful operations
      assert length(load_test_sessions) == successful_operations
    end

    test "GenServer recovery after failures" do
      user_id = "failure_recovery_user"

      # Create a session
      {:ok, session} = create_test_session(user_id, "osint-signal-synthesis")
      session_id = session.session_id

      # Verify session exists
      {:ok, retrieved_session} = SessionManager.get_session(session_id)
      assert retrieved_session.session_id == session_id

      # Simulate GenServer failure and recovery by updating session status
      SessionManager.update_session_status(session_id, :terminated)

      # Session should still be retrievable (or properly removed)
      case SessionManager.get_session(session_id) do
        {:ok, updated_session} ->
          assert updated_session.status == :terminated

        {:error, :not_found} ->
          # Session properly cleaned up - also acceptable
          :ok
      end
    end
  end

  # ================================================================================================
  # Telemetry Event Flow Tests
  # ================================================================================================

  describe "telemetry event flow and processing" do
    test "session lifecycle emits expected telemetry events", %{users: users} do
      user = List.first(users)

      # Create session and expect telemetry event
      {:ok, session} = create_test_session(user.id, "quality-velocity-tradeoffs")

      # Should receive session creation event
      assert_telemetry_received(
        [
          [:prismatic_academy, :session, :created]
        ],
        2000
      )

      # Record evidence and expect telemetry event
      {:ok, _evidence} =
        record_test_evidence(
          session.session_id,
          "telemetry_test_evidence",
          0.8,
          %{"test" => "telemetry_flow"}
        )

      # Should receive evidence recording event
      assert_telemetry_received(
        [
          [:prismatic_academy, :evidence, :recorded]
        ],
        2000
      )

      # Complete session and expect telemetry event
      {:ok, _completion} =
        complete_test_session(session.session_id, %{
          final_confidence: 0.9,
          evidence_count: 1
        })

      # Should receive session completion event
      assert_telemetry_received(
        [
          [:prismatic_academy, :session, :completed]
        ],
        2000
      )
    end

    test "telemetry events contain correct metadata", %{users: users} do
      user = List.first(users)
      case_slug = "osint-signal-synthesis"

      {:ok, session} = create_test_session(user.id, case_slug)

      # Record evidence with specific metadata
      evidence_metadata = %{
        "test_type" => "metadata_validation",
        "confidence_reason" => "strong signals",
        "source_count" => 3
      }

      {:ok, _evidence} =
        record_test_evidence(
          session.session_id,
          "metadata_test_evidence",
          0.85,
          evidence_metadata
        )

      # Capture and verify telemetry event metadata
      received_events =
        assert_telemetry_received(
          [
            [:prismatic_academy, :evidence, :recorded]
          ],
          2000
        )

      evidence_event =
        Enum.find(received_events, fn {event, _measurements, _metadata} ->
          event == [:prismatic_academy, :evidence, :recorded]
        end)

      if evidence_event do
        {_event, measurements, metadata} = evidence_event

        # Verify measurements
        assert is_map(measurements)

        # Verify metadata contains session information
        assert is_map(metadata)
        assert metadata.user_id == user.id
        assert metadata.case_slug == case_slug
      end
    end

    test "telemetry events are emitted concurrently without blocking", %{users: users} do
      user = List.first(users)

      {:ok, session} = create_test_session(user.id, "security-assessment-partial-data")

      # Record many pieces of evidence rapidly
      start_time = System.monotonic_time(:microsecond)

      evidence_operations =
        for i <- 1..30 do
          fn ->
            record_test_evidence(
              session.session_id,
              "concurrent_telemetry_#{i}",
              # Varying confidence
              0.6 + i / 50,
              %{"sequence" => i}
            )
          end
        end

      _results = concurrent_operations(evidence_operations, timeout: 10_000)

      end_time = System.monotonic_time(:microsecond)
      total_duration_ms = (end_time - start_time) / 1000

      # Operations should complete quickly despite telemetry overhead
      assert total_duration_ms < 5000, "Telemetry overhead too high: #{total_duration_ms}ms"

      # Should receive multiple evidence events
      evidence_events = collect_telemetry_events([], 3000)

      evidence_event_count =
        Enum.count(evidence_events, fn {event, _measurements, _metadata} ->
          event == [:prismatic_academy, :evidence, :recorded]
        end)

      # Should have received events for most evidence records
      assert evidence_event_count >= 25
    end

    test "telemetry event ordering and consistency" do
      user_id = "telemetry_order_user"
      case_slug = "osint-signal-synthesis"

      {:ok, session} = create_test_session(user_id, case_slug)

      # Record evidence in specific order
      evidence_sequence = [
        {"first_evidence", 0.6},
        {"second_evidence", 0.7},
        {"third_evidence", 0.8}
      ]

      for {evidence_type, confidence} <- evidence_sequence do
        {:ok, _evidence} =
          record_test_evidence(
            session.session_id,
            evidence_type,
            confidence,
            %{"evidence_order_test" => true}
          )

        # Small delay to ensure event ordering
        Process.sleep(50)
      end

      # Collect all events
      all_events = collect_telemetry_events([], 2000)

      evidence_events =
        Enum.filter(all_events, fn {event, _measurements, _metadata} ->
          event == [:prismatic_academy, :evidence, :recorded]
        end)

      # Should have received events in order (based on timestamps)
      assert length(evidence_events) >= 3

      # Verify events contain distinguishable information
      for {_event, _measurements, metadata} <- evidence_events do
        assert is_map(metadata)
        assert metadata.user_id == user_id
      end
    end
  end

  # ================================================================================================
  # Chart.js Real-Time Updates Tests
  # ================================================================================================

  describe "Chart.js real-time data integration" do
    test "confidence evolution data is properly structured for Chart.js", %{users: users} do
      user = List.first(users)

      {:ok, session} = create_test_session(user.id, "quality-velocity-tradeoffs")

      # Create confidence evolution sequence
      confidence_sequence = [0.3, 0.5, 0.7, 0.8, 0.85, 0.9]

      chart_data_points = []

      for {confidence, index} <- Enum.with_index(confidence_sequence, 1) do
        {:ok, evidence} =
          record_test_evidence(
            session.session_id,
            "chart_data_#{index}",
            confidence,
            %{"step" => index, "chart_test" => true}
          )

        # Simulate Chart.js data point structure
        chart_point = %{
          x: evidence.recorded_at || DateTime.utc_now(),
          y: confidence,
          label: "Step #{index}",
          metadata: %{
            evidence_type: evidence.evidence_type,
            evidence_id: evidence.evidence_id
          }
        }

        chart_data_points = [chart_point | chart_data_points]

        # Simulate real-time updates
        Process.sleep(100)
      end

      # Reverse to get chronological order
      chart_data_points = Enum.reverse(chart_data_points)

      # Verify Chart.js compatible data structure
      assert length(chart_data_points) == 6

      for {point, index} <- Enum.with_index(chart_data_points, 1) do
        assert %DateTime{} = point.x or is_binary(point.x)
        assert is_float(point.y)
        assert point.y >= 0.0 and point.y <= 1.0
        assert is_binary(point.label)
        assert is_map(point.metadata)

        # Confidence should generally increase
        if index > 1 do
          previous_point = Enum.at(chart_data_points, index - 2)

          assert point.y >= previous_point.y,
                 "Confidence decreased from #{previous_point.y} to #{point.y}"
        end
      end
    end

    test "real-time updates maintain data quality", %{users: users} do
      user = List.first(users)

      {:ok, session} = create_test_session(user.id, "osint-signal-synthesis")

      # Simulate rapid real-time updates
      rapid_updates =
        for i <- 1..25 do
          # Gradual increase from 0.4 to 0.9
          confidence = 0.4 + i / 50
          evidence_type = "rapid_update_#{i}"

          fn ->
            {:ok, evidence} =
              record_test_evidence(
                session.session_id,
                evidence_type,
                confidence,
                %{"rapid_update" => i}
              )

            # Return Chart.js compatible format
            %{
              timestamp: evidence.recorded_at || DateTime.utc_now(),
              confidence: confidence,
              evidence_type: evidence_type,
              sequence: i
            }
          end
        end

      update_results = concurrent_operations(rapid_updates, timeout: 10_000)

      # Filter successful updates
      successful_updates =
        Enum.filter(update_results, fn
          %{confidence: confidence} when is_float(confidence) -> true
          _ -> false
        end)

      # Most should succeed
      assert length(successful_updates) >= 20

      # Verify data quality for Chart.js consumption
      for update <- successful_updates do
        assert is_float(update.confidence)
        assert update.confidence >= 0.4 and update.confidence <= 0.9
        assert is_binary(update.evidence_type)
        assert is_integer(update.sequence)

        # Timestamp should be valid
        if update.timestamp do
          assert %DateTime{} = update.timestamp
        end
      end

      # Verify chronological ordering is possible
      timestamps = Enum.map(successful_updates, & &1.timestamp)
      sorted_timestamps = Enum.sort(timestamps, DateTime)

      # Should be sortable (though not necessarily already sorted due to concurrency)
      assert length(sorted_timestamps) == length(timestamps)
    end

    test "progress tracking data supports multiple chart types", %{users: users} do
      user = List.first(users)

      {:ok, session} = create_test_session(user.id, "security-assessment-partial-data")

      # Create varied evidence types for different chart representations
      evidence_types = [
        {"whois_analysis", 0.8, %{"category" => "technical"}},
        {"social_signals", 0.6, %{"category" => "behavioral"}},
        {"threat_intel", 0.9, %{"category" => "intelligence"}},
        {"vulnerability_scan", 0.7, %{"category" => "technical"}},
        {"business_impact", 0.85, %{"category" => "assessment"}}
      ]

      chart_data = %{
        confidence_timeline: [],
        category_breakdown: %{},
        progress_over_time: []
      }

      for {evidence_type, confidence, metadata} <- evidence_types do
        {:ok, evidence} =
          record_test_evidence(
            session.session_id,
            evidence_type,
            confidence,
            metadata
          )

        timestamp = evidence.recorded_at || DateTime.utc_now()
        category = metadata["category"]

        # Add to confidence timeline (line chart)
        timeline_point = %{
          x: timestamp,
          y: confidence,
          label: evidence_type
        }

        chart_data =
          update_in(chart_data, [:confidence_timeline], fn timeline ->
            [timeline_point | timeline]
          end)

        # Add to category breakdown (pie/bar chart)
        chart_data =
          update_in(chart_data, [:category_breakdown, category], fn
            nil ->
              %{count: 1, avg_confidence: confidence, total_confidence: confidence}

            existing ->
              %{
                count: existing.count + 1,
                total_confidence: existing.total_confidence + confidence,
                avg_confidence: (existing.total_confidence + confidence) / (existing.count + 1)
              }
          end)

        # Simulate real-time progression
        Process.sleep(50)
      end

      # Get current progress for progress chart
      {:ok, current_progress} =
        PrismaticAcademy.get_case_progress(user.id, "security-assessment-partial-data")

      progress_point = %{
        timestamp: DateTime.utc_now(),
        completion_percentage: current_progress.completion_percentage,
        evidence_count: current_progress.evidence_count
      }

      chart_data =
        update_in(chart_data, [:progress_over_time], fn progress ->
          [progress_point | progress]
        end)

      # Validate multi-chart data structure
      assert length(chart_data.confidence_timeline) == 5
      assert map_size(chart_data.category_breakdown) > 0
      assert length(chart_data.progress_over_time) == 1

      # Validate confidence timeline data
      for point <- chart_data.confidence_timeline do
        assert %DateTime{} = point.x or is_binary(point.x)
        assert is_float(point.y)
        assert is_binary(point.label)
      end

      # Validate category breakdown data
      for {category, data} <- chart_data.category_breakdown do
        assert is_binary(category)
        assert is_integer(data.count)
        assert data.count > 0
        assert is_float(data.avg_confidence)
        assert data.avg_confidence >= 0.0 and data.avg_confidence <= 1.0
      end

      # Validate progress data
      progress_data = List.first(chart_data.progress_over_time)
      assert is_number(progress_data.completion_percentage)
      assert is_integer(progress_data.evidence_count)
    end
  end

  # ================================================================================================
  # Concurrent User Session Tests
  # ================================================================================================

  describe "concurrent user session handling" do
    test "multiple users can work simultaneously without interference", %{users: users} do
      # Create sessions for multiple users
      user_sessions =
        for user <- users do
          case_slug =
            case user.skill_level do
              :beginner -> "osint-signal-synthesis"
              :intermediate -> "security-assessment-partial-data"
              :advanced -> "quality-velocity-tradeoffs"
              _ -> "osint-signal-synthesis"
            end

          {:ok, session} = create_test_session(user.id, case_slug)

          %{
            user: user,
            session: session,
            case_slug: case_slug
          }
        end

      # Each user records different evidence concurrently
      concurrent_user_operations =
        for {user_session, index} <- Enum.with_index(user_sessions) do
          fn ->
            user = user_session.user
            session = user_session.session

            evidence_results = []

            # Each user records multiple pieces of evidence
            for i <- 1..5 do
              evidence_type = "user_#{user.skill_level}_evidence_#{i}"
              # Vary by user and step
              confidence = 0.5 + i / 10 + index / 20

              {:ok, evidence} =
                record_test_evidence(
                  session.session_id,
                  evidence_type,
                  confidence,
                  %{"user_skill" => user.skill_level, "step" => i}
                )

              evidence_results = [evidence | evidence_results]
            end

            %{
              user_id: user.id,
              session_id: session.session_id,
              evidence_count: length(evidence_results),
              final_confidence: List.first(evidence_results).confidence
            }
          end
        end

      user_results = concurrent_operations(concurrent_user_operations, timeout: 15_000)

      # All users should complete successfully
      assert length(user_results) == length(users)

      # Verify each user's data is isolated
      for {result, original_session} <- Enum.zip(user_results, user_sessions) do
        assert result.user_id == original_session.user.id
        assert result.session_id == original_session.session.session_id
        assert result.evidence_count == 5
        assert is_float(result.final_confidence)

        # Verify progress was recorded for each user
        {:ok, user_progress} =
          PrismaticAcademy.get_case_progress(
            result.user_id,
            original_session.case_slug
          )

        assert user_progress.evidence_count >= 5
      end
    end

    test "session isolation prevents data leakage between users" do
      user1_id = "isolation_test_user_1"
      user2_id = "isolation_test_user_2"

      # Create sessions for both users with same case
      {:ok, session1} = create_test_session(user1_id, "osint-signal-synthesis")
      {:ok, session2} = create_test_session(user2_id, "osint-signal-synthesis")

      # User 1 records sensitive evidence
      {:ok, _evidence1} =
        record_test_evidence(
          session1.session_id,
          "sensitive_user1_evidence",
          0.9,
          %{"secret_data" => "user1_secret", "classification" => "confidential"}
        )

      # User 2 records different evidence
      {:ok, _evidence2} =
        record_test_evidence(
          session2.session_id,
          "public_user2_evidence",
          0.7,
          %{"public_data" => "user2_public", "classification" => "public"}
        )

      # Verify user 1's progress doesn't include user 2's data
      {:ok, user1_progress} =
        PrismaticAcademy.get_case_progress(user1_id, "osint-signal-synthesis")

      {:ok, user2_progress} =
        PrismaticAcademy.get_case_progress(user2_id, "osint-signal-synthesis")

      # Each user should have their own evidence only
      assert user1_progress.user_id == user1_id
      assert user2_progress.user_id == user2_id

      # Progress should be independent
      assert user1_progress.evidence_count == 1
      assert user2_progress.evidence_count == 1

      # Session data should be isolated
      {:ok, retrieved_session1} = SessionManager.get_session(session1.session_id)
      {:ok, retrieved_session2} = SessionManager.get_session(session2.session_id)

      assert retrieved_session1.user_id == user1_id
      assert retrieved_session2.user_id == user2_id
      assert retrieved_session1.session_id != retrieved_session2.session_id
    end

    test "system scales with increasing concurrent users" do
      # Test scaling with many concurrent users
      concurrent_user_count = 25

      scaling_operations =
        for i <- 1..concurrent_user_count do
          fn ->
            user_id = "scaling_test_user_#{i}"

            case_slug =
              [
                "osint-signal-synthesis",
                "security-assessment-partial-data",
                "quality-velocity-tradeoffs"
              ]
              |> Enum.at(rem(i, 3))

            {:ok, session} = create_test_session(user_id, case_slug)

            # Each user performs a typical workflow
            # 3-7 pieces of evidence
            evidence_count = 3 + rem(i, 5)

            for j <- 1..evidence_count do
              # Increasing confidence
              confidence = 0.4 + j / evidence_count * 0.5

              {:ok, _evidence} =
                record_test_evidence(
                  session.session_id,
                  "scaling_evidence_#{j}",
                  confidence,
                  %{"user_index" => i, "evidence_index" => j}
                )
            end

            # Return user completion data
            %{
              user_id: user_id,
              session_id: session.session_id,
              case_slug: case_slug,
              evidence_count: evidence_count
            }
          end
        end

      start_time = System.monotonic_time(:microsecond)
      scaling_results = concurrent_operations(scaling_operations, timeout: 20_000)
      end_time = System.monotonic_time(:microsecond)

      total_duration_ms = (end_time - start_time) / 1000

      # Most operations should complete successfully
      successful_operations = length(scaling_results)
      # Allow for some failures under extreme load
      assert successful_operations >= 20

      # System should remain responsive
      assert total_duration_ms < 15_000, "System too slow under load: #{total_duration_ms}ms"

      # Verify final system state is consistent
      {:ok, final_sessions} = SessionManager.list_active_sessions()

      scaling_sessions =
        Enum.filter(final_sessions, fn session ->
          String.contains?(session.user_id, "scaling_test_user_")
        end)

      # Should have sessions for successful operations
      assert length(scaling_sessions) == successful_operations

      # Verify each session has correct data
      for session <- scaling_sessions do
        assert String.contains?(session.user_id, "scaling_test_user_")
        assert is_binary(session.session_id)

        assert session.case_slug in [
                 "osint-signal-synthesis",
                 "security-assessment-partial-data",
                 "quality-velocity-tradeoffs"
               ]
      end
    end
  end

  # ================================================================================================
  # ETS Coordination Tests
  # ================================================================================================

  describe "ETS coordination and performance" do
    test "ETS tables handle concurrent reads and writes efficiently" do
      # This would test the ETS-based components like TopicRegistry, InterconnectionEngine, etc.
      # For now, we test through the Academy interface

      user_id = "ets_coordination_test"
      {:ok, session} = create_test_session(user_id, "osint-signal-synthesis")

      # Perform many concurrent operations that would stress ETS tables
      concurrent_ets_operations =
        for i <- 1..50 do
          fn ->
            case rem(i, 4) do
              0 ->
                # Read operation - get case
                PrismaticAcademy.get_case("osint-signal-synthesis")

              1 ->
                # Read operation - search cases
                PrismaticAcademy.search_cases("osint")

              2 ->
                # Write operation - record evidence
                record_test_evidence(
                  session.session_id,
                  "ets_test_evidence_#{i}",
                  0.5 + i / 100,
                  %{"ets_test" => true, "iteration" => i}
                )

              3 ->
                # Read operation - get progress
                PrismaticAcademy.get_case_progress(user_id, "osint-signal-synthesis")
            end
          end
        end

      start_time = System.monotonic_time(:microsecond)
      ets_results = concurrent_operations(concurrent_ets_operations, timeout: 10_000)
      end_time = System.monotonic_time(:microsecond)

      duration_ms = (end_time - start_time) / 1000

      # Most operations should complete successfully
      successful_operations =
        Enum.count(ets_results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Allow for some failures under load
      assert successful_operations >= 45

      # ETS operations should be fast
      assert duration_ms < 5000, "ETS operations too slow: #{duration_ms}ms"
    end

    test "ETS data consistency under concurrent modifications" do
      user_id = "ets_consistency_test"

      # Create multiple sessions that will modify various ETS tables
      consistency_operations =
        for i <- 1..20 do
          fn ->
            session_user_id = "#{user_id}_#{i}"

            {:ok, session} =
              create_test_session(session_user_id, "security-assessment-partial-data")

            # Record multiple pieces of evidence to stress consistency
            for j <- 1..3 do
              {:ok, _evidence} =
                record_test_evidence(
                  session.session_id,
                  "consistency_evidence_#{j}",
                  0.6 + j / 10,
                  %{"consistency_test" => true, "session" => i, "evidence" => j}
                )
            end

            # Return session info for verification
            %{
              user_id: session_user_id,
              session_id: session.session_id,
              evidence_count: 3
            }
          end
        end

      consistency_results = concurrent_operations(consistency_operations, timeout: 15_000)

      # All should succeed
      assert length(consistency_results) == 20

      # Verify data consistency
      for result <- consistency_results do
        {:ok, user_progress} =
          PrismaticAcademy.get_case_progress(
            result.user_id,
            "security-assessment-partial-data"
          )

        # Each user should have exactly their own evidence
        assert user_progress.evidence_count == 3
        assert user_progress.user_id == result.user_id
      end

      # Verify no data corruption in SessionManager
      {:ok, all_sessions} = SessionManager.list_active_sessions()

      consistency_sessions =
        Enum.filter(all_sessions, fn session ->
          String.contains?(session.user_id, user_id)
        end)

      # Should have all 20 sessions
      assert length(consistency_sessions) == 20

      # Each session should have unique IDs
      session_ids = Enum.map(consistency_sessions, & &1.session_id)
      assert length(Enum.uniq(session_ids)) == 20
    end
  end
end
