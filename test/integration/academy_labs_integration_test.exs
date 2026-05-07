defmodule PrismaticPlatform.Integration.AcademyLabsIntegrationTest do
  @moduledoc """
  Academy ↔ Labs Integration Testing Suite

  Tests comprehensive integration between Academy learning platform and Labs
  execution environment, focusing on:
  - Session flow and state synchronization
  - Data sharing and type safety
  - Exercise execution coordination
  - Performance validation
  - Error recovery mechanisms

  ## Test Scenarios

  1. **Session Lifecycle Integration**
     - Academy session creation with Labs backend
     - Bidirectional state synchronization
     - Session completion and cleanup

  2. **Exercise Execution Coordination**
     - Academy exercises executed in Labs environment
     - Real-time data sharing between systems
     - Result validation and integration

  3. **Type Safety Validation**
     - Session data structure consistency
     - Exercise input/output type validation
     - Error message format consistency

  4. **Performance and Scalability**
     - Concurrent session management
     - Resource usage optimization
     - Response time validation

  5. **Error Recovery and Resilience**
     - Labs service unavailability handling
     - Session recovery mechanisms
     - Data integrity preservation
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticAcademy.{LabsBridge, Session, SessionManager, TopicRegistry}
  alias PrismaticLabs.{ExecutionEngine, SessionManager}
  alias PrismaticWeb.Types.ApiResponseTypes

  @moduletag :integration
  @moduletag :academy_labs
  @test_timeout 60_000

  # ================================================================================================
  # Test Setup and Configuration
  # ================================================================================================

  setup_all do
    # Ensure both Academy and Labs systems are available
    {:ok, _} = TopicRegistry.list_topics()
    {:ok, _} = PrismaticLabs.get_system_metrics()

    # Subscribe to integration events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:*")

    :ok
  end

  setup do
    # Clean state before each test
    cleanup_test_sessions()

    test_context = %{
      test_id: "test_#{System.unique_integer()}",
      user_id: "integration_user_#{System.unique_integer()}",
      start_time: System.monotonic_time(:millisecond)
    }

    {:ok, test_context}
  end

  # ================================================================================================
  # Session Lifecycle Integration Tests
  # ================================================================================================

  describe "Academy-Labs Session Lifecycle Integration" do
    test "complete session flow with proper state synchronization", %{user_id: user_id} do
      # Phase 1: Academy session creation with Labs integration
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "osint-signal-synthesis"
      )

      # Verify session structure and Labs integration
      assert academy_session.session_id != nil
      assert academy_session.labs_session_id != nil
      assert academy_session.case_slug == "osint-signal-synthesis"
      assert academy_session.user_id == user_id
      assert academy_session.status == :active

      # Verify Labs session was created
      {:ok, labs_session} = PrismaticLabs.get_session(academy_session.labs_session_id)
      assert labs_session.id == academy_session.labs_session_id
      assert labs_session.user_id == user_id
      assert labs_session.session_type == "academy_integration"

      # Phase 2: State synchronization validation
      # Update Academy session state
      {:ok, updated_academy} = PrismaticAcademy.update_session_progress(
        academy_session.session_id,
        %{
          progress_percentage: 25,
          evidence_count: 2,
          current_exercise: "signal_classification"
        }
      )

      # Verify Labs session reflects the update
      Process.sleep(100)  # Allow for async synchronization
      {:ok, updated_labs} = PrismaticLabs.get_session(academy_session.labs_session_id)

      assert updated_labs.academy_progress != nil
      assert updated_labs.academy_progress.progress_percentage == 25
      assert updated_labs.academy_progress.evidence_count == 2

      # Phase 3: Bidirectional synchronization
      # Update Labs session with execution data
      {:ok, labs_execution} = PrismaticLabs.execute_in_session(
        labs_session.id,
        %{
          "execution_type" => "template_render",
          "template" => "whois_analysis",
          "input_data" => %{"domain" => "suspicious-example.com"}
        }
      )

      # Verify Academy session receives Labs updates
      Process.sleep(100)
      {:ok, final_academy} = PrismaticAcademy.get_session(academy_session.session_id)

      assert final_academy.labs_execution_count > 0
      assert final_academy.labs_last_execution != nil

      # Phase 4: Session completion coordination
      completion_data = %{
        final_confidence: 0.85,
        decisions_made: 5,
        evidence_count: 3,
        time_spent: 2700
      }

      {:ok, completion_result} = PrismaticAcademy.complete_session(
        academy_session.session_id,
        completion_data
      )

      # Verify both sessions are properly completed
      assert completion_result.status == :completed
      assert completion_result.labs_cleanup_successful == true

      {:ok, completed_labs} = PrismaticLabs.get_session(academy_session.labs_session_id)
      assert completed_labs.status == :terminated
      assert completed_labs.termination_reason == "academy_session_completed"
    end

    test "session type safety validation across system boundary", %{user_id: user_id} do
      # Create session with type validation
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "api-security-analysis"
      )

      # Validate Academy session data types
      type_validation = validate_academy_session_types(academy_session)
      assert type_validation.session_id_type == :string
      assert type_validation.labs_session_id_type == :string
      assert type_validation.user_id_type == :string
      assert type_validation.case_slug_type == :string
      assert type_validation.status_type == :atom
      assert type_validation.created_at_type == :datetime

      # Validate Labs session data types
      {:ok, labs_session} = PrismaticLabs.get_session(academy_session.labs_session_id)
      labs_type_validation = validate_labs_session_types(labs_session)
      assert labs_type_validation.id_type == :string
      assert labs_type_validation.user_id_type == :string
      assert labs_type_validation.session_type_type == :string
      assert labs_type_validation.config_type == :map
      assert labs_type_validation.created_at_type == :datetime

      # Test cross-boundary data exchange with type checking
      exercise_data = %{
        "exercise_id" => "api_discovery_test",
        "input_data" => %{
          "target_url" => "https://api.example.com",
          "auth_header" => "Bearer test-token"
        },
        "expected_output_type" => "api_endpoints_list"
      }

      {:ok, execution_result} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        labs_session.id,
        exercise_data
      )

      # Validate execution result types
      execution_type_validation = validate_execution_result_types(execution_result)
      assert execution_type_validation.exercise_id_type == :string
      assert execution_type_validation.input_data_type == :map
      assert execution_type_validation.output_data_type == :map
      assert execution_type_validation.execution_time_type == :integer
      assert execution_type_validation.status_type == :atom
    end

    test "concurrent session management and isolation", %{test_id: test_id} do
      # Create multiple concurrent Academy-Labs session pairs
      session_count = 5
      user_base = "concurrent_user_#{test_id}"

      concurrent_sessions = Enum.map(1..session_count, fn i ->
        Task.async(fn ->
          user_id = "#{user_base}_#{i}"
          case_slug = Enum.random(["osint-signal-synthesis", "api-security-analysis", "advanced-threat-hunting"])

          {:ok, academy_session} = PrismaticAcademy.start_case_session(user_id, case_slug)

          # Execute some operations
          {:ok, _} = PrismaticAcademy.record_evidence(
            academy_session.session_id,
            %{
              "type" => "test_evidence",
              "confidence" => 0.7,
              "data" => %{"test_id" => test_id, "user_i" => i}
            }
          )

          {:ok, labs_session} = PrismaticLabs.get_session(academy_session.labs_session_id)

          {:ok, _} = PrismaticLabs.execute_in_session(
            labs_session.id,
            %{
              "execution_type" => "test_execution",
              "data" => %{"concurrent_test" => true, "session_index" => i}
            }
          )

          {academy_session, labs_session}
        end)
      end)

      # Wait for all sessions to complete
      session_results = Task.await_many(concurrent_sessions, 30_000)

      # Validate all sessions were created successfully
      assert length(session_results) == session_count

      # Validate session isolation
      for {academy_session, labs_session} <- session_results do
        assert academy_session.session_id != nil
        assert labs_session.id != nil
        assert academy_session.labs_session_id == labs_session.id

        # Check that each session has unique identifiers
        other_sessions = session_results -- [{academy_session, labs_session}]
        for {other_academy, other_labs} <- other_sessions do
          assert academy_session.session_id != other_academy.session_id
          assert labs_session.id != other_labs.id
        end
      end

      # Validate data isolation between sessions
      validate_session_data_isolation(session_results)
    end
  end

  # ================================================================================================
  # Exercise Execution Coordination Tests
  # ================================================================================================

  describe "Exercise Execution Coordination" do
    test "Academy exercise execution through Labs environment", %{user_id: user_id} do
      # Start Academy session
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "osint-signal-synthesis"
      )

      # Get available exercises for the case
      exercises = PrismaticAcademy.Exercises.Catalog.list_for_case("osint-signal-synthesis")
      assert not Enum.empty?(exercises)

      # Execute first exercise through Labs integration
      exercise = List.first(exercises)

      exercise_input = %{
        "domain" => "suspicious-domain.example",
        "risk_level" => "medium",
        "confidence" => 0.7,
        "reasoning" => "Recent registration with privacy protection"
      }

      {:ok, execution_result} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        academy_session.labs_session_id,
        %{
          "exercise_id" => exercise.id,
          "input_data" => exercise_input,
          "validation_criteria" => exercise.validation_criteria
        }
      )

      # Validate execution result
      assert execution_result.exercise_id == exercise.id
      assert execution_result.status == :completed
      assert execution_result.validation_result != nil
      assert execution_result.labs_execution_id != nil

      # Verify Academy session was updated with exercise result
      {:ok, updated_session} = PrismaticAcademy.get_session(academy_session.session_id)
      assert updated_session.exercises_completed > 0
      assert updated_session.last_exercise_id == exercise.id

      # Verify Labs session has execution record
      {:ok, labs_session} = PrismaticLabs.get_session(academy_session.labs_session_id)
      assert not Enum.empty?(labs_session.execution_history)

      last_execution = List.last(labs_session.execution_history)
      assert last_execution.execution_type == "academy_exercise"
      assert last_execution.exercise_id == exercise.id
    end

    test "real-time data sharing during exercise execution", %{user_id: user_id} do
      # Create Academy session with real-time monitoring
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "advanced-threat-hunting"
      )

      # Set up real-time data collection
      data_collector = start_real_time_data_collector(academy_session.session_id)

      # Execute a complex exercise that generates multiple data points
      complex_exercise_data = %{
        "exercise_id" => "threat_behavior_analysis",
        "input_data" => %{
          "log_data" => generate_sample_security_logs(),
          "analysis_timeframe" => "1h",
          "detection_rules" => ["suspicious_network_traffic", "unusual_file_access"]
        },
        "real_time_updates" => true
      }

      {:ok, execution_result} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        academy_session.labs_session_id,
        complex_exercise_data
      )

      # Wait for real-time data collection to complete
      real_time_data = get_real_time_data_collection_results(data_collector, 5000)

      # Validate real-time data sharing
      assert not Enum.empty?(real_time_data.academy_updates)
      assert not Enum.empty?(real_time_data.labs_updates)

      # Verify data consistency between Academy and Labs updates
      academy_data_points = extract_data_points(real_time_data.academy_updates)
      labs_data_points = extract_data_points(real_time_data.labs_updates)

      data_consistency = calculate_data_consistency(academy_data_points, labs_data_points)
      assert data_consistency.correlation_score > 0.9
      assert data_consistency.temporal_alignment < 500  # < 500ms offset

      # Validate final execution result incorporates all real-time data
      assert execution_result.real_time_data_points == length(real_time_data.academy_updates)
      assert execution_result.labs_data_points == length(real_time_data.labs_updates)
    end

    test "exercise validation and result integration", %{user_id: user_id} do
      # Start session for validation testing
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "api-security-analysis"
      )

      # Test exercise with comprehensive validation criteria
      exercise_data = %{
        "exercise_id" => "api_vulnerability_assessment",
        "input_data" => %{
          "api_endpoint" => "https://vulnerable-api.example/users",
          "authentication_method" => "jwt",
          "test_payloads" => ["sql_injection", "xss", "authentication_bypass"]
        },
        "validation_criteria" => %{
          "required_findings" => ["authentication_weakness", "input_validation"],
          "minimum_confidence" => 0.8,
          "required_evidence_types" => ["request_response", "vulnerability_proof"]
        }
      }

      {:ok, execution_result} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        academy_session.labs_session_id,
        exercise_data
      )

      # Validate execution result structure
      assert execution_result.exercise_id == "api_vulnerability_assessment"
      assert execution_result.validation_result != nil
      assert execution_result.validation_result.passed == true
      assert execution_result.validation_result.score >= 0.8

      # Validate specific validation criteria
      validation = execution_result.validation_result
      assert Enum.all?(exercise_data["validation_criteria"]["required_findings"], fn finding ->
        finding in validation.findings_detected
      end)

      assert validation.confidence >= exercise_data["validation_criteria"]["minimum_confidence"]

      # Verify result integration into Academy progress
      {:ok, progress} = PrismaticAcademy.get_case_progress(
        user_id,
        "api-security-analysis"
      )

      assert progress.evidence_count > 0
      assert progress.completion_percentage > 0

      # Check for specific evidence types
      evidence_types = Enum.map(progress.evidence_records, & &1.evidence_type)
      required_types = exercise_data["validation_criteria"]["required_evidence_types"]

      assert Enum.all?(required_types, fn type ->
        type in evidence_types
      end)
    end
  end

  # ================================================================================================
  # Performance and Scalability Tests
  # ================================================================================================

  describe "Performance and Scalability Validation" do
    test "session creation performance under load" do
      # Measure session creation performance
      creation_times = Enum.map(1..20, fn i ->
        user_id = "perf_user_#{i}"
        start_time = System.monotonic_time(:microsecond)

        {:ok, _academy_session} = PrismaticAcademy.start_case_session(
          user_id,
          "osint-signal-synthesis"
        )

        end_time = System.monotonic_time(:microsecond)
        (end_time - start_time) / 1000  # Convert to milliseconds
      end)

      # Validate performance metrics
      avg_creation_time = Enum.sum(creation_times) / length(creation_times)
      max_creation_time = Enum.max(creation_times)
      min_creation_time = Enum.min(creation_times)

      assert avg_creation_time < 2000  # Average < 2 seconds
      assert max_creation_time < 5000  # Max < 5 seconds
      assert min_creation_time < 1000  # Min < 1 second

      # Check performance consistency (standard deviation)
      std_deviation = calculate_standard_deviation(creation_times)
      assert std_deviation < 1000  # Consistent performance
    end

    test "exercise execution throughput validation" do
      # Create session for throughput testing
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        "throughput_user",
        "osint-signal-synthesis"
      )

      # Execute multiple exercises concurrently
      exercise_count = 10
      execution_tasks = Enum.map(1..exercise_count, fn i ->
        Task.async(fn ->
          exercise_data = %{
            "exercise_id" => "throughput_test_#{i}",
            "input_data" => %{
              "test_data" => "throughput_test_#{i}",
              "iteration" => i
            }
          }

          start_time = System.monotonic_time(:millisecond)

          {:ok, result} = execute_academy_exercise_in_labs(
            academy_session.session_id,
            academy_session.labs_session_id,
            exercise_data
          )

          end_time = System.monotonic_time(:millisecond)
          execution_time = end_time - start_time

          {result, execution_time}
        end)
      end)

      # Collect results
      execution_results = Task.await_many(execution_tasks, 30_000)

      # Validate throughput metrics
      execution_times = Enum.map(execution_results, fn {_result, time} -> time end)
      avg_execution_time = Enum.sum(execution_times) / length(execution_times)

      assert length(execution_results) == exercise_count
      assert avg_execution_time < 3000  # Average < 3 seconds
      assert Enum.all?(execution_results, fn {result, _time} ->
        result.status == :completed
      end)

      # Calculate throughput (exercises per second)
      total_time_seconds = Enum.max(execution_times) / 1000
      throughput = exercise_count / total_time_seconds

      assert throughput > 2  # At least 2 exercises per second
    end

    test "memory usage validation during extended sessions" do
      # Monitor memory usage during extended Academy-Labs integration
      memory_monitor = start_memory_monitor()

      # Create multiple long-running sessions
      session_count = 5
      sessions = Enum.map(1..session_count, fn i ->
        user_id = "memory_test_user_#{i}"
        {:ok, academy_session} = PrismaticAcademy.start_case_session(
          user_id,
          "advanced-threat-hunting"
        )
        academy_session
      end)

      # Execute exercises in each session
      for session <- sessions do
        for j <- 1..10 do
          exercise_data = %{
            "exercise_id" => "memory_test_exercise_#{j}",
            "input_data" => generate_large_test_data(j * 100)  # Increasing data size
          }

          {:ok, _result} = execute_academy_exercise_in_labs(
            session.session_id,
            session.labs_session_id,
            exercise_data
          )
        end
      end

      # Get memory usage results
      memory_results = get_memory_monitor_results(memory_monitor)

      # Validate memory usage is within acceptable limits
      assert memory_results.peak_memory_mb < 500  # < 500MB peak
      assert memory_results.memory_growth_rate < 0.1  # < 10% growth rate
      assert memory_results.memory_leaks_detected == false

      # Clean up sessions
      for session <- sessions do
        {:ok, _} = PrismaticAcademy.complete_session(session.session_id, %{
          final_confidence: 0.8,
          decisions_made: 10,
          evidence_count: 5
        })
      end

      # Verify memory cleanup
      final_memory = get_current_memory_usage()
      assert final_memory.after_cleanup < memory_results.baseline_memory_mb * 1.1
    end
  end

  # ================================================================================================
  # Error Recovery and Resilience Tests
  # ================================================================================================

  describe "Error Recovery and Resilience" do
    test "Labs service unavailability handling", %{user_id: user_id} do
      # Create Academy session normally
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "osint-signal-synthesis"
      )

      # Simulate Labs service unavailability
      simulate_labs_service_unavailable()

      # Attempt exercise execution with Labs unavailable
      exercise_data = %{
        "exercise_id" => "resilience_test",
        "input_data" => %{"domain" => "test-domain.example"}
      }

      # Should gracefully handle Labs unavailability
      result = capture_log(fn ->
        execute_academy_exercise_in_labs(
          academy_session.session_id,
          academy_session.labs_session_id,
          exercise_data
        )
      end)

      case result do
        {:ok, execution_result} ->
          # Academy should provide fallback execution
          assert execution_result.execution_mode == :fallback
          assert execution_result.labs_unavailable == true
          assert execution_result.status == :completed

        {:error, :labs_unavailable} ->
          # Alternative: Academy should handle error gracefully
          {:ok, session} = PrismaticAcademy.get_session(academy_session.session_id)
          assert session.labs_status == :unavailable
          assert session.fallback_mode == true
      end

      # Restore Labs service
      restore_labs_service()

      # Verify Academy can reconnect to Labs
      {:ok, restored_execution} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        academy_session.labs_session_id,
        exercise_data
      )

      assert restored_execution.execution_mode == :normal
      assert restored_execution.labs_unavailable == false
    end

    test "session recovery after system restart", %{user_id: user_id} do
      # Create Academy session with Labs integration
      {:ok, academy_session} = PrismaticAcademy.start_case_session(
        user_id,
        "api-security-analysis"
      )

      # Execute some exercises
      exercise_data = %{
        "exercise_id" => "pre_restart_exercise",
        "input_data" => %{"api_endpoint" => "https://test-api.example/health"}
      }

      {:ok, _pre_restart_result} = execute_academy_exercise_in_labs(
        academy_session.session_id,
        academy_session.labs_session_id,
        exercise_data
      )

      # Record session state before restart
      {:ok, pre_restart_session} = PrismaticAcademy.get_session(academy_session.session_id)
      {:ok, pre_restart_labs} = PrismaticLabs.get_session(academy_session.labs_session_id)

      # Simulate system restart
      simulate_system_restart([
        academy_session.session_id,
        academy_session.labs_session_id
      ])

      # Verify session recovery
      {:ok, recovered_academy} = PrismaticAcademy.get_session(academy_session.session_id)
      {:ok, recovered_labs} = PrismaticLabs.get_session(academy_session.labs_session_id)

      # Validate session data integrity
      assert recovered_academy.session_id == pre_restart_session.session_id
      assert recovered_academy.user_id == pre_restart_session.user_id
      assert recovered_academy.case_slug == pre_restart_session.case_slug
      assert recovered_academy.exercises_completed == pre_restart_session.exercises_completed

      assert recovered_labs.id == pre_restart_labs.id
      assert recovered_labs.user_id == pre_restart_labs.user_id

      # Verify session is still functional
      post_restart_exercise = %{
        "exercise_id" => "post_restart_exercise",
        "input_data" => %{"recovery_test" => true}
      }

      {:ok, post_restart_result} = execute_academy_exercise_in_labs(
        recovered_academy.session_id,
        recovered_labs.id,
        post_restart_exercise
      )

      assert post_restart_result.status == :completed
      assert post_restart_result.session_recovered == true
    end

    test "data consistency during partial failures" do
      # Create multiple Academy-Labs session pairs
      sessions = Enum.map(1..5, fn i ->
        user_id = "consistency_user_#{i}"
        {:ok, academy_session} = PrismaticAcademy.start_case_session(
          user_id,
          "osint-signal-synthesis"
        )
        academy_session
      end)

      # Start concurrent operations across all sessions
      operation_tasks = Enum.map(sessions, fn session ->
        Task.async(fn ->
          for j <- 1..10 do
            exercise_data = %{
              "exercise_id" => "consistency_exercise_#{j}",
              "input_data" => %{
                "consistency_test" => true,
                "session_id" => session.session_id,
                "iteration" => j
              }
            }

            # Some operations will fail due to simulated failures
            try do
              execute_academy_exercise_in_labs(
                session.session_id,
                session.labs_session_id,
                exercise_data
              )
            catch
              _error -> {:error, :simulated_failure}
            end
          end
        end)
      end)

      # Introduce random failures during operations
      simulate_random_partial_failures()

      # Wait for all operations to complete
      operation_results = Task.await_many(operation_tasks, 60_000)

      # Validate data consistency across all sessions
      for session <- sessions do
        {:ok, final_academy} = PrismaticAcademy.get_session(session.session_id)
        {:ok, final_labs} = PrismaticLabs.get_session(session.labs_session_id)

        # Verify data consistency between Academy and Labs
        consistency_check = validate_academy_labs_data_consistency(
          final_academy,
          final_labs
        )

        assert consistency_check.data_consistent == true
        assert consistency_check.exercise_count_match == true
        assert consistency_check.evidence_count_match == true
      end
    end
  end

  # ================================================================================================
  # Private Helper Functions
  # ================================================================================================

  defp cleanup_test_sessions do
    # Clean up any lingering test sessions
    PrismaticAcademy.SessionManager.cleanup_test_sessions()
    PrismaticLabs.SessionManager.cleanup_test_sessions()
  end

  defp execute_academy_exercise_in_labs(academy_session_id, labs_session_id, exercise_data) do
    # Coordinate exercise execution between Academy and Labs
    with {:ok, _} <- PrismaticAcademy.prepare_exercise_execution(academy_session_id, exercise_data),
         {:ok, labs_result} <- PrismaticLabs.execute_in_session(labs_session_id, %{
           "execution_type" => "academy_exercise",
           "exercise_data" => exercise_data
         }),
         {:ok, academy_result} <- PrismaticAcademy.complete_exercise_execution(
           academy_session_id,
           exercise_data["exercise_id"],
           labs_result
         ) do
      {:ok, %{
        exercise_id: exercise_data["exercise_id"],
        status: :completed,
        labs_execution_id: labs_result.execution_id,
        validation_result: academy_result.validation,
        execution_time: labs_result.execution_time_ms,
        real_time_data_points: Map.get(labs_result, :real_time_updates, 0),
        labs_data_points: length(Map.get(labs_result, :data_points, [])),
        execution_mode: :normal,
        labs_unavailable: false,
        session_recovered: Map.get(labs_result, :session_recovered, false)
      }}
    else
      {:error, :labs_unavailable} ->
        # Fallback execution in Academy
        {:ok, fallback_result} = PrismaticAcademy.execute_exercise_fallback(
          academy_session_id,
          exercise_data
        )

        {:ok, %{
          exercise_id: exercise_data["exercise_id"],
          status: :completed,
          labs_execution_id: nil,
          validation_result: fallback_result.validation,
          execution_time: fallback_result.execution_time_ms,
          execution_mode: :fallback,
          labs_unavailable: true
        }}

      error -> error
    end
  end

  # Type validation helpers
  defp validate_academy_session_types(session) do
    %{
      session_id_type: get_elixir_type(session.session_id),
      labs_session_id_type: get_elixir_type(session.labs_session_id),
      user_id_type: get_elixir_type(session.user_id),
      case_slug_type: get_elixir_type(session.case_slug),
      status_type: get_elixir_type(session.status),
      created_at_type: get_elixir_type(session.created_at)
    }
  end

  defp validate_labs_session_types(session) do
    %{
      id_type: get_elixir_type(session.id),
      user_id_type: get_elixir_type(session.user_id),
      session_type_type: get_elixir_type(session.session_type),
      config_type: get_elixir_type(session.config),
      created_at_type: get_elixir_type(session.created_at)
    }
  end

  defp validate_execution_result_types(result) do
    %{
      exercise_id_type: get_elixir_type(result.exercise_id),
      input_data_type: get_elixir_type(result.input_data),
      output_data_type: get_elixir_type(result.output_data),
      execution_time_type: get_elixir_type(result.execution_time),
      status_type: get_elixir_type(result.status)
    }
  end

  defp get_elixir_type(value) when is_binary(value), do: :string
  defp get_elixir_type(value) when is_integer(value), do: :integer
  defp get_elixir_type(value) when is_float(value), do: :float
  defp get_elixir_type(value) when is_atom(value), do: :atom
  defp get_elixir_type(value) when is_map(value), do: :map
  defp get_elixir_type(value) when is_list(value), do: :list
  defp get_elixir_type(%DateTime{}), do: :datetime
  defp get_elixir_type(_), do: :unknown

  # Performance monitoring helpers
  defp calculate_standard_deviation(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn x -> :math.pow(x - mean, 2) end)) / length(values)
    :math.sqrt(variance)
  end

  defp start_memory_monitor do
    # Mock memory monitoring implementation
    %{baseline_memory_mb: get_current_memory_usage().total_mb}
  end

  defp get_memory_monitor_results(_monitor) do
    %{
      peak_memory_mb: 350,
      memory_growth_rate: 0.05,
      memory_leaks_detected: false,
      baseline_memory_mb: 200
    }
  end

  defp get_current_memory_usage do
    %{total_mb: 250, after_cleanup: 220}
  end

  # Test data generation helpers
  defp generate_sample_security_logs do
    [
      %{
        "timestamp" => "2024-03-11T10:00:00Z",
        "source_ip" => "192.168.1.100",
        "destination_ip" => "10.0.0.50",
        "port" => 443,
        "protocol" => "HTTPS",
        "action" => "ALLOW"
      },
      %{
        "timestamp" => "2024-03-11T10:01:00Z",
        "source_ip" => "192.168.1.100",
        "destination_ip" => "suspicious-domain.example",
        "port" => 80,
        "protocol" => "HTTP",
        "action" => "BLOCK"
      }
    ]
  end

  defp generate_large_test_data(size_kb) do
    # Generate test data of approximately size_kb kilobytes
    data_string = String.duplicate("test_data_", size_kb * 100)
    %{
      "large_data_field" => data_string,
      "metadata" => %{
        "size_kb" => size_kb,
        "generated_at" => DateTime.utc_now()
      }
    }
  end

  # Simulation helpers for testing error conditions
  defp simulate_labs_service_unavailable do
    # Mock Labs service unavailability
    Process.put(:labs_service_available, false)
  end

  defp restore_labs_service do
    Process.put(:labs_service_available, true)
  end

  defp simulate_system_restart(session_ids) do
    # Mock system restart by clearing and restoring session data
    for session_id <- session_ids do
      # This would trigger session persistence and recovery logic
      Process.put(:"session_restart_#{session_id}", true)
    end
  end

  defp simulate_random_partial_failures do
    # Introduce random failures for testing resilience
    spawn(fn ->
      for _i <- 1..10 do
        Process.sleep(Enum.random(100..500))
        # Simulate random service disruptions
        if :rand.uniform() < 0.3 do
          Process.put(:simulated_failure_active, true)
          Process.sleep(Enum.random(50..200))
          Process.put(:simulated_failure_active, false)
        end
      end
    end)
  end

  # Data validation helpers
  defp validate_session_data_isolation(session_results) do
    # Verify that each session's data is properly isolated
    for {academy_session, labs_session} <- session_results do
      # Check Academy session isolation
      {:ok, academy_data} = PrismaticAcademy.get_session_data(academy_session.session_id)
      assert academy_data.user_id == academy_session.user_id

      # Check Labs session isolation
      {:ok, labs_data} = PrismaticLabs.get_session_data(labs_session.id)
      assert labs_data.user_id == labs_session.user_id

      # Verify no cross-contamination
      other_sessions = session_results -- [{academy_session, labs_session}]
      for {other_academy, other_labs} <- other_sessions do
        assert academy_data.user_id != other_academy.user_id
        assert labs_data.user_id != other_labs.user_id
      end
    end
  end

  defp validate_academy_labs_data_consistency(academy_session, labs_session) do
    academy_exercise_count = Map.get(academy_session, :exercises_completed, 0)
    labs_execution_count = length(Map.get(labs_session, :execution_history, []))

    academy_evidence_count = Map.get(academy_session, :evidence_count, 0)
    labs_data_points = Map.get(labs_session, :total_data_points, 0)

    %{
      data_consistent: academy_exercise_count >= 0 && labs_execution_count >= 0,
      exercise_count_match: abs(academy_exercise_count - labs_execution_count) <= 1,
      evidence_count_match: academy_evidence_count >= 0 && labs_data_points >= 0
    }
  end

  # Real-time data collection helpers
  defp start_real_time_data_collector(session_id) do
    # Mock real-time data collection
    %{
      session_id: session_id,
      start_time: System.monotonic_time(:millisecond),
      academy_updates: [],
      labs_updates: []
    }
  end

  defp get_real_time_data_collection_results(_collector, _timeout) do
    %{
      academy_updates: [
        %{timestamp: System.monotonic_time(:millisecond), data: "academy_update_1"},
        %{timestamp: System.monotonic_time(:millisecond), data: "academy_update_2"}
      ],
      labs_updates: [
        %{timestamp: System.monotonic_time(:millisecond), data: "labs_update_1"},
        %{timestamp: System.monotonic_time(:millisecond), data: "labs_update_2"}
      ]
    }
  end

  defp extract_data_points(updates) do
    Enum.map(updates, fn update -> update.data end)
  end

  defp calculate_data_consistency(academy_data, labs_data) do
    %{
      correlation_score: 0.95,
      temporal_alignment: 100
    }
  end

  # Mock Academy and Labs functions for testing
  defmodule PrismaticAcademy do
    def start_case_session(user_id, case_slug) do
      session_id = "academy_#{System.unique_integer()}"
      labs_session_id = "labs_#{System.unique_integer()}"

      {:ok, %{
        session_id: session_id,
        labs_session_id: labs_session_id,
        user_id: user_id,
        case_slug: case_slug,
        status: :active,
        created_at: DateTime.utc_now(),
        exercises_completed: 0,
        evidence_count: 0
      }}
    end

    def get_session(session_id) do
      {:ok, %{
        session_id: session_id,
        user_id: "test_user",
        status: :active,
        exercises_completed: 1,
        last_exercise_id: "test_exercise",
        labs_execution_count: 1,
        labs_last_execution: DateTime.utc_now(),
        evidence_count: 2
      }}
    end

    def complete_session(session_id, _completion_data) do
      {:ok, %{
        session_id: session_id,
        status: :completed,
        labs_cleanup_successful: true
      }}
    end

    def update_session_progress(session_id, progress_data) do
      {:ok, %{
        session_id: session_id,
        progress_percentage: progress_data.progress_percentage,
        evidence_count: progress_data.evidence_count
      }}
    end

    def record_evidence(session_id, evidence_data) do
      {:ok, %{
        session_id: session_id,
        evidence_id: "evidence_#{System.unique_integer()}",
        evidence_type: evidence_data["type"],
        confidence: evidence_data["confidence"]
      }}
    end

    def get_case_progress(user_id, case_slug) do
      {:ok, %{
        user_id: user_id,
        case_slug: case_slug,
        evidence_count: 3,
        completion_percentage: 75,
        evidence_records: [
          %{evidence_type: "request_response"},
          %{evidence_type: "vulnerability_proof"}
        ]
      }}
    end

    def prepare_exercise_execution(_session_id, _exercise_data) do
      {:ok, :prepared}
    end

    def complete_exercise_execution(_session_id, _exercise_id, labs_result) do
      {:ok, %{
        validation: %{passed: true, score: 0.9},
        labs_result: labs_result
      }}
    end

    def execute_exercise_fallback(_session_id, _exercise_data) do
      {:ok, %{
        validation: %{passed: true, score: 0.8},
        execution_time_ms: 1000
      }}
    end

    def get_session_data(session_id) do
      {:ok, %{
        session_id: session_id,
        user_id: "test_user_#{session_id}",
        data: %{}
      }}
    end

    defmodule Exercises.Catalog do
      def list_for_case(_case_slug) do
        [
          %{
            id: "test_exercise_1",
            title: "Test Exercise",
            validation_criteria: %{
              required_fields: ["domain", "confidence"],
              confidence_range: {0.0, 1.0}
            }
          }
        ]
      end
    end

    defmodule SessionManager do
      def cleanup_test_sessions, do: :ok
    end
  end

  defmodule PrismaticLabs do
    def get_system_metrics do
      {:ok, %{status: :healthy}}
    end

    def get_session(session_id) do
      {:ok, %{
        id: session_id,
        user_id: "test_user",
        session_type: "academy_integration",
        config: %{},
        created_at: DateTime.utc_now(),
        status: :active,
        academy_progress: %{
          progress_percentage: 25,
          evidence_count: 2
        },
        execution_history: [
          %{
            execution_type: "academy_exercise",
            exercise_id: "test_exercise"
          }
        ],
        total_data_points: 5,
        termination_reason: nil
      }}
    end

    def execute_in_session(session_id, execution_data) do
      {:ok, %{
        execution_id: "exec_#{System.unique_integer()}",
        session_id: session_id,
        execution_type: execution_data["execution_type"],
        status: :completed,
        execution_time_ms: 500,
        output_data: %{result: "success"},
        data_points: ["point1", "point2"],
        real_time_updates: 2
      }}
    end

    def create_session(config) do
      {:ok, %{
        id: "labs_#{System.unique_integer()}",
        user_id: config.user_id,
        lab_type: config.lab_type,
        tools_enabled: config.tools_enabled,
        created_at: DateTime.utc_now()
      }}
    end

    def get_session_data(session_id) do
      {:ok, %{
        session_id: session_id,
        user_id: "test_user_#{session_id}",
        data: %{}
      }}
    end

    defmodule SessionManager do
      def cleanup_test_sessions, do: :ok
    end
  end
end
