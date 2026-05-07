defmodule Prismatic.Contract.IntelligenceFusionContractsTest do
  @moduledoc """
  Contract tests for Intelligence Fusion system boundaries.

  Validates the contracts between OSINT, DD, and Academy systems to ensure
  proper data flow and API compatibility across system boundaries.

  ## Test Coverage

  - OSINT → Fusion interface contracts
  - Fusion → DD interface contracts
  - DD → Academy interface contracts
  - Event payload validation
  - Error response validation
  - Performance contracts

  ## Contract Definition

  Each system boundary has defined contracts for:
  1. Input payload structure
  2. Output payload structure
  3. Error response format
  4. Performance characteristics
  5. Event publishing format
  """

  use ExUnit.Case, async: true

  alias Prismatic.Intelligence.Fusion.SessionCoordinator

  # Contract test timeout
  @contract_timeout 5_000

  describe "OSINT → Fusion interface contracts" do
    @tag :contract
    test "OSINT completion event contract validation" do
      # Valid OSINT completion event payload
      valid_payload = %{
        event_type: "osint_collection_complete",
        session_id: "test_session_#{System.unique_integer()}",
        findings: [
          %{
            tool: "email-intelligence-specialist",
            data: %{
              email: "test@example.com",
              breach_count: 2,
              reputation: %{score: 0.7}
            },
            confidence: 0.85,
            timestamp: DateTime.utc_now()
          }
        ],
        total_tools: 1,
        successful_tools: 1,
        failed_tools: 0,
        timestamp: DateTime.utc_now()
      }

      # Should accept valid payload
      assert {:ok, result} = validate_osint_event_contract(valid_payload)
      assert result.valid == true
      assert result.errors == []

      # Test required fields
      required_fields = [:event_type, :session_id, :findings, :timestamp]

      for field <- required_fields do
        invalid_payload = Map.delete(valid_payload, field)
        assert {:ok, result} = validate_osint_event_contract(invalid_payload)
        assert result.valid == false
        assert field in result.missing_fields
      end
    end

    @tag :contract
    test "OSINT finding structure contract validation" do
      # Valid finding structure
      valid_finding = %{
        tool: "osint-engines-specialist",
        data: %{
          identifier: "test@example.com",
          search_results: %{
            google: [%{title: "Result", url: "https://example.com"}]
          }
        },
        confidence: 0.78,
        timestamp: DateTime.utc_now()
      }

      assert {:ok, result} = validate_finding_contract(valid_finding)
      assert result.valid == true

      # Test confidence score validation
      invalid_confidence_finding = Map.put(valid_finding, :confidence, 1.5)
      assert {:ok, result} = validate_finding_contract(invalid_confidence_finding)
      assert result.valid == false
      assert "confidence must be between 0.0 and 1.0" in result.errors

      # Test required tool field
      no_tool_finding = Map.delete(valid_finding, :tool)
      assert {:ok, result} = validate_finding_contract(no_tool_finding)
      assert result.valid == false
      assert :tool in result.missing_fields
    end

    @tag :contract
    test "OSINT error event contract validation" do
      valid_error_event = %{
        event_type: "osint_tool_error",
        session_id: "test_session_#{System.unique_integer()}",
        tool_id: "email-intelligence-specialist",
        error: %{
          type: "api_timeout",
          message: "Request timeout after 30 seconds",
          code: "TIMEOUT_ERROR"
        },
        timestamp: DateTime.utc_now()
      }

      assert {:ok, result} = validate_osint_error_contract(valid_error_event)
      assert result.valid == true
      assert result.errors == []

      # Test error structure
      invalid_error_structure = put_in(valid_error_event, [:error, :type], nil)
      assert {:ok, result} = validate_osint_error_contract(invalid_error_structure)
      assert result.valid == false
      assert "error.type is required" in result.errors
    end
  end

  describe "Fusion → DD interface contracts" do
    @tag :contract
    test "DD entity creation request contract validation" do
      valid_dd_request = %{
        entity_type: :email,
        identifier: "test@example.com",
        osint_findings: [
          %{
            tool: "email-intelligence",
            data: %{domain: "example.com", breach_count: 1},
            confidence: 0.8
          }
        ],
        metadata: %{
          session_id: "test_session_#{System.unique_integer()}",
          created_by: "intelligence_fusion",
          priority: :normal
        }
      }

      assert {:ok, result} = validate_dd_entity_request_contract(valid_dd_request)
      assert result.valid == true

      # Test entity type validation
      invalid_entity_type = Map.put(valid_dd_request, :entity_type, :invalid_type)
      assert {:ok, result} = validate_dd_entity_request_contract(invalid_entity_type)
      assert result.valid == false
      assert "invalid entity_type" in result.errors

      # Test identifier validation
      no_identifier = Map.delete(valid_dd_request, :identifier)
      assert {:ok, result} = validate_dd_entity_request_contract(no_identifier)
      assert result.valid == false
      assert :identifier in result.missing_fields
    end

    @tag :contract
    test "DD entity response contract validation" do
      valid_dd_response = %{
        entity: %{
          id: "dd_entity_123",
          identifier: "test@example.com",
          identifier_type: :email,
          metadata: %{
            aggregated_osint: %{
              breach_count: 2,
              domain_reputation: 0.7
            }
          },
          created_at: DateTime.utc_now(),
          confidence_score: 0.82
        },
        relationships: [
          %{
            id: "rel_456",
            from_entity: "dd_entity_123",
            to_entity: "dd_entity_789",
            relationship_type: :associated_domain,
            confidence: 0.9
          }
        ]
      }

      assert {:ok, result} = validate_dd_entity_response_contract(valid_dd_response)
      assert result.valid == true

      # Test entity structure
      no_entity_id = put_in(valid_dd_response, [:entity, :id], nil)
      assert {:ok, result} = validate_dd_entity_response_contract(no_entity_id)
      assert result.valid == false
      assert "entity.id is required" in result.errors
    end
  end

  describe "DD → Academy interface contracts" do
    @tag :contract
    test "Academy case creation request contract validation" do
      valid_academy_request = %{
        source_entity: %{
          id: "dd_entity_123",
          identifier: "test@example.com",
          identifier_type: :email,
          metadata: %{
            complexity_score: 0.8,
            data_richness: 0.9
          }
        },
        case_parameters: %{
          case_type: :email_investigation,
          difficulty: :intermediate,
          estimated_duration: 60,
          learning_focus: [:osint_techniques, :email_analysis]
        },
        context: %{
          session_id: "test_session_#{System.unique_integer()}",
          workflow_type: :comprehensive_investigation
        }
      }

      assert {:ok, result} = validate_academy_case_request_contract(valid_academy_request)
      assert result.valid == true

      # Test source entity validation
      no_source_entity = Map.delete(valid_academy_request, :source_entity)
      assert {:ok, result} = validate_academy_case_request_contract(no_source_entity)
      assert result.valid == false
      assert :source_entity in result.missing_fields

      # Test case parameters validation
      invalid_difficulty =
        put_in(valid_academy_request, [:case_parameters, :difficulty], :invalid)

      assert {:ok, result} = validate_academy_case_request_contract(invalid_difficulty)
      assert result.valid == false
      assert "invalid difficulty level" in result.errors
    end

    @tag :contract
    test "Academy case response contract validation" do
      valid_academy_response = %{
        case: %{
          case_id: "academy_case_456",
          identifier: "test@example.com",
          case_type: :email_investigation,
          difficulty: :intermediate,
          investigation_template: %{
            phases: ["collection", "analysis", "reporting"],
            tools_required: ["email-intel", "breach-check"],
            estimated_duration: 60
          },
          learning_objectives: [
            "Understand email intelligence gathering",
            "Analyze breach exposure patterns"
          ],
          created_at: DateTime.utc_now()
        },
        progress_tracker: %{
          current_phase: "collection",
          completion_percentage: 0,
          next_steps: ["Initialize OSINT tools", "Gather email intelligence"]
        }
      }

      assert {:ok, result} = validate_academy_case_response_contract(valid_academy_response)
      assert result.valid == true

      # Test case structure
      no_case_id = put_in(valid_academy_response, [:case, :case_id], nil)
      assert {:ok, result} = validate_academy_case_response_contract(no_case_id)
      assert result.valid == false
      assert "case.case_id is required" in result.errors
    end
  end

  describe "event publishing contracts" do
    @tag :contract
    test "session state change event contract validation" do
      valid_state_event = %{
        event: "state_changed",
        payload: %{
          session_id: "test_session_#{System.unique_integer()}",
          old_state: :osint_collection,
          new_state: :dd_processing,
          progress: 0.6,
          timestamp: DateTime.utc_now(),
          metadata: %{
            phase_duration_ms: 45_000,
            artifacts_collected: 5
          }
        }
      }

      assert {:ok, result} = validate_state_change_event_contract(valid_state_event)
      assert result.valid == true

      # Test payload structure
      no_session_id = put_in(valid_state_event, [:payload, :session_id], nil)
      assert {:ok, result} = validate_state_change_event_contract(no_session_id)
      assert result.valid == false
      assert "payload.session_id is required" in result.errors
    end

    @tag :contract
    test "error event publishing contract validation" do
      valid_error_event = %{
        event: "workflow_error",
        payload: %{
          session_id: "test_session_#{System.unique_integer()}",
          error: %{
            phase: :dd_processing,
            type: "entity_creation_failed",
            message: "Failed to create DD entity",
            details: %{
              osint_findings_count: 3,
              error_code: "DD_API_ERROR"
            }
          },
          recovery_action: "retry_with_fallback",
          timestamp: DateTime.utc_now()
        }
      }

      assert {:ok, result} = validate_workflow_error_event_contract(valid_error_event)
      assert result.valid == true

      # Test error structure requirements
      no_error_phase = put_in(valid_error_event, [:payload, :error, :phase], nil)
      assert {:ok, result} = validate_workflow_error_event_contract(no_error_phase)
      assert result.valid == false
      assert "payload.error.phase is required" in result.errors
    end
  end

  describe "performance contracts" do
    @tag :contract
    @tag timeout: @contract_timeout
    test "OSINT processing performance contract" do
      session_id = "perf_test_#{System.unique_integer()}"

      # Create session for performance testing
      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: "performance@test.com",
          entity_type: :email,
          user_id: "perf_test_user",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true, performance_test: true}
        })

      start_time = System.monotonic_time(:millisecond)

      # Execute OSINT phase
      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: ["email-intelligence-specialist"],
          timeout: 3000
        })

      # Wait for completion or timeout
      end_time =
        case wait_for_session_state(session_id, :dd_processing, 3000) do
          {:ok, _session} ->
            System.monotonic_time(:millisecond)

          {:error, :timeout} ->
            System.monotonic_time(:millisecond)
        end

      duration_ms = end_time - start_time

      # Performance contract: OSINT processing should complete within 3 seconds
      assert duration_ms < 3000,
             "OSINT processing took #{duration_ms}ms, exceeds 3000ms contract"

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :performance_test_complete)
    end

    @tag :contract
    test "memory usage performance contract" do
      initial_memory = :erlang.memory(:total)

      # Create multiple concurrent sessions to test memory usage
      session_ids =
        for i <- 1..5 do
          {:ok, session_id} =
            SessionCoordinator.create_session(%{
              target_entity: "memory_test_#{i}@example.com",
              entity_type: :email,
              user_id: "memory_test_user_#{i}",
              workflow_type: :comprehensive_investigation,
              options: %{test_mode: true}
            })

          session_id
        end

      peak_memory = :erlang.memory(:total)
      memory_increase = peak_memory - initial_memory

      # Cleanup sessions
      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :memory_test_complete)
      end

      final_memory = :erlang.memory(:total)

      # Memory contract: Should not increase by more than 50MB for 5 sessions
      # 50MB in bytes
      max_increase = 50 * 1024 * 1024

      assert memory_increase < max_increase,
             "Memory increase #{memory_increase} bytes exceeds #{max_increase} bytes contract"

      # Memory cleanup contract: Should return to within 10MB of initial after cleanup
      # 10MB
      cleanup_threshold = 10 * 1024 * 1024
      memory_diff = abs(final_memory - initial_memory)

      assert memory_diff < cleanup_threshold,
             "Memory not properly cleaned up, diff #{memory_diff} bytes exceeds #{cleanup_threshold} bytes"
    end
  end

  # ============================================================================
  # Contract Validation Functions
  # ============================================================================

  defp validate_osint_event_contract(payload) do
    errors = []
    missing_fields = []

    # Check required fields
    required_fields = [:event_type, :session_id, :findings, :timestamp]
    missing_fields = required_fields -- Map.keys(payload)

    errors =
      if missing_fields != [] do
        errors
      else
        errors
        |> validate_event_type(payload[:event_type])
        |> validate_session_id(payload[:session_id])
        |> validate_findings_list(payload[:findings])
        |> validate_timestamp(payload[:timestamp])
      end

    {:ok,
     %{
       valid: missing_fields == [] and errors == [],
       errors: errors,
       missing_fields: missing_fields
     }}
  end

  defp validate_finding_contract(finding) do
    errors = []
    missing_fields = []

    # Check required fields
    required_fields = [:tool, :data, :confidence, :timestamp]
    missing_fields = required_fields -- Map.keys(finding)

    errors =
      if missing_fields != [] do
        errors
      else
        errors
        |> validate_confidence_score(finding[:confidence])
        |> validate_tool_name(finding[:tool])
      end

    {:ok,
     %{
       valid: missing_fields == [] and errors == [],
       errors: errors,
       missing_fields: missing_fields
     }}
  end

  defp validate_osint_error_contract(error_event) do
    errors = []
    missing_fields = []

    # Check required fields
    required_fields = [:event_type, :session_id, :tool_id, :error, :timestamp]
    missing_fields = required_fields -- Map.keys(error_event)

    errors =
      if missing_fields != [] do
        errors
      else
        errors
        |> validate_error_structure(error_event[:error])
      end

    {:ok,
     %{
       valid: missing_fields == [] and errors == [],
       errors: errors,
       missing_fields: missing_fields
     }}
  end

  defp validate_dd_entity_request_contract(request) do
    errors = []
    missing_fields = []

    required_fields = [:entity_type, :identifier, :osint_findings]
    missing_fields = required_fields -- Map.keys(request)

    errors =
      if missing_fields != [] do
        errors
      else
        errors
        |> validate_entity_type(request[:entity_type])
      end

    {:ok,
     %{
       valid: missing_fields == [] and errors == [],
       errors: errors,
       missing_fields: missing_fields
     }}
  end

  defp validate_dd_entity_response_contract(response) do
    errors = []

    entity = response[:entity]

    errors =
      if entity == nil do
        ["entity is required" | errors]
      else
        errors
        |> validate_entity_id(entity[:id])
      end

    {:ok,
     %{
       valid: errors == [],
       errors: errors,
       missing_fields: []
     }}
  end

  defp validate_academy_case_request_contract(request) do
    errors = []
    missing_fields = []

    required_fields = [:source_entity, :case_parameters]
    missing_fields = required_fields -- Map.keys(request)

    errors =
      if missing_fields != [] do
        errors
      else
        case_params = request[:case_parameters]

        errors
        |> validate_difficulty_level(case_params[:difficulty])
      end

    {:ok,
     %{
       valid: missing_fields == [] and errors == [],
       errors: errors,
       missing_fields: missing_fields
     }}
  end

  defp validate_academy_case_response_contract(response) do
    errors = []

    case_data = response[:case]

    errors =
      if case_data == nil do
        ["case is required" | errors]
      else
        errors
        |> validate_case_id(case_data[:case_id])
      end

    {:ok,
     %{
       valid: errors == [],
       errors: errors,
       missing_fields: []
     }}
  end

  defp validate_state_change_event_contract(event) do
    errors = []

    payload = event[:payload]

    errors =
      if payload == nil do
        ["payload is required" | errors]
      else
        errors
        |> validate_payload_session_id(payload[:session_id])
      end

    {:ok,
     %{
       valid: errors == [],
       errors: errors,
       missing_fields: []
     }}
  end

  defp validate_workflow_error_event_contract(event) do
    errors = []

    payload = event[:payload]
    error = payload[:error]

    errors =
      cond do
        payload == nil -> ["payload is required" | errors]
        error == nil -> ["payload.error is required" | errors]
        error[:phase] == nil -> ["payload.error.phase is required" | errors]
        true -> errors
      end

    {:ok,
     %{
       valid: errors == [],
       errors: errors,
       missing_fields: []
     }}
  end

  # ============================================================================
  # Validation Helper Functions
  # ============================================================================

  defp validate_event_type(errors, event_type) when is_binary(event_type), do: errors
  defp validate_event_type(errors, _), do: ["event_type must be string" | errors]

  defp validate_session_id(errors, session_id) when is_binary(session_id), do: errors
  defp validate_session_id(errors, _), do: ["session_id must be string" | errors]

  defp validate_findings_list(errors, findings) when is_list(findings), do: errors
  defp validate_findings_list(errors, _), do: ["findings must be list" | errors]

  defp validate_timestamp(errors, %DateTime{}), do: errors
  defp validate_timestamp(errors, _), do: ["timestamp must be DateTime" | errors]

  defp validate_confidence_score(errors, score)
       when is_number(score) and score >= 0.0 and score <= 1.0 do
    errors
  end

  defp validate_confidence_score(errors, _) do
    ["confidence must be between 0.0 and 1.0" | errors]
  end

  defp validate_tool_name(errors, tool) when is_binary(tool), do: errors
  defp validate_tool_name(errors, _), do: ["tool must be string" | errors]

  defp validate_error_structure(errors, error) when is_map(error) do
    if error[:type] == nil do
      ["error.type is required" | errors]
    else
      errors
    end
  end

  defp validate_error_structure(errors, _), do: ["error must be map" | errors]

  defp validate_entity_type(errors, type) when type in [:email, :domain, :ico, :ip, :phone] do
    errors
  end

  defp validate_entity_type(errors, _), do: ["invalid entity_type" | errors]

  defp validate_entity_id(errors, id) when is_binary(id), do: errors
  defp validate_entity_id(errors, _), do: ["entity.id is required" | errors]

  defp validate_difficulty_level(errors, level)
       when level in [:beginner, :intermediate, :advanced] do
    errors
  end

  defp validate_difficulty_level(errors, _), do: ["invalid difficulty level" | errors]

  defp validate_case_id(errors, id) when is_binary(id), do: errors
  defp validate_case_id(errors, _), do: ["case.case_id is required" | errors]

  defp validate_payload_session_id(errors, id) when is_binary(id), do: errors
  defp validate_payload_session_id(errors, _), do: ["payload.session_id is required" | errors]

  defp wait_for_session_state(session_id, target_state, timeout) do
    wait_for_session_state_with_timeout(
      session_id,
      target_state,
      timeout,
      System.monotonic_time(:millisecond)
    )
  end

  defp wait_for_session_state_with_timeout(session_id, target_state, timeout, start_time) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      {:error, :timeout}
    else
      case SessionCoordinator.get_session(session_id) do
        {:ok, session} ->
          if session.workflow_state.current_phase == target_state do
            {:ok, session}
          else
            :timer.sleep(100)
            wait_for_session_state_with_timeout(session_id, target_state, timeout, start_time)
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end
end
