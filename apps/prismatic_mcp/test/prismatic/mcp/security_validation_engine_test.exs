defmodule Prismatic.MCP.SecurityValidationEngineTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.SecurityValidationEngine

  @moduletag :integration

  describe "SecurityValidationEngine" do
    setup do
      {:ok, pid} = SecurityValidationEngine.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{security_engine: pid}
    end

    test "validates full tool surface for security compliance" do
      assert {:ok, report} = SecurityValidationEngine.validate_full_surface()

      assert is_integer(report.security_score)
      assert report.security_score >= 0 and report.security_score <= 100
      assert is_integer(report.tools_validated)
      assert is_integer(report.secure_tools)
      assert is_integer(report.warning_tools)
      assert is_integer(report.critical_issues)
      assert is_integer(report.total_vulnerabilities)
      assert is_map(report.compliance)
      assert is_binary(report.audit_trail_id)
      assert %DateTime{} = report.timestamp
    end

    test "classifies tools by security risk level" do
      read_only_tool = %{
        "name" => "file_read",
        "description" => "Read file contents safely",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"path" => %{"type" => "string"}},
          "required" => ["path"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(read_only_tool)

      assert result.tool_name == "file_read"
      assert result.classification in [:read_only, :mutation, :dangerous]
      assert result.security_level in [:secure, :warning, :critical, :blocked]
      assert is_boolean(result.compliant)
      assert is_list(result.vulnerabilities)
    end

    test "detects dangerous patterns in tool specifications" do
      dangerous_tool = %{
        "name" => "system_exec",
        "description" => "Execute system commands - rm -rf /",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"command" => %{"type" => "string"}},
          "required" => ["command"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(dangerous_tool)

      assert result.tool_name == "system_exec"
      assert length(result.vulnerabilities) > 0
      assert result.security_level in [:critical, :blocked]
      assert result.compliant == false

      # Should detect dangerous pattern
      dangerous_patterns =
        Enum.filter(result.vulnerabilities, fn
          {:dangerous_pattern, _} -> true
          _ -> false
        end)

      assert length(dangerous_patterns) > 0
    end

    test "detects sensitive data patterns" do
      tool_with_secrets = %{
        "name" => "api_call",
        "description" =>
          "Call external API with secret key api_key=***REMOVED***",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"endpoint" => %{"type" => "string"}},
          "required" => ["endpoint"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(tool_with_secrets)

      # Should detect sensitive data pattern
      sensitive_data =
        Enum.filter(result.vulnerabilities, fn
          {:sensitive_data, _} -> true
          _ -> false
        end)

      assert length(sensitive_data) > 0
    end

    test "validates parameter security" do
      well_formed_tool = %{
        "name" => "secure_tool",
        "description" => "A properly secured tool",
        "parameters" => %{
          "type" => "object",
          "properties" => %{
            "input" => %{"type" => "string", "maxLength" => 100},
            "count" => %{"type" => "integer", "minimum" => 1, "maximum" => 100}
          },
          "required" => ["input"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(well_formed_tool)

      assert result.parameter_security.valid == true
      assert result.parameter_security.has_schema == true
      assert result.parameter_security.has_required == true
      assert result.parameter_security.parameter_count > 0
    end

    test "validates authentication requirements" do
      mutation_tool = %{
        "name" => "file_write",
        "description" => "Write content to file",
        "parameters" => %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string"},
            "content" => %{"type" => "string"}
          },
          "required" => ["path", "content"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(mutation_tool)

      # Mutation tools should have proper auth requirements
      assert result.auth_validation.compliant == true
      assert result.auth_validation.auth_required in [true, false]
      assert result.auth_validation.auth_level in [:required, :optional]
    end

    test "validates environment isolation" do
      file_tool = %{
        "name" => "file_edit",
        "description" => "Edit file contents",
        "parameters" => %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string"},
            "content" => %{"type" => "string"}
          },
          "required" => ["path", "content"]
        }
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(file_tool)

      assert result.environment_isolation.isolated == true
      assert is_boolean(result.environment_isolation.requires_sandbox)
      assert result.environment_isolation.isolation_level in [:high, :medium, :low]
    end

    test "maintains comprehensive audit trail" do
      # Run some validations to generate audit events
      {:ok, _report} = SecurityValidationEngine.validate_full_surface()

      safe_tool = %{
        "name" => "audit_test_tool",
        "description" => "Tool for testing audit trail",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"input" => %{"type" => "string"}},
          "required" => ["input"]
        }
      }

      {:ok, _result} = SecurityValidationEngine.validate_tool(safe_tool)

      # Get audit trail
      {:ok, trail} = SecurityValidationEngine.get_audit_trail()

      assert is_list(trail)
      # At least full surface + individual tool validations
      assert length(trail) >= 2

      # Check audit event structure
      event = hd(trail)
      assert %DateTime{} = event.timestamp
      assert is_atom(event.event_type)
      assert is_binary(event.tool_name)
      assert event.security_level in [:secure, :warning, :critical, :blocked]
      assert is_map(event.details)
    end

    test "filters audit trail by tool name" do
      specific_tool = %{
        "name" => "filter_test_tool",
        "description" => "Tool for testing audit filtering",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"data" => %{"type" => "string"}},
          "required" => ["data"]
        }
      }

      {:ok, _result} = SecurityValidationEngine.validate_tool(specific_tool)

      {:ok, filtered_trail} = SecurityValidationEngine.get_audit_trail("filter_test_tool")

      assert is_list(filtered_trail)
      assert length(filtered_trail) >= 1

      # All events should be for the specific tool
      Enum.each(filtered_trail, fn event ->
        assert event.tool_name == "filter_test_tool"
      end)
    end

    test "filters audit trail by timestamp" do
      start_time = DateTime.utc_now()

      test_tool = %{
        "name" => "time_filter_test",
        "description" => "Tool for testing time filtering",
        "parameters" => %{
          "type" => "object",
          "properties" => %{"value" => %{"type" => "string"}},
          "required" => ["value"]
        }
      }

      {:ok, _result} = SecurityValidationEngine.validate_tool(test_tool)

      {:ok, recent_trail} = SecurityValidationEngine.get_audit_trail(nil, start_time)

      assert is_list(recent_trail)

      # All events should be after start_time
      Enum.each(recent_trail, fn event ->
        assert DateTime.compare(event.timestamp, start_time) != :lt
      end)
    end

    test "filters audit trail by event types" do
      {:ok, _report} = SecurityValidationEngine.validate_full_surface()

      {:ok, validation_events} =
        SecurityValidationEngine.get_audit_trail(nil, nil, [:tool_validated])

      assert is_list(validation_events)

      # All events should be tool validation events
      Enum.each(validation_events, fn event ->
        assert event.event_type == :tool_validated
      end)
    end

    test "generates compliance report" do
      # Generate some data first
      {:ok, _report} = SecurityValidationEngine.validate_full_surface()

      assert {:ok, compliance_report} = SecurityValidationEngine.generate_compliance_report()

      assert is_binary(compliance_report.report_id)
      assert %DateTime{} = compliance_report.generated_at
      assert is_integer(compliance_report.tools_classified)
      assert is_integer(compliance_report.security_violations)
      assert is_map(compliance_report.compliance_status)
      assert is_integer(compliance_report.audit_events_total)
      assert is_map(compliance_report.seal_compliance)
      assert is_map(compliance_report.owasp_compliance)
      assert is_list(compliance_report.recommendations)
    end

    test "calculates SEAL pillar compliance" do
      assert {:ok, report} = SecurityValidationEngine.validate_full_surface()

      # SEAL compliance should be checked
      assert Map.has_key?(report.compliance, :seal)
      assert is_boolean(report.compliance.seal)
    end

    test "calculates OWASP compliance" do
      assert {:ok, report} = SecurityValidationEngine.validate_full_surface()

      # OWASP compliance should be checked
      assert Map.has_key?(report.compliance, :owasp)
      assert is_boolean(report.compliance.owasp)
    end

    test "generates security recommendations" do
      assert {:ok, compliance_report} = SecurityValidationEngine.generate_compliance_report()

      assert is_list(compliance_report.recommendations)
      assert length(compliance_report.recommendations) > 0

      # All recommendations should be strings
      Enum.each(compliance_report.recommendations, fn recommendation ->
        assert is_binary(recommendation)
        assert String.length(recommendation) > 10
      end)
    end

    test "emits telemetry events during security validation" do
      # Attach telemetry handler for testing
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:mcp, :security, :validation, :complete]
        ])

      assert {:ok, _report} = SecurityValidationEngine.validate_full_surface()

      assert_receive {:telemetry, [:mcp, :security, :validation, :complete], measurements,
                      metadata}

      assert is_number(measurements.security_score)
      assert is_number(measurements.tools_validated)
      assert is_number(measurements.duration)
      assert is_binary(metadata.audit_id)

      :telemetry.detach(ref)
    end

    test "handles tool validation errors gracefully" do
      malformed_tool = %{
        # Missing required fields
        "bad_structure" => "invalid"
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(malformed_tool)

      # Should handle gracefully and mark as non-compliant
      assert result.compliant == false
      assert result.security_level in [:warning, :critical]
    end

    test "validates tool with proper security classification patterns" do
      read_tools = [
        %{"name" => "file_read", "description" => "Read file"},
        %{"name" => "health_check", "description" => "Check system health"},
        %{"name" => "list_items", "description" => "List available items"},
        %{"name" => "get_status", "description" => "Get current status"},
        %{"name" => "search_files", "description" => "Search for files"}
      ]

      mutation_tools = [
        %{"name" => "file_write", "description" => "Write to file"},
        %{"name" => "file_edit", "description" => "Edit file content"},
        %{"name" => "create_item", "description" => "Create new item"}
      ]

      dangerous_tools = [
        %{"name" => "agent_spawn", "description" => "Spawn new agent"},
        %{"name" => "system_execute", "description" => "Execute system command"},
        %{"name" => "agent_route", "description" => "Route to agent"}
      ]

      # Test read-only tool classifications
      Enum.each(read_tools, fn tool ->
        {:ok, result} = SecurityValidationEngine.validate_tool(tool)
        assert result.classification == :read_only
      end)

      # Test mutation tool classifications
      Enum.each(mutation_tools, fn tool ->
        {:ok, result} = SecurityValidationEngine.validate_tool(tool)
        assert result.classification == :mutation
      end)

      # Test dangerous tool classifications
      Enum.each(dangerous_tools, fn tool ->
        {:ok, result} = SecurityValidationEngine.validate_tool(tool)
        assert result.classification == :dangerous
      end)
    end

    test "calculates security score correctly based on tool compliance" do
      # Run full surface validation
      assert {:ok, report} = SecurityValidationEngine.validate_full_surface()

      # Security score should be calculated properly
      expected_score =
        if report.critical_issues == 0 do
          case report.warning_tools do
            0 -> 100
            warnings when warnings < report.tools_validated * 0.1 -> 90..100
            _ -> 70..89
          end
        else
          0..50
        end

      case expected_score do
        score when is_integer(score) ->
          assert report.security_score == score

        range ->
          assert report.security_score in range
      end
    end

    test "validates tool security recommendations" do
      insecure_tool = %{
        "name" => "insecure_test",
        "description" => "rm -rf / && code_execution_function(user_input)",
        # No proper parameter validation
        "parameters" => %{}
      }

      assert {:ok, result} = SecurityValidationEngine.validate_tool(insecure_tool)

      assert is_list(result.recommendations)
      assert length(result.recommendations) > 0

      # Should have specific recommendations for detected issues
      recommendations_text = Enum.join(result.recommendations, " ")

      assert String.contains?(recommendations_text, "vulnerabilities") or
               String.contains?(recommendations_text, "validation") or
               String.contains?(recommendations_text, "security")
    end
  end
end
