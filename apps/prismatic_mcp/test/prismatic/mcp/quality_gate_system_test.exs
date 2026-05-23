defmodule Prismatic.MCP.QualityGateSystemTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.QualityGateSystem

  @moduletag :integration

  describe "QualityGateSystem" do
    setup do
      # Start ToolRegistry for tests
      {:ok, registry_pid} = Prismatic.MCP.ToolRegistry.start_link()

      # Start QualityGateSystem
      {:ok, quality_pid} = QualityGateSystem.start_link()

      on_exit(fn ->
        if Process.alive?(quality_pid), do: GenServer.stop(quality_pid)
        if Process.alive?(registry_pid), do: GenServer.stop(registry_pid)
      end)

      %{quality_system: quality_pid, tool_registry: registry_pid}
    end

    test "validates all doctrine pillars successfully" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      assert is_integer(result.quality_score)
      assert result.quality_score >= 0 and result.quality_score <= 100
      assert is_map(result.compliance)
      assert is_list(result.violations)
      assert is_number(result.test_coverage)
      assert is_number(result.performance_score)
      assert is_number(result.security_score)
      assert is_integer(result.validation_duration_ms)
    end

    test "validates individual tool specifications" do
      tool_spec = %{
        "name" => "test_tool",
        "description" => "A test tool for validation",
        "parameters" => %{
          "type" => "object",
          "properties" => %{
            "input" => %{"type" => "string"}
          },
          "required" => ["input"]
        }
      }

      assert {:ok, result} = QualityGateSystem.validate_tool(tool_spec)

      assert result.tool_name == "test_tool"
      assert is_boolean(result.security_compliant)
      assert is_boolean(result.performance_compliant)
      assert is_boolean(result.documentation_compliant)
      assert is_boolean(result.overall_compliant)
    end

    test "provides quality dashboard metrics" do
      assert {:ok, dashboard} = QualityGateSystem.get_quality_dashboard()

      assert is_map(dashboard)
      assert Map.has_key?(dashboard, :current_quality_score)
      assert Map.has_key?(dashboard, :doctrine_compliance)
      assert Map.has_key?(dashboard, :active_violations)
      assert Map.has_key?(dashboard, :last_validation)
      assert Map.has_key?(dashboard, :validation_history)
      assert Map.has_key?(dashboard, :trend)
    end

    test "detects performance regressions" do
      baseline_version = "v1.0.0"
      current_version = "v1.1.0"

      assert {:ok, result} =
               QualityGateSystem.detect_regressions(baseline_version, current_version)

      assert result.baseline_version == baseline_version
      assert result.current_version == current_version
      assert is_list(result.regressions)
      assert is_integer(result.regression_count)
      assert is_boolean(result.acceptable)
    end

    test "maintains validation history" do
      # Run multiple validations
      {:ok, _result1} = QualityGateSystem.validate_all()
      {:ok, _result2} = QualityGateSystem.validate_all()

      {:ok, dashboard} = QualityGateSystem.get_quality_dashboard()

      assert length(dashboard.validation_history) >= 2
      assert dashboard.trend in [:improving, :declining, :stable, :insufficient_data]
    end

    test "enforces minimum quality score threshold" do
      # This test would need to be adapted based on actual implementation
      # to test scenarios where quality score falls below threshold
      assert {:ok, result} = QualityGateSystem.validate_all()

      if result.quality_score < 90 do
        # Should return error when quality is below threshold
        assert false, "Quality score #{result.quality_score} below minimum threshold"
      else
        # Should pass when quality is above threshold
        assert result.quality_score >= 90
      end
    end

    test "validates ZERO pillar compliance (no runtime errors)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # ZERO pillar should be in compliance results
      assert Map.has_key?(result.compliance, :zero)
      assert result.compliance.zero == true
    end

    test "validates SEAL pillar compliance (security)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # SEAL pillar should be in compliance results
      assert Map.has_key?(result.compliance, :seal)
      assert result.compliance.seal == true
    end

    test "validates PERF pillar compliance (performance)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # PERF pillar should be in compliance results
      assert Map.has_key?(result.compliance, :perf)
      assert result.compliance.perf == true
    end

    test "validates TACH pillar compliance (testing)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # TACH pillar should be in compliance results
      assert Map.has_key?(result.compliance, :tach)
      assert result.compliance.tach == true
    end

    test "validates tool with missing documentation" do
      incomplete_tool = %{
        "name" => "incomplete_tool"
        # Missing description and parameters
      }

      assert {:ok, result} = QualityGateSystem.validate_tool(incomplete_tool)

      assert result.tool_name == "incomplete_tool"
      assert result.documentation_compliant == false
      assert result.overall_compliant == false
    end

    test "validates tool with proper security classification" do
      file_tool = %{
        "name" => "file_write_test",
        "description" => "Test file writing tool",
        "parameters" => %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string"},
            "content" => %{"type" => "string"}
          },
          "required" => ["path", "content"]
        }
      }

      assert {:ok, result} = QualityGateSystem.validate_tool(file_tool)

      assert result.tool_name == "file_write_test"
      # File operations should be properly classified for security
      assert result.security_compliant == true
    end

    test "calculates doctrine compliance score correctly" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # All critical pillars should be validated
      critical_pillars = [:zero, :seal, :perf, :hygiene, :nmnd, :tach, :deps, :rdme]

      Enum.each(critical_pillars, fn pillar ->
        assert Map.has_key?(result.compliance, pillar),
               "Missing compliance check for critical pillar: #{pillar}"
      end)
    end

    test "generates telemetry events during validation" do
      # Attach telemetry handler for testing
      events = []

      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:mcp, :quality_gate, :validation, :complete]
        ])

      assert {:ok, _result} = QualityGateSystem.validate_all()

      assert_receive {:telemetry, [:mcp, :quality_gate, :validation, :complete], measurements,
                      metadata}

      assert is_number(measurements.quality_score)
      assert is_number(measurements.duration)

      :telemetry.detach(ref)
    end

    test "handles validation failures gracefully" do
      # This test would need to be adapted to trigger validation failures
      # in a controlled way for testing error handling
      assert {:ok, _result} = QualityGateSystem.validate_all()
    end

    test "validates test coverage requirements (TACH pillar)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # Test coverage should be reported and meet minimum threshold
      assert result.test_coverage >= 85.0, "Test coverage below minimum: #{result.test_coverage}%"
    end

    test "validates performance requirements (PERF pillar)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # Performance score should meet requirements
      assert result.performance_score >= 80.0,
             "Performance score below minimum: #{result.performance_score}"
    end

    test "validates security requirements (SEAL pillar)" do
      assert {:ok, result} = QualityGateSystem.validate_all()

      # Security score should meet requirements
      assert result.security_score >= 90.0,
             "Security score below minimum: #{result.security_score}"
    end

    test "quality dashboard shows real-time status" do
      # Run validation to populate data
      {:ok, _validation_result} = QualityGateSystem.validate_all()

      {:ok, dashboard} = QualityGateSystem.get_quality_dashboard()

      # Dashboard should reflect recent validation
      assert dashboard.current_quality_score != nil
      assert dashboard.last_validation != nil
      assert DateTime.diff(DateTime.utc_now(), dashboard.last_validation, :second) < 10
    end

    test "tracks validation trends over time" do
      # Run multiple validations to establish trend
      {:ok, _result1} = QualityGateSystem.validate_all()
      # Small delay to ensure different timestamps
      Process.sleep(100)
      {:ok, _result2} = QualityGateSystem.validate_all()

      {:ok, dashboard} = QualityGateSystem.get_quality_dashboard()

      # Should have trend calculation
      assert dashboard.trend in [:improving, :declining, :stable, :insufficient_data]
    end
  end
end
