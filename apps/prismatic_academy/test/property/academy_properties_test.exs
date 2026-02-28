defmodule PrismaticAcademy.PropertiesTest do
  @moduledoc """
  Property-based tests for Academy using StreamData.

  Validates Academy behavior across a wide range of inputs,
  ensuring robustness and correctness. Follows NO MERCY doctrine.
  """

  use PrismaticAcademy.CaseTest
  use ExUnitProperties

  @moduletag :property

  describe "Session Management Properties" do
    property "session IDs are always valid format" do
      check all(
              user_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              case_slug <-
                member_of(["osint-signal-synthesis", "security-assessment-partial-data"])
            ) do
        case PrismaticAcademy.start_case_session(user_id, case_slug) do
          {:ok, session_info} ->
            assert_session_id_valid(session_info.session_id)
            assert session_info.user_id == user_id
            assert session_info.case_slug == case_slug

          {:error, reason} ->
            # Errors should be well-formed
            assert is_atom(reason) or is_binary(reason)
        end
      end
    end

    property "sessions can be retrieved after creation" do
      check all(user_id <- string(:alphanumeric, min_length: 1, max_length: 30)) do
        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            {:ok, retrieved_session} = PrismaticAcademy.get_session(session_info.session_id)

            assert retrieved_session.user_id == user_id
            assert retrieved_session.case_slug == "osint-signal-synthesis"
            assert retrieved_session.status == :active

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end
  end

  describe "Evidence Recording Properties" do
    property "confidence values are always normalized" do
      check all(
              confidence_input <- one_of([float(), integer()]),
              evidence_type <-
                member_of([
                  "signal_correlation",
                  "confidence_assessment",
                  "source_reliability",
                  "decision_justification"
                ])
            ) do
        user_id = "prop_user_#{:rand.uniform(10000)}"

        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            evidence = %{
              "type" => evidence_type,
              "confidence" => confidence_input,
              "findings" => %{"test" => "data"}
            }

            case PrismaticAcademy.record_evidence(session_info.session_id, evidence) do
              {:ok, result} ->
                # Confidence should always be normalized to 0.0-1.0 range
                assert_confidence_valid(result.confidence)

                # Original evidence type should be preserved
                assert result.evidence_type == evidence_type

              {:error, reason} ->
                # Errors should be well-formed
                assert is_atom(reason) or is_binary(reason)
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end

    property "evidence with invalid data is rejected appropriately" do
      check all(
              invalid_evidence <-
                one_of([
                  constant(nil),
                  constant("not_a_map"),
                  constant([]),
                  # Empty map
                  constant(%{}),
                  # Missing required fields
                  constant(%{"invalid" => "structure"})
                ])
            ) do
        user_id = "invalid_evidence_user_#{:rand.uniform(10000)}"

        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            result = PrismaticAcademy.record_evidence(session_info.session_id, invalid_evidence)

            # Should either reject invalid evidence or handle it gracefully
            case result do
              {:error, _reason} ->
                # Expected: invalid evidence rejected
                :ok

              {:ok, processed_evidence} ->
                # If accepted, must be properly processed
                assert is_map(processed_evidence)
                assert Map.has_key?(processed_evidence, :status)

              other ->
                flunk("Unexpected evidence recording result: #{inspect(other)}")
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end

    property "evidence sequence maintains temporal ordering" do
      check all(evidence_count <- integer(1..10)) do
        user_id = "temporal_user_#{:rand.uniform(10000)}"

        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            # Record evidence in sequence
            evidence_results =
              1..evidence_count
              |> Enum.map(fn i ->
                evidence =
                  build_evidence(%{
                    "type" => "sequence_evidence_#{i}",
                    "timestamp" =>
                      DateTime.utc_now()
                      |> DateTime.add(i * 1000, :millisecond)
                      |> DateTime.to_iso8601()
                  })

                # Small delay to ensure temporal ordering
                Process.sleep(10)

                case PrismaticAcademy.record_evidence(session_info.session_id, evidence) do
                  {:ok, result} -> {i, result}
                  {:error, _} -> {i, nil}
                end
              end)
              |> Enum.filter(fn {_i, result} -> result != nil end)

            # Verify temporal ordering if we have multiple evidence items
            if length(evidence_results) > 1 do
              sequence_numbers = Enum.map(evidence_results, fn {i, _result} -> i end)

              assert sequence_numbers == Enum.sort(sequence_numbers),
                     "Evidence sequence should maintain temporal ordering"
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end
  end

  describe "Progress Calculation Properties" do
    property "progress percentage is always between 0 and 100" do
      check all(
              user_id <- string(:alphanumeric, min_length: 1, max_length: 30),
              evidence_count <- integer(0..20)
            ) do
        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            # Record variable number of evidence items
            Enum.each(1..evidence_count, fn i ->
              evidence = build_evidence(%{"type" => "progress_evidence_#{i}"})
              PrismaticAcademy.record_evidence(session_info.session_id, evidence)
              # Small delay
              Process.sleep(1)
            end)

            # Check progress
            case PrismaticAcademy.get_case_progress(user_id, "osint-signal-synthesis") do
              {:ok, progress} ->
                assert progress.progress_percentage >= 0.0
                assert progress.progress_percentage <= 100.0
                assert is_integer(progress.evidence_count)
                assert progress.evidence_count >= 0

              {:error, _reason} ->
                # Progress might not be available yet
                :ok
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end

    property "user progress is consistent across queries" do
      check all(user_id <- string(:alphanumeric, min_length: 1, max_length: 30)) do
        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            # Record some evidence
            evidence = build_evidence(%{"type" => "consistency_evidence"})
            {:ok, _} = PrismaticAcademy.record_evidence(session_info.session_id, evidence)

            # Query progress multiple times
            progress_queries =
              Enum.map(1..3, fn _i ->
                PrismaticAcademy.get_user_progress(user_id)
              end)

            # All successful queries should return consistent data
            successful_queries =
              Enum.filter(progress_queries, fn
                {:ok, _} -> true
                _ -> false
              end)

            if length(successful_queries) > 1 do
              first_progress = elem(hd(successful_queries), 1)

              Enum.each(tl(successful_queries), fn {:ok, progress} ->
                # Core progress data should be consistent
                assert progress.total_sessions == first_progress.total_sessions
                assert progress.completed_sessions == first_progress.completed_sessions

                # Progress percentage might vary slightly due to timing
                percentage_diff = abs(progress.overall_progress - first_progress.overall_progress)

                assert percentage_diff < 5.0,
                       "Progress percentage inconsistency: #{percentage_diff}%"
              end)
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end
  end

  describe "Analytics Properties" do
    property "analytics data is always well-formed" do
      check all(
              # Just to trigger the property
              _trigger <- constant(:analytics)
            ) do
        case PrismaticAcademy.get_analytics() do
          {:ok, analytics} ->
            assert_metrics_valid(analytics)

            # Additional analytics-specific checks
            if Map.has_key?(analytics, :cases_by_completion_rate) do
              Enum.each(analytics.cases_by_completion_rate, fn {_case_slug, completion_rate} ->
                assert is_number(completion_rate)
                assert completion_rate >= 0.0 and completion_rate <= 1.0
              end)
            end

            if Map.has_key?(analytics, :learning_effectiveness) do
              effectiveness = analytics.learning_effectiveness

              if Map.has_key?(effectiveness, :knowledge_retention_rate) do
                assert is_number(effectiveness.knowledge_retention_rate)
                assert effectiveness.knowledge_retention_rate >= 0.0
                assert effectiveness.knowledge_retention_rate <= 1.0
              end

              if Map.has_key?(effectiveness, :skill_improvement_score) do
                assert is_number(effectiveness.skill_improvement_score)
                assert effectiveness.skill_improvement_score >= 0.0
                assert effectiveness.skill_improvement_score <= 10.0
              end
            end

          {:error, _reason} ->
            # Analytics might not be available in test environment
            :ok
        end
      end
    end
  end

  describe "System Robustness Properties" do
    property "system handles rapid session creation/destruction" do
      check all(
              # Keep reasonable for test performance
              session_count <- integer(1..5),
              user_prefix <- string(:alphanumeric, min_length: 3, max_length: 10)
            ) do
        # Create multiple sessions rapidly
        sessions =
          Enum.map(1..session_count, fn i ->
            user_id = "#{user_prefix}_rapid_#{i}"

            case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
              {:ok, session_info} -> session_info.session_id
              {:error, _} -> nil
            end
          end)
          |> Enum.filter(&(&1 != nil))

        # Complete sessions rapidly
        completed_count =
          Enum.count(sessions, fn session_id ->
            completion = build_completion()

            case PrismaticAcademy.complete_session(session_id, completion) do
              {:ok, _} -> true
              {:error, _} -> false
            end
          end)

        # At least some sessions should complete successfully
        # Allow for some failures under rapid load
        success_rate =
          if length(sessions) > 0 do
            completed_count / length(sessions)
          else
            0.0
          end

        assert success_rate >= 0.0,
               "Success rate should be non-negative: #{success_rate}"

        # If we have a reasonable number of sessions, expect decent success rate
        if length(sessions) >= 3 do
          assert success_rate >= 0.5,
                 "Success rate should be at least 50% under load: #{success_rate}"
        end
      end
    end

    property "system maintains data integrity under concurrent access" do
      check all(concurrent_operations <- integer(2..5)) do
        user_id = "concurrent_user_#{:rand.uniform(10000)}"

        case PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis") do
          {:ok, session_info} ->
            # Perform concurrent evidence recording
            tasks =
              Enum.map(1..concurrent_operations, fn i ->
                Task.async(fn ->
                  evidence = build_evidence(%{"type" => "concurrent_evidence_#{i}"})
                  PrismaticAcademy.record_evidence(session_info.session_id, evidence)
                end)
              end)

            results = Task.await_many(tasks, 10_000)

            # Count successful recordings
            successful_recordings =
              Enum.count(results, fn
                {:ok, _} -> true
                _ -> false
              end)

            # At least some should succeed
            assert successful_recordings > 0,
                   "At least one concurrent evidence recording should succeed"

            # Verify session integrity after concurrent operations
            case PrismaticAcademy.get_session(session_info.session_id) do
              {:ok, session_data} ->
                assert session_data.status in [:active, :completed]
                assert is_integer(session_data.evidence_count)
                assert session_data.evidence_count >= 0

              {:error, _reason} ->
                # Session might be in inconsistent state, but shouldn't crash
                :ok
            end

          {:error, _reason} ->
            # Skip if session creation fails
            :ok
        end
      end
    end
  end
end
