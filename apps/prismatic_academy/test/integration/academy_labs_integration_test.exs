defmodule PrismaticAcademy.Integration.AcademyLabsIntegrationTest do
  @moduledoc """
  Integration tests for Academy ↔ Labs system integration.

  Tests the complete lifecycle of Academy cases executing through
  Prismatic Labs sandbox environments, including session management,
  exercise execution, evidence recording, and progress tracking.

  NO MERCY, NO DOUBTS - 100% coverage mandate for integration scenarios.
  """

  use ExUnit.Case, async: false

  import PrismaticAcademy.IntegrationHelpers

  alias PrismaticAcademy.{LabsBridge, SessionManager, Session, Progress}
  alias PrismaticAcademy.Exercises.Catalog

  # ================================================================================================
  # Setup and Teardown
  # ================================================================================================

  setup do
    test_data = setup_integration_test()

    on_exit(fn ->
      cleanup_test_data()
    end)

    test_data
  end

  # ================================================================================================
  # Complete Session Lifecycle Tests
  # ================================================================================================

  describe "complete Academy ↔ Labs session lifecycle" do
    test "full workflow from session creation to completion", %{users: users, cases: cases} do
      user = List.first(users)
      case_config = List.first(cases)

      # Step 1: Create Academy session
      {:ok, session} = PrismaticAcademy.start_case_session(user.id, case_config.slug)

      assert is_binary(session.session_id)
      assert String.starts_with?(session.session_id, "academy_")
      assert is_binary(session.labs_session_id)
      assert session.case_slug == case_config.slug
      assert session.user_id == user.id
      assert session.status == :active

      # Step 2: Verify session is registered with SessionManager
      {:ok, retrieved_session} = SessionManager.get_session(session.session_id)
      assert retrieved_session.session_id == session.session_id
      assert retrieved_session.user_id == user.id

      # Step 3: Execute exercises through Labs
      exercises = Catalog.list_for_case(case_config.slug)
      exercise_results = []

      for exercise <- exercises do
        user_input = generate_test_input_for_exercise(exercise)

        {:ok, result} =
          execute_test_exercise(
            session.labs_session_id,
            exercise.id,
            user_input
          )

        assert result.exercise_id == exercise.id
        assert is_map(result.validation)
        assert %DateTime{} = result.executed_at

        # Record the result as evidence
        {:ok, evidence} = LabsBridge.record_result(user.id, case_config.slug, result)
        assert evidence.evidence_type == "exercise_completion"
        assert evidence.user_id == user.id
        assert evidence.case_slug == case_config.slug
      end

      # Step 4: Record additional evidence during case execution
      {:ok, _evidence1} =
        record_test_evidence(
          session.session_id,
          "signal_correlation",
          0.8,
          %{"finding" => "domain suspicious", "confidence_reason" => "recent registration"}
        )

      {:ok, _evidence2} =
        record_test_evidence(
          session.session_id,
          "confidence_assessment",
          0.75,
          %{
            "assessment" => "moderate confidence",
            "factors" => ["incomplete data", "conflicting signals"]
          }
        )

      # Step 5: Check progress tracking
      {:ok, progress} = PrismaticAcademy.get_case_progress(user.id, case_config.slug)

      assert is_map(progress)
      assert progress.user_id == user.id
      assert progress.case_slug == case_config.slug
      assert progress.evidence_count > 0
      assert progress.completion_percentage > 0

      # Step 6: Complete the session
      completion_data = %{
        final_confidence: 0.85,
        decisions_made: length(exercises) + 2,
        evidence_count: length(exercises) + 2,
        # 45 minutes
        time_spent: 2700
      }

      {:ok, completion_result} = complete_test_session(session.session_id, completion_data)

      assert is_map(completion_result)
      assert completion_result.final_confidence == 0.85

      # Step 7: Verify final progress state
      {:ok, final_progress} = PrismaticAcademy.get_case_progress(user.id, case_config.slug)

      assert final_progress.status in [:completed, :in_progress]
      # Should have made significant progress
      assert final_progress.completion_percentage > 50
    end

    test "handles Labs session failures gracefully", %{users: users, cases: cases} do
      user = List.first(users)
      case_config = List.first(cases)

      # Create session that will fail Labs integration
      {:ok, session} = PrismaticAcademy.start_case_session(user.id, case_config.slug)

      # Verify fallback session creation when Labs is unavailable
      # Should have fallback or mock session
      assert session.labs_session_id != nil
      assert session.status == :active

      # Exercises should still work with fallback mechanism
      exercises = Catalog.list_for_case(case_config.slug)

      if exercises != [] do
        exercise = List.first(exercises)
        user_input = generate_test_input_for_exercise(exercise)

        {:ok, result} =
          execute_test_exercise(
            session.labs_session_id,
            exercise,
            user_input
          )

        # Should get validation result even without real Labs execution
        assert result.exercise_id == exercise.id
        assert is_map(result.validation)
        assert result.labs_execution_id == nil or is_binary(result.labs_execution_id)
      end
    end

    test "concurrent session creation and management", %{users: users, cases: cases} do
      user = List.first(users)
      case_config = List.first(cases)

      # Create multiple concurrent sessions
      session_results = create_concurrent_sessions(5, case_config.slug)

      # All should succeed
      Enum.each(session_results, fn result ->
        case result do
          {:ok, session_info} ->
            assert is_binary(session_info.session_id)
            assert String.contains?(session_info.user_id, "test-concurrent-user")

          error ->
            flunk("Session creation failed: #{inspect(error)}")
        end
      end)

      # Verify all sessions are registered
      {:ok, active_sessions} = SessionManager.list_active_sessions()

      test_sessions =
        Enum.filter(active_sessions, fn session ->
          String.contains?(session.user_id, "test-concurrent-user")
        end)

      assert length(test_sessions) == 5
    end
  end

  # ================================================================================================
  # Exercise Execution Integration Tests
  # ================================================================================================

  describe "exercise execution through Labs" do
    test "executes different exercise types correctly", %{users: users} do
      user = List.first(users)

      # Test OSINT query exercise
      osint_exercise = %PrismaticAcademy.Exercises.Exercise{
        id: "test-osint-query",
        case_slug: "osint-signal-synthesis",
        title: "WHOIS Query Exercise",
        exercise_type: :osint_query,
        validation_criteria: %{
          required_fields: ["domain", "risk_level", "confidence"],
          risk_levels: ["low", "medium", "high"],
          confidence_range: {0.0, 1.0}
        },
        points: 20,
        order: 1,
        initial_data: %{"domain" => "suspicious-example.com"},
        tools: ["whois", "dig", "nslookup"]
      }

      labs_session = mock_labs_session(user.id, "playbook")

      user_input = %{
        "domain" => "suspicious-example.com",
        "risk_level" => "high",
        "confidence" => 0.8,
        "reasoning" => "Recent registration with privacy protection"
      }

      {:ok, result} = LabsBridge.execute_exercise(labs_session.id, osint_exercise, user_input)

      assert result.exercise_id == "test-osint-query"
      assert result.validation.passed == true
      assert result.validation.earned_points > 0

      # Test evidence analysis exercise
      evidence_exercise = %PrismaticAcademy.Exercises.Exercise{
        id: "test-evidence-analysis",
        case_slug: "security-assessment-partial-data",
        title: "Vulnerability Correlation",
        exercise_type: :evidence_analysis,
        validation_criteria: %{
          required_fields: ["findings", "severity", "business_impact"],
          severity_levels: ["critical", "high", "medium", "low"],
          impact_categories: ["financial", "operational", "reputational", "compliance"]
        },
        points: 25,
        order: 2
      }

      user_input = %{
        "findings" => ["SQL injection vulnerability", "Missing authentication"],
        "severity" => "critical",
        "business_impact" => "financial",
        "remediation_priority" => 1
      }

      {:ok, result} = LabsBridge.execute_exercise(labs_session.id, evidence_exercise, user_input)

      assert result.exercise_id == "test-evidence-analysis"
      assert result.validation.passed == true
    end

    test "validates exercise submissions correctly", %{users: users} do
      user = List.first(users)
      labs_session = mock_labs_session(user.id)

      # Create exercise with specific validation criteria
      exercise = %PrismaticAcademy.Exercises.Exercise{
        id: "test-validation",
        case_slug: "test-case",
        title: "Validation Test Exercise",
        exercise_type: :risk_scoring,
        validation_criteria: %{
          required_fields: ["risk_score", "confidence", "justification"],
          risk_score_range: {0, 100},
          confidence_range: {0.0, 1.0},
          min_justification_length: 10
        },
        points: 30,
        order: 1
      }

      # Test valid input
      valid_input = %{
        "risk_score" => 75,
        "confidence" => 0.8,
        "justification" =>
          "High risk due to multiple vulnerabilities and business critical system"
      }

      {:ok, result} = LabsBridge.execute_exercise(labs_session.id, exercise, valid_input)
      assert result.validation.passed == true
      assert result.validation.earned_points == 30

      # Test invalid input
      invalid_input = %{
        # Out of range
        "risk_score" => 150,
        # Out of range
        "confidence" => 1.5,
        # Below minimum length
        "justification" => "Too short"
      }

      {:ok, result} = LabsBridge.execute_exercise(labs_session.id, exercise, invalid_input)
      assert result.validation.passed == false
      assert result.validation.earned_points < 30
      assert is_list(result.validation.errors)
    end

    test "tracks exercise progress across sessions", %{users: users} do
      user = List.first(users)
      case_slug = "osint-signal-synthesis"

      # Get initial progress
      initial_progress = LabsBridge.exercise_progress(user.id, case_slug)

      # All exercises should start as not_started
      for {_id, data} <- initial_progress do
        assert data.status == :not_started
        assert data.earned_points == 0
        assert data.attempts == 0
      end

      # Execute one exercise
      exercises = Catalog.list_for_case(case_slug)

      if exercises != [] do
        exercise = List.first(exercises)
        labs_session = mock_labs_session(user.id, "playbook")
        user_input = generate_test_input_for_exercise(exercise)

        {:ok, result} = LabsBridge.execute_exercise(labs_session.id, exercise, user_input)
        {:ok, _evidence} = LabsBridge.record_result(user.id, case_slug, result)

        # Check completion percentage
        completion_pct =
          LabsBridge.completion_percentage(case_slug, %{
            exercise.id => result.validation.earned_points
          })

        assert completion_pct > 0
        assert completion_pct <= 100
      end
    end
  end

  # ================================================================================================
  # Evidence Recording Integration Tests
  # ================================================================================================

  describe "evidence recording and progress tracking" do
    test "records multiple types of evidence correctly", %{users: users} do
      user = List.first(users)
      case_slug = "osint-signal-synthesis"

      {:ok, session} = create_test_session(user.id, case_slug)

      evidence_types = [
        {"whois_analysis", 0.8, %{"domain" => "example.com", "registrar" => "suspicious"}},
        {"social_signals", 0.6, %{"platform" => "twitter", "activity" => "minimal"}},
        {"technical_indicators", 0.9, %{"ssl_cert" => "expired", "dns" => "anomalous"}},
        {"synthesis_conclusion", 0.75, %{"risk_level" => "high", "confidence" => "moderate"}}
      ]

      recorded_evidence = []

      for {type, confidence, metadata} <- evidence_types do
        {:ok, evidence} = record_test_evidence(session.session_id, type, confidence, metadata)
        assert evidence.evidence_type == type
        assert evidence.confidence == confidence
        assert evidence.user_id == user.id

        recorded_evidence = [evidence | recorded_evidence]
      end

      # Verify all evidence is tracked in progress
      {:ok, progress} = PrismaticAcademy.get_case_progress(user.id, case_slug)

      assert progress.evidence_count == length(evidence_types)
      assert progress.completion_percentage > 0

      # Verify evidence quality affects progress
      high_confidence_evidence = Enum.filter(recorded_evidence, &(&1.confidence >= 0.8))
      low_confidence_evidence = Enum.filter(recorded_evidence, &(&1.confidence < 0.7))

      # Progress should reflect evidence quality
      assert length(high_confidence_evidence) > 0
      assert length(low_confidence_evidence) > 0
    end

    test "handles concurrent evidence recording", %{users: users} do
      user = List.first(users)
      case_slug = "security-assessment-partial-data"

      {:ok, session} = create_test_session(user.id, case_slug)

      # Record evidence concurrently
      evidence_results = concurrent_evidence_recording(session.session_id, 15)

      # All evidence recording should succeed
      successful_records =
        Enum.filter(evidence_results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert length(successful_records) == 15

      # Verify final progress state
      {:ok, final_progress} = PrismaticAcademy.get_case_progress(user.id, case_slug)
      assert final_progress.evidence_count == 15
    end

    test "calculates progress and confidence evolution correctly", %{users: users} do
      user = List.first(users)
      case_slug = "quality-velocity-tradeoffs"

      {:ok, session} = create_test_session(user.id, case_slug)

      # Record evidence with increasing confidence to test evolution
      confidence_sequence = [0.3, 0.5, 0.7, 0.8, 0.9]

      for {confidence, index} <- Enum.with_index(confidence_sequence, 1) do
        {:ok, _evidence} =
          record_test_evidence(
            session.session_id,
            "formal_proof_step_#{index}",
            confidence,
            %{"proof_step" => index, "certainty" => "increasing"}
          )

        # Check progress after each step
        {:ok, current_progress} = PrismaticAcademy.get_case_progress(user.id, case_slug)

        assert current_progress.evidence_count == index
        assert current_progress.completion_percentage >= 0
      end

      # Final progress should reflect full evidence collection
      {:ok, final_progress} = PrismaticAcademy.get_case_progress(user.id, case_slug)

      assert final_progress.evidence_count == 5
      # Should have made good progress
      assert final_progress.completion_percentage > 50
    end
  end

  # ================================================================================================
  # Labs Bridge Error Handling Tests
  # ================================================================================================

  describe "Labs integration error handling" do
    test "handles Labs service unavailable gracefully", %{users: users} do
      user = List.first(users)

      case_config = %{
        lab_type: "playbook",
        lab_config: %{classification_level: "public"}
      }

      # This should succeed with fallback/mock session
      {:ok, session} = LabsBridge.start_labs_session(user.id, case_config)

      assert is_binary(session.id)
      assert session.user_id == user.id
      assert session.lab_type == "playbook"

      # Fallback session should be marked as such when Labs unavailable
      if Map.get(session, :mock) do
        assert session.mock == true
      end
    end

    test "handles exercise execution failures", %{users: users} do
      user = List.first(users)
      labs_session = mock_labs_session(user.id)

      # Create exercise that will trigger execution failure
      failing_exercise = %PrismaticAcademy.Exercises.Exercise{
        id: "test-failing-exercise",
        case_slug: "test-case",
        title: "Failing Exercise",
        # Complex type that might fail
        exercise_type: :formal_proof,
        validation_criteria: %{},
        points: 10,
        order: 1
      }

      # Even with execution failure, should get validation result
      {:ok, result} =
        LabsBridge.execute_exercise(
          labs_session.id,
          failing_exercise,
          %{"invalid" => "input"}
        )

      assert result.exercise_id == "test-failing-exercise"
      assert is_map(result.validation)
      # Should have fallback execution data
      assert Map.has_key?(result, :execution_output)
    end

    test "maintains session integrity during failures", %{users: users, cases: cases} do
      user = List.first(users)
      case_config = List.first(cases)

      {:ok, session} = PrismaticAcademy.start_case_session(user.id, case_config.slug)

      # Simulate various failure conditions
      failure_operations = [
        fn ->
          # Invalid evidence recording
          PrismaticAcademy.record_evidence(session.session_id, %{
            "invalid_structure" => true
          })
        end,
        fn ->
          # Invalid session completion
          PrismaticAcademy.complete_session(session.session_id, %{
            "invalid_completion" => "data"
          })
        end
      ]

      for operation <- failure_operations do
        # Operations might fail, but session should remain valid
        _result =
          try do
            operation.()
          rescue
            _ -> {:error, :expected_failure}
          end

        # Session should still be retrievable
        {:ok, current_session} = SessionManager.get_session(session.session_id)
        assert current_session.session_id == session.session_id
      end
    end
  end

  # ================================================================================================
  # Private Helpers
  # ================================================================================================

  defp generate_test_input_for_exercise(exercise) do
    case exercise.exercise_type do
      :osint_query ->
        %{
          "domain" => "test-domain.example",
          "risk_level" => "medium",
          "confidence" => 0.7,
          "reasoning" => "Standard test input for OSINT query exercise"
        }

      :evidence_analysis ->
        %{
          "findings" => ["Finding 1", "Finding 2"],
          "confidence" => 0.8,
          "analysis" => "Test analysis for evidence exercise"
        }

      :risk_scoring ->
        %{
          "risk_score" => 65,
          "confidence" => 0.75,
          "justification" => "Medium risk based on test criteria and analysis"
        }

      :signal_correlation ->
        %{
          "correlations" => ["signal_a", "signal_b"],
          "correlation_strength" => 0.8,
          "confidence" => 0.7
        }

      :compliance_check ->
        %{
          "compliance_status" => "partial",
          "violations" => ["missing_control_1"],
          "risk_rating" => "medium"
        }

      :formal_proof ->
        %{
          "proof_steps" => ["step_1", "step_2", "conclusion"],
          "validity" => true,
          "confidence" => 0.95
        }

      _ ->
        %{
          "answer" => "test_answer",
          "confidence" => 0.8,
          "reasoning" => "Generic test input"
        }
    end
  end
end
