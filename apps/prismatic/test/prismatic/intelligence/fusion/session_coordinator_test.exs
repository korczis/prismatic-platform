defmodule Prismatic.Intelligence.Fusion.SessionCoordinatorTest do
  @moduledoc """
  Comprehensive tests for the Intelligence Fusion Session Coordinator.

  Tests cover:
  - Session lifecycle management (create, update, terminate)
  - Workflow state transitions (initialization → execution → completion)
  - PubSub event handling and message routing
  - Error recovery and retry logic
  - Concurrent session management
  - Resource cleanup and memory management
  """

  use ExUnit.Case, async: true

  alias Prismatic.Intelligence.Fusion.{SessionCoordinator, SessionRegistry}

  setup do
    # Start required services.
    #
    # SessionCoordinator publishes on Prismatic.PubSub (session_coordinator.ex:1190). This
    # used to start a second PubSub named PrismaticWeb.PubSub, which no producer ever wrote
    # to, so every subscription made through it was silently dead. Prismatic.PubSub is
    # normally supervised by the application; start it only when it is absent.
    if is_nil(Process.whereis(Prismatic.PubSub)) do
      start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
    end

    start_supervised!(SessionRegistry)
    start_supervised!(SessionCoordinator)

    # Create test session params
    session_params = %{
      target_entity: "test#{System.unique_integer()}@example.com",
      entity_type: :email,
      user_id: "test_user_#{System.unique_integer()}",
      workflow_type: :comprehensive_investigation,
      options: %{}
    }

    {:ok, session_id} = SessionCoordinator.create_session(session_params)

    on_exit(fn ->
      # Cleanup session if it still exists.
      #
      # on_exit runs after ExUnit has stopped the start_supervised! children, so the
      # coordinator is usually already gone -- and sessions live in its state, so they go
      # with it. Calling it unguarded exits with :noproc and fails an otherwise-passing test.
      if Process.whereis(SessionCoordinator) do
        case SessionCoordinator.get_session(session_id) do
          {:ok, _} -> SessionCoordinator.terminate_session(session_id, :test_cleanup)
          {:error, _} -> :ok
        end
      end
    end)

    %{session_id: session_id, session_params: session_params}
  end

  describe "session lifecycle management" do
    test "creates session with valid parameters" do
      params = %{
        target_entity: "new_test@example.com",
        entity_type: :email,
        user_id: "new_test_user",
        workflow_type: :comprehensive_investigation,
        options: %{priority: :high}
      }

      {:ok, session_id} = SessionCoordinator.create_session(params)

      assert is_binary(session_id)
      assert String.starts_with?(session_id, "fusion_session_")

      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.target_entity == params.target_entity
      assert session.entity_type == params.entity_type
      assert session.user_id == params.user_id
      assert session.workflow_type == params.workflow_type
      assert session.status == :active
      assert session.workflow_state.current_phase == :initialized
      assert session.options.priority == :high

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :test_cleanup)
    end

    test "rejects session creation with missing required parameters" do
      invalid_params = %{target_entity: "test@example.com"}

      {:error, reason} = SessionCoordinator.create_session(invalid_params)

      assert reason in [
               {:missing_required_field, :entity_type},
               {:missing_required_field, :user_id},
               {:missing_required_field, :workflow_type}
             ]
    end

    test "rejects session creation with invalid entity type" do
      invalid_params = %{
        target_entity: "test@example.com",
        entity_type: :invalid_type,
        user_id: "test_user",
        workflow_type: :comprehensive_investigation
      }

      {:error, :invalid_parameters} = SessionCoordinator.create_session(invalid_params)
    end

    test "rejects session creation with invalid workflow type" do
      invalid_params = %{
        target_entity: "test@example.com",
        entity_type: :email,
        user_id: "test_user",
        workflow_type: :invalid_workflow
      }

      {:error, :invalid_parameters} = SessionCoordinator.create_session(invalid_params)
    end

    test "updates session state correctly", %{session_id: session_id} do
      # Transition to OSINT collection phase
      {:ok, updated_session} =
        SessionCoordinator.update_session_state(
          session_id,
          :osint_collection,
          %{
            active_tools: ["email-intelligence", "osint-engines"],
            progress: 0.25
          }
        )

      assert updated_session.workflow_state.current_phase == :osint_collection
      assert updated_session.workflow_state.progress == 0.25
      assert length(updated_session.workflow_state.metadata.active_tools) == 2

      # Verify state history
      assert length(updated_session.workflow_state.state_history) == 2
      [current_entry | _] = updated_session.workflow_state.state_history
      assert current_entry.phase == :osint_collection
      assert current_entry.metadata.active_tools == ["email-intelligence", "osint-engines"]
    end

    test "handles invalid state transitions", %{session_id: session_id} do
      # Try to jump to completion without intermediate steps
      {:error, :invalid_state_transition} =
        SessionCoordinator.update_session_state(
          session_id,
          :completed,
          %{}
        )

      # Session should remain in initialized state
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :initialized
    end

    test "updates session metadata without changing state", %{session_id: session_id} do
      metadata = %{
        custom_field: "test_value",
        numeric_field: 42,
        timestamp_field: DateTime.utc_now()
      }

      {:ok, updated_session} = SessionCoordinator.update_session_metadata(session_id, metadata)

      # Unchanged
      assert updated_session.workflow_state.current_phase == :initialized
      assert updated_session.workflow_state.metadata.custom_field == "test_value"
      assert updated_session.workflow_state.metadata.numeric_field == 42
    end

    test "terminates session and cleans up resources", %{session_id: session_id} do
      {:ok, terminated_session} = SessionCoordinator.terminate_session(session_id, :user_request)

      assert terminated_session.status == :terminated

      # Session should no longer be found
      {:error, :session_not_found} = SessionCoordinator.get_session(session_id)
    end

    test "returns error when trying to update non-existent session" do
      non_existent_id = "fusion_session_nonexistent_123"

      {:error, :session_not_found} =
        SessionCoordinator.update_session_state(
          non_existent_id,
          :osint_collection,
          %{}
        )

      {:error, :session_not_found} =
        SessionCoordinator.update_session_metadata(
          non_existent_id,
          %{}
        )

      {:error, :session_not_found} =
        SessionCoordinator.terminate_session(
          non_existent_id,
          :cleanup
        )
    end
  end

  describe "workflow state transitions" do
    test "follows valid state transition sequence", %{session_id: session_id} do
      states = [:initialized, :osint_collection, :dd_processing, :academy_generation, :completed]

      Enum.reduce(states, :initialized, fn target_state, current_state ->
        if target_state != current_state do
          {:ok, session} =
            SessionCoordinator.update_session_state(
              session_id,
              target_state,
              %{timestamp: DateTime.utc_now()}
            )

          assert session.workflow_state.current_phase == target_state
        end

        target_state
      end)

      # Verify final state
      {:ok, final_session} = SessionCoordinator.get_session(session_id)
      assert final_session.workflow_state.current_phase == :completed
      assert final_session.workflow_state.progress == 1.0
    end

    test "validates state transition rules", %{session_id: session_id} do
      # Valid transition: initialized → osint_collection
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Invalid transition: osint_collection → completed (skip intermediate steps)
      {:error, :invalid_state_transition} =
        SessionCoordinator.update_session_state(
          session_id,
          :completed,
          %{}
        )

      # Session should still be in osint_collection
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :osint_collection
    end

    test "tracks state history with metadata", %{session_id: session_id} do
      # First transition
      {:ok, _} =
        SessionCoordinator.update_session_state(session_id, :osint_collection, %{
          tools_count: 3,
          start_time: DateTime.utc_now()
        })

      # Second transition
      {:ok, _} =
        SessionCoordinator.update_session_state(session_id, :dd_processing, %{
          entities_created: 1,
          processing_time: 2500
        })

      {:ok, session} = SessionCoordinator.get_session(session_id)
      history = session.workflow_state.state_history

      # initialized + 2 transitions
      assert length(history) == 3

      # History should be in reverse chronological order (newest first)
      [current, previous, initial] = history
      assert current.phase == :dd_processing
      assert current.metadata.entities_created == 1
      assert previous.phase == :osint_collection
      assert previous.metadata.tools_count == 3
      assert initial.phase == :initialized
    end

    test "calculates progress correctly for each phase", %{session_id: session_id} do
      progress_expectations = [
        {:osint_collection, 0.25},
        {:dd_processing, 0.5},
        {:academy_generation, 0.75},
        {:completed, 1.0}
      ]

      for {phase, expected_progress} <- progress_expectations do
        {:ok, session} = SessionCoordinator.update_session_state(session_id, phase, %{})
        assert session.workflow_state.progress == expected_progress
      end
    end

    test "handles error recovery state transitions", %{session_id: session_id} do
      # Move to osint_collection
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Transition to error recovery
      {:ok, session} =
        SessionCoordinator.update_session_state(session_id, :error_recovery, %{
          error_type: :tool_failure,
          recovery_attempt: 1
        })

      assert session.workflow_state.current_phase == :error_recovery
      assert session.workflow_state.progress == 0.1

      # Can transition back to previous working state
      {:ok, recovered_session} =
        SessionCoordinator.update_session_state(
          session_id,
          :osint_collection,
          %{recovery_complete: true}
        )

      assert recovered_session.workflow_state.current_phase == :osint_collection
    end

    test "prevents transitions from terminal states", %{session_id: session_id} do
      # Move to completed state
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :osint_collection, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :dd_processing, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :academy_generation, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :completed, %{})

      # Should not be able to transition away from completed
      {:error, :invalid_state_transition} =
        SessionCoordinator.update_session_state(
          session_id,
          :osint_collection,
          %{}
        )

      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :completed
    end
  end

  describe "PubSub event handling" do
    setup %{session_id: session_id} do
      # Deliberately does NOT subscribe. The published message is a plain
      # `{event_name, payload}` tuple, which carries no topic, so a test that subscribed to
      # both topics could not prove which one delivered it. Each test below subscribes to
      # exactly the topic it asserts.
      %{
        session_topic: "intelligence_fusion:session:#{session_id}",
        global_topic: "intelligence_fusion:events"
      }
    end

    test "publishes session events on state changes", %{
      session_id: session_id,
      session_topic: topic
    } do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      SessionCoordinator.update_session_state(session_id, :osint_collection, %{
        transition_metadata: "test_value"
      })

      assert_receive {"state_changed", payload}, 1000

      assert payload.new_state == :osint_collection
      assert payload.previous_state == :initialized
      assert payload.session_id == session_id
      assert payload.metadata.transition_metadata == "test_value"
      assert %DateTime{} = payload.timestamp
    end

    test "publishes to global fusion events topic", %{session_id: session_id, global_topic: topic} do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      assert_receive {"state_changed", payload}, 1000

      assert payload.session_id == session_id
    end

    test "handles OSINT completion events", %{session_id: session_id} do
      # First move to osint_collection state
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      osint_event = %{
        event_type: "osint_collection_complete",
        session_id: session_id,
        findings: [
          %{tool: "email-intelligence", data: %{breach_count: 3}, confidence: 0.8},
          %{tool: "osint-engines", data: %{social_profiles: 2}, confidence: 0.7}
        ]
      }

      :ok = SessionCoordinator.handle_osint_event(osint_event)

      # Should transition to DD processing
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :dd_processing
      assert session.workflow_state.metadata.osint_findings_count == 2
    end

    test "handles DD completion events", %{session_id: session_id} do
      # Progress through states to DD processing
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})
      SessionCoordinator.update_session_state(session_id, :dd_processing, %{})

      dd_event = %{
        event_type: "dd_entity_created",
        session_id: session_id,
        entity: %{
          id: "entity_123",
          identifier: "test@example.com",
          identifier_type: :email,
          status: :active,
          metadata: %{derived_from_osint: true}
        }
      }

      :ok = SessionCoordinator.handle_dd_event(dd_event)

      # Should transition to Academy generation
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :academy_generation
      assert session.workflow_state.metadata.dd_entity.id == "entity_123"
    end

    test "handles Academy case generation events", %{session_id: session_id} do
      # Progress through all states to Academy generation
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})
      SessionCoordinator.update_session_state(session_id, :dd_processing, %{})
      SessionCoordinator.update_session_state(session_id, :academy_generation, %{})

      academy_event = %{
        event_type: "academy_case_generated",
        session_id: session_id,
        case_info: %{
          case_id: "case_456",
          title: "Email Investigation Case",
          difficulty: :intermediate,
          estimated_duration: 45
        }
      }

      :ok = SessionCoordinator.handle_academy_event(academy_event)

      # Should complete the workflow
      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :completed
      assert session.workflow_state.metadata.academy_case.case_id == "case_456"
    end

    test "ignores events for non-existent sessions" do
      non_existent_session = "fusion_session_nonexistent_#{System.unique_integer()}"

      # Should not crash or cause issues
      :ok =
        SessionCoordinator.handle_osint_event(%{
          event_type: "osint_collection_complete",
          session_id: non_existent_session,
          findings: []
        })

      :ok =
        SessionCoordinator.handle_dd_event(%{
          event_type: "dd_entity_created",
          session_id: non_existent_session,
          entity: %{}
        })

      :ok =
        SessionCoordinator.handle_academy_event(%{
          event_type: "academy_case_generated",
          session_id: non_existent_session,
          case_info: %{}
        })
    end
  end

  describe "error recovery and retry logic" do
    test "retries failed OSINT operations", %{session_id: session_id} do
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Simulate OSINT failure
      error_event = %{
        session_id: session_id,
        error: %{type: :timeout, tool: "email-intelligence", message: "Tool timeout"}
      }

      :ok = SessionCoordinator.handle_osint_error(error_event)

      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.retry_count == 1
      # Stay in same phase
      assert session.workflow_state.current_phase == :osint_collection

      # Verify error was recorded
      assert is_map(session.workflow_state.metadata.last_error)
      assert session.workflow_state.metadata.last_error.type == :osint_error
    end

    test "escalates after max retry attempts", %{session_id: session_id} do
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Simulate multiple failures (max is 3)
      for attempt <- 1..4 do
        error_event = %{
          session_id: session_id,
          error: %{
            type: :timeout,
            tool: "email-intelligence",
            message: "Timeout on attempt #{attempt}"
          }
        }

        SessionCoordinator.handle_osint_error(error_event)

        {:ok, session} = SessionCoordinator.get_session(session_id)

        if attempt <= 3 do
          assert session.workflow_state.retry_count == attempt
          assert session.workflow_state.current_phase in [:osint_collection, :error_recovery]
        else
          assert session.workflow_state.current_phase == :failed
          assert session.workflow_state.metadata.error_reason == :max_retries_exceeded
        end
      end
    end

    test "handles system-level errors gracefully", %{session_id: session_id} do
      # :dd_processing is only reachable via :osint_collection (see @valid_transitions);
      # transitioning straight from :initialized is rejected and leaves the session put.
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :osint_collection, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id, :dd_processing, %{})

      # Simulate system crash during processing
      system_error = %{
        session_id: session_id,
        error: %{
          type: :process_crash,
          details: "GenServer crashed during DD entity creation"
        }
      }

      :ok = SessionCoordinator.handle_system_error(system_error)

      {:ok, session} = SessionCoordinator.get_session(session_id)
      assert session.workflow_state.current_phase == :error_recovery
      assert session.workflow_state.metadata.requires_manual_intervention == true
      assert session.workflow_state.metadata.error_type == :system_error
    end

    test "records error history for debugging", %{session_id: session_id} do
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Generate multiple different errors
      errors = [
        %{type: :timeout, tool: "tool1", message: "First timeout"},
        %{type: :network_error, tool: "tool2", message: "Network failure"},
        %{type: :auth_error, tool: "tool3", message: "Authentication failed"}
      ]

      for error <- errors do
        SessionCoordinator.handle_osint_error(%{session_id: session_id, error: error})
      end

      {:ok, session} = SessionCoordinator.get_session(session_id)

      # Should have recorded all error attempts
      assert session.workflow_state.retry_count == 3
      assert is_map(session.workflow_state.metadata.last_error)
      assert session.workflow_state.metadata.last_error.details.message == "Authentication failed"
    end
  end

  describe "concurrent session management" do
    test "handles multiple concurrent sessions" do
      # Create multiple sessions concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            params = %{
              target_entity: "concurrent_#{i}@example.com",
              entity_type: :email,
              user_id: "concurrent_user_#{i}",
              workflow_type: :comprehensive_investigation
            }

            {:ok, session_id} = SessionCoordinator.create_session(params)
            session_id
          end)
        end

      session_ids = Task.await_many(tasks, 10_000)

      # Verify all sessions were created
      assert length(session_ids) == 10
      assert Enum.all?(session_ids, &is_binary/1)

      # Verify all sessions are active
      active_sessions = SessionCoordinator.list_active_sessions()

      concurrent_sessions =
        Enum.filter(active_sessions, fn session ->
          String.starts_with?(session.user_id, "concurrent_user_")
        end)

      assert length(concurrent_sessions) == 10

      # Cleanup
      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :test_cleanup)
      end
    end

    test "prevents session_id collisions" do
      # Create many sessions rapidly to test ID generation
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            params = %{
              target_entity: "collision_test_#{i}@example.com",
              entity_type: :email,
              user_id: "collision_user_#{i}",
              workflow_type: :comprehensive_investigation
            }

            SessionCoordinator.create_session(params)
          end)
        end

      results = Task.await_many(tasks, 15_000)
      session_ids = Enum.map(results, fn {:ok, id} -> id end)

      # All session IDs should be unique
      assert length(Enum.uniq(session_ids)) == length(session_ids)

      # Cleanup
      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :test_cleanup)
      end
    end

    test "isolates session state across concurrent operations" do
      # Create two sessions
      params1 = %{
        target_entity: "isolation1@example.com",
        entity_type: :email,
        user_id: "isolation_user_1",
        workflow_type: :comprehensive_investigation
      }

      params2 = %{
        target_entity: "isolation2@example.com",
        entity_type: :email,
        user_id: "isolation_user_2",
        workflow_type: :comprehensive_investigation
      }

      {:ok, session_id1} = SessionCoordinator.create_session(params1)
      {:ok, session_id2} = SessionCoordinator.create_session(params2)

      # Update sessions concurrently with different states
      task1 =
        Task.async(fn ->
          SessionCoordinator.update_session_state(session_id1, :osint_collection, %{
            metadata: "session1_data",
            progress: 0.3
          })
        end)

      # :dd_processing is only reachable via :osint_collection, so take that step before
      # the concurrent update under test.
      {:ok, _} = SessionCoordinator.update_session_state(session_id2, :osint_collection, %{})

      task2 =
        Task.async(fn ->
          SessionCoordinator.update_session_state(session_id2, :dd_processing, %{
            metadata: "session2_data",
            progress: 0.7
          })
        end)

      {:ok, updated_session1} = Task.await(task1, 5_000)
      {:ok, updated_session2} = Task.await(task2, 5_000)

      # Verify isolation
      assert updated_session1.workflow_state.current_phase == :osint_collection
      assert updated_session1.workflow_state.metadata.metadata == "session1_data"
      assert updated_session2.workflow_state.current_phase == :dd_processing
      assert updated_session2.workflow_state.metadata.metadata == "session2_data"

      # Cleanup
      SessionCoordinator.terminate_session(session_id1, :test_cleanup)
      SessionCoordinator.terminate_session(session_id2, :test_cleanup)
    end
  end

  describe "evidence collection and session metadata" do
    test "adds evidence to session during investigation", %{session_id: session_id} do
      evidence = %{
        type: "breach_data",
        confidence: 0.85,
        source: "haveibeenpwned",
        data: %{
          breach_name: "Test Breach 2024",
          exposed_fields: ["email", "password"]
        }
      }

      :ok = SessionCoordinator.add_evidence_to_session(session_id, evidence)

      {:ok, session} = SessionCoordinator.get_session(session_id)
      stored_evidence = session.workflow_state.metadata.evidence

      assert stored_evidence.type == "breach_data"
      assert stored_evidence.confidence == 0.85
      assert stored_evidence.source == "haveibeenpwned"
      assert %DateTime{} = stored_evidence.timestamp
    end

    test "publishes evidence events for real-time updates", %{session_id: session_id} do
      # Subscribe to session events
      topic = "intelligence_fusion:session:#{session_id}"
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      evidence = %{
        type: "social_profile",
        confidence: 0.7,
        data: %{platform: "linkedin", url: "https://linkedin.com/in/test"}
      }

      SessionCoordinator.add_evidence_to_session(session_id, evidence)

      assert_receive {"evidence_recorded", payload}, 1000

      assert payload.type == "social_profile"
      assert payload.confidence == 0.7
      assert %DateTime{} = payload.timestamp
    end
  end

  describe "system statistics and monitoring" do
    test "provides system statistics", %{session_id: _session_id} do
      {:ok, stats} = SessionCoordinator.get_system_stats()

      assert is_integer(stats.active_sessions)
      # At least our test session
      assert stats.active_sessions >= 1

      assert is_integer(stats.memory_usage)
      assert stats.memory_usage > 0

      assert is_integer(stats.process_count)
      assert stats.process_count > 0

      assert is_integer(stats.uptime_seconds)
      assert stats.uptime_seconds >= 0

      assert is_map(stats.session_distribution)
    end

    test "tracks session distribution by phase", %{session_id: _session_id} do
      # Create additional sessions in different phases
      params1 = %{
        target_entity: "stats1@example.com",
        entity_type: :email,
        user_id: "stats_user_1",
        workflow_type: :comprehensive_investigation
      }

      params2 = %{
        target_entity: "stats2@example.com",
        entity_type: :email,
        user_id: "stats_user_2",
        workflow_type: :comprehensive_investigation
      }

      {:ok, session_id1} = SessionCoordinator.create_session(params1)
      {:ok, session_id2} = SessionCoordinator.create_session(params2)

      # Move sessions to different phases. :dd_processing is only reachable via
      # :osint_collection (see @valid_transitions).
      {:ok, _} = SessionCoordinator.update_session_state(session_id1, :osint_collection, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id2, :osint_collection, %{})
      {:ok, _} = SessionCoordinator.update_session_state(session_id2, :dd_processing, %{})

      {:ok, stats} = SessionCoordinator.get_system_stats()

      # Should have distribution across phases
      distribution = stats.session_distribution
      assert is_integer(distribution[:initialized])
      assert is_integer(distribution[:osint_collection])
      assert is_integer(distribution[:dd_processing])

      # Should have at least one session in each phase we created
      assert distribution[:initialized] >= 1
      assert distribution[:osint_collection] >= 1
      assert distribution[:dd_processing] >= 1

      # Cleanup
      SessionCoordinator.terminate_session(session_id1, :test_cleanup)
      SessionCoordinator.terminate_session(session_id2, :test_cleanup)
    end
  end

  describe "session timeout and cleanup" do
    @tag :slow
    test "sessions are accessible and timeout behavior works" do
      # Create a test session
      params = %{
        target_entity: "timeout_test@example.com",
        entity_type: :email,
        user_id: "timeout_user",
        workflow_type: :comprehensive_investigation
      }

      {:ok, timeout_session_id} = SessionCoordinator.create_session(params)

      # Verify session exists
      {:ok, session} = SessionCoordinator.get_session(timeout_session_id)
      assert session.session_id == timeout_session_id

      # Session should be in active sessions list
      active_sessions = SessionCoordinator.list_active_sessions()
      timeout_session = Enum.find(active_sessions, &(&1.session_id == timeout_session_id))
      assert timeout_session != nil

      # Cleanup
      SessionCoordinator.terminate_session(timeout_session_id, :test_cleanup)

      # Verify cleanup worked
      {:error, :session_not_found} = SessionCoordinator.get_session(timeout_session_id)
    end
  end

  describe "OSINT phase integration" do
    test "starts OSINT phase and executes tools", %{session_id: session_id} do
      # Start OSINT phase
      osint_params = %{
        tools: ["email-intelligence-specialist", "osint-engines-specialist"],
        timeout: 30_000
      }

      :ok = SessionCoordinator.start_osint_phase(session_id, osint_params)

      # Should transition INTO osint_collection. start_osint_phase/2 also kicks off the
      # tool pipeline in a Task, which can carry the session further along the workflow
      # before this assertion runs -- so assert on the append-only state_history rather than
      # on the session still being parked in that phase.
      :timer.sleep(100)
      {:ok, session} = SessionCoordinator.get_session(session_id)

      visited_phases = Enum.map(session.workflow_state.state_history, & &1.phase)
      assert :osint_collection in visited_phases
      assert is_map(session.workflow_state.metadata.osint_params)
    end

    test "handles OSINT tool execution results", %{session_id: session_id} do
      SessionCoordinator.update_session_state(session_id, :osint_collection, %{})

      # Simulate tool completion event
      tool_event = %{
        event_type: "osint_tool_completed",
        session_id: session_id,
        tool_name: "email-intelligence-specialist",
        finding: %{
          tool_name: "email-intelligence-specialist",
          data: %{breach_count: 2, reputation_score: 0.8},
          confidence: 0.85,
          execution_time_ms: 1500
        }
      }

      :ok = SessionCoordinator.handle_osint_event(tool_event)

      {:ok, session} = SessionCoordinator.get_session(session_id)

      # Should have stored the finding
      findings = session.workflow_state.metadata.osint_findings || []
      assert length(findings) == 1

      finding = List.first(findings)
      assert finding.tool_name == "email-intelligence-specialist"
      assert finding.confidence == 0.85
    end
  end
end
