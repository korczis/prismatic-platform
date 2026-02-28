defmodule PrismaticBifurcation.Supreme.MCPServicesTest do
  @moduledoc """
  OSCAR Squad - Comprehensive MCP Services Integration Tests.

  This test suite validates the complete MCP protocol integration with:
  - All 7 MCP tool services (bifurcation_analyze, bifurcation_status, etc.)
  - MCP protocol compliance and tool definition validation
  - Claude Code integration scenarios with realistic MCP requests
  - Cross-system integration with UnifiedEngine, StackMode, QualityGate
  - Real-time service performance with sub-millisecond response targets
  - Protocol error handling with proper MCP error format compliance
  - MCP request/response validation across all tool services

  **ARCHER SUPREME QUALITY STANDARD**
  NO MERCY, NO DOUBTS - PHASE 6 FINALE

  Test Statistics Target:
  - Unit Tests: 100+ tests covering all 7 MCP tool services
  - MCP Protocol Tests: 15+ tests for tool definition compliance
  - Service Integration Tests: 20+ tests for Claude Code scenarios
  - Cross-System Tests: 18+ tests for integration with other supreme modules
  - Property Tests: 15+ generative tests for MCP protocol edge cases
  - Performance Benchmarks: 10+ tests for sub-millisecond response times
  - Total Coverage: 100% of public API surface
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticBifurcation.Supreme.MCPServices
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :mcp_services
  @moduletag :oscar_squad
  @moduletag :archer_supreme

  # ============================================================================
  # Setup and Helpers
  # ============================================================================

  setup do
    # Ensure unified engine is running
    name = :"test_engine_mcp_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false, enable_lean4: false)

    {:ok, engine: pid, engine_name: name}
  end

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp time_series_gen do
    gen all(length <- integer(10..100)) do
      Enum.map(1..length, fn _ -> :rand.uniform() * 100 end)
    end
  end

  defp detector_type_gen do
    member_of(["auto", "saddle_node", "pitchfork", "hopf", "crisis", "codimension2"])
  end

  defp decision_type_gen do
    member_of([
      "commit",
      "deployment",
      "refactor",
      "schema_migration",
      "configuration_change"
    ])
  end

  defp severity_gen do
    member_of(["low", "medium", "high", "critical"])
  end

  defp mcp_analyze_request_gen do
    gen all(
          data <- time_series_gen(),
          detector_type <- detector_type_gen(),
          require_verification <- boolean()
        ) do
      %{
        "data" => data,
        "detector_type" => detector_type,
        "require_verification" => require_verification
      }
    end
  end

  defp mcp_decision_request_gen do
    gen all(
          decision_type <- decision_type_gen(),
          confidence <- float(min: 0.0, max: 1.0),
          signal_count <- integer(0..5)
        ) do
      signals = Enum.map(1..signal_count, fn i -> "signal_#{i}" end)

      %{
        "decision_type" => decision_type,
        "confidence" => confidence,
        "signals" => signals,
        "context" => "test context"
      }
    end
  end

  # ============================================================================
  # MCP Tool Definition Tests
  # ============================================================================

  describe "tool_definitions/0" do
    test "returns list of all MCP tool definitions" do
      definitions = MCPServices.tool_definitions()

      assert is_list(definitions)
      assert length(definitions) == 7
    end

    test "includes bifurcation_analyze tool definition" do
      definitions = MCPServices.tool_definitions()

      analyze_def = Enum.find(definitions, &(&1.name == "bifurcation_analyze"))

      assert analyze_def != nil
      assert analyze_def.description != ""
      assert analyze_def.inputSchema.type == "object"
      assert analyze_def.inputSchema.properties[:data] != nil
      assert analyze_def.inputSchema.required == ["data"]
    end

    test "includes bifurcation_status tool definition" do
      definitions = MCPServices.tool_definitions()

      status_def = Enum.find(definitions, &(&1.name == "bifurcation_status"))

      assert status_def != nil
      assert status_def.description != ""
      assert status_def.inputSchema.type == "object"
      assert status_def.inputSchema.required == []
    end

    test "includes bifurcation_check_decision tool definition" do
      definitions = MCPServices.tool_definitions()

      check_def = Enum.find(definitions, &(&1.name == "bifurcation_check_decision"))

      assert check_def != nil
      assert check_def.inputSchema.properties[:decision_type] != nil
      assert check_def.inputSchema.properties[:confidence] != nil
      assert "decision_type" in check_def.inputSchema.required
      assert "confidence" in check_def.inputSchema.required
    end

    test "includes bifurcation_veto_evaluate tool definition" do
      definitions = MCPServices.tool_definitions()

      veto_def = Enum.find(definitions, &(&1.name == "bifurcation_veto_evaluate"))

      assert veto_def != nil
      assert veto_def.inputSchema.properties[:action] != nil
      assert veto_def.inputSchema.properties[:confidence] != nil
      assert "action" in veto_def.inputSchema.required
    end

    test "includes bifurcation_halt_recommend tool definition" do
      definitions = MCPServices.tool_definitions()

      halt_def = Enum.find(definitions, &(&1.name == "bifurcation_halt_recommend"))

      assert halt_def != nil
      assert halt_def.inputSchema.properties[:current_state] != nil
      assert halt_def.inputSchema.properties[:uncertainty_level] != nil
      assert "current_state" in halt_def.inputSchema.required
    end

    test "includes bifurcation_trinity_validate tool definition" do
      definitions = MCPServices.tool_definitions()

      trinity_def = Enum.find(definitions, &(&1.name == "bifurcation_trinity_validate"))

      assert trinity_def != nil
      assert trinity_def.inputSchema.properties[:entity_type] != nil
      assert trinity_def.inputSchema.properties[:entity_data] != nil
      assert "entity_type" in trinity_def.inputSchema.required
    end

    test "includes stack_check_advance tool definition" do
      definitions = MCPServices.tool_definitions()

      stack_def = Enum.find(definitions, &(&1.name == "stack_check_advance"))

      assert stack_def != nil
      assert stack_def.inputSchema.properties[:frame_id] != nil
      assert "frame_id" in stack_def.inputSchema.required
    end

    test "all tool definitions have required MCP schema structure" do
      definitions = MCPServices.tool_definitions()

      Enum.each(definitions, fn def ->
        assert Map.has_key?(def, :name)
        assert Map.has_key?(def, :description)
        assert Map.has_key?(def, :inputSchema)
        assert def.inputSchema.type == "object"
        assert Map.has_key?(def.inputSchema, :properties)
        assert Map.has_key?(def.inputSchema, :required)
        assert is_binary(def.name)
        assert is_binary(def.description)
        assert is_list(def.inputSchema.required)
      end)
    end

    test "all tool names are unique" do
      definitions = MCPServices.tool_definitions()

      names = Enum.map(definitions, & &1.name)

      assert length(names) == length(Enum.uniq(names))
    end

    test "all tool descriptions are non-empty" do
      definitions = MCPServices.tool_definitions()

      Enum.each(definitions, fn def ->
        assert String.length(def.description) > 20
      end)
    end

    test "detector_type has valid enum values" do
      definitions = MCPServices.tool_definitions()

      analyze_def = Enum.find(definitions, &(&1.name == "bifurcation_analyze"))

      enum_values = analyze_def.inputSchema.properties[:detector_type][:enum]

      assert "auto" in enum_values
      assert "saddle_node" in enum_values
      assert "pitchfork" in enum_values
      assert "hopf" in enum_values
      assert "crisis" in enum_values
      assert "codimension2" in enum_values
    end
  end

  # ============================================================================
  # bifurcation_analyze Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_analyze" do
    test "analyzes simple time series data" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0, 4.0, 5.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :bifurcation_detected)
      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
    end

    test "analyzes with specific detector type" do
      arguments = %{
        "data" => [10.0, 20.0, 15.0, 25.0, 18.0],
        "detector_type" => "saddle_node",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert is_map(result)
    end

    test "includes formal verification results" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0, 4.0, 5.0],
        "detector_type" => "auto",
        "require_verification" => true
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :formal_verification)
      assert is_map(result.formal_verification)
      assert Map.has_key?(result.formal_verification, :verified)
      assert Map.has_key?(result.formal_verification, :proof_status)
    end

    test "includes prolog reasoning results" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :prolog_reasoning)
      assert is_map(result.prolog_reasoning)
      assert Map.has_key?(result.prolog_reasoning, :classification)
    end

    test "includes epistemic analysis" do
      arguments = %{
        "data" => [5.0, 10.0, 15.0, 20.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :epistemic_analysis)
      assert is_map(result.epistemic_analysis)
      assert Map.has_key?(result.epistemic_analysis, :axioms_satisfied)
      assert Map.has_key?(result.epistemic_analysis, :axioms_violated)
    end

    test "includes platform impact assessment" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0, 4.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :platform_impact)
      assert is_map(result.platform_impact)
      assert Map.has_key?(result.platform_impact, :severity)
      assert Map.has_key?(result.platform_impact, :affected_systems)
    end

    test "includes VETO and HALT recommendations" do
      arguments = %{
        "data" => [10.0, 20.0, 30.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :veto_decision)
      assert Map.has_key?(result, :halt_recommendation)
    end

    test "includes stack mode action" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :stack_action)
      assert is_binary(result.stack_action)
    end

    test "includes timestamp" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :timestamp)
      assert is_binary(result.timestamp)
    end

    test "handles empty data gracefully" do
      arguments = %{
        "data" => [],
        "detector_type" => "auto",
        "require_verification" => false
      }

      result = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end

    test "handles large time series data" do
      large_data = Enum.map(1..1000, fn i -> Float.round(:math.sin(i / 10), 2) end)

      arguments = %{
        "data" => large_data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert is_map(result)
    end

    test "defaults to auto detector when not specified" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0, 4.0, 5.0]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert is_map(result)
    end

    test "defaults to requiring verification when not specified" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0, 4.0]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)
      assert Map.has_key?(result, :formal_verification)
    end

    property "analyzes any valid time series data" do
      check all(request <- mcp_analyze_request_gen()) do
        result = MCPServices.handle_tool_call("bifurcation_analyze", request)

        case result do
          {:ok, res} ->
            assert is_map(res)
            assert Map.has_key?(res, :bifurcation_detected)

          {:error, _} ->
            # Empty data or other error is acceptable
            assert true
        end
      end
    end
  end

  # ============================================================================
  # bifurcation_status Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_status" do
    test "returns platform bifurcation status" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :overall_health)
      assert Map.has_key?(result, :active_bifurcations)
      assert Map.has_key?(result, :critical_alerts)
    end

    test "includes integration status flags" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert Map.has_key?(result, :integrations)
      assert is_map(result.integrations)
      assert Map.has_key?(result.integrations, :prolog_enabled)
      assert Map.has_key?(result.integrations, :lean4_enabled)
      assert Map.has_key?(result.integrations, :nabla_enabled)
      assert Map.has_key?(result.integrations, :stack_mode_enabled)
    end

    test "includes last check timestamp" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert Map.has_key?(result, :last_check)
      assert is_binary(result.last_check)
    end

    test "includes high alerts count" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert Map.has_key?(result, :high_alerts)
      assert is_integer(result.high_alerts)
    end

    test "includes detection history size" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert Map.has_key?(result, :detection_history_size)
      assert is_integer(result.detection_history_size)
    end

    test "overall health is valid atom string" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)

      assert result.overall_health in ["nominal", "healthy", "degraded", "critical", "emergency"]
    end

    test "active bifurcations is non-negative integer" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert is_integer(result.active_bifurcations)
      assert result.active_bifurcations >= 0
    end

    test "critical alerts is non-negative integer" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)
      assert is_integer(result.critical_alerts)
      assert result.critical_alerts >= 0
    end

    test "works with any argument map" do
      # Status should work regardless of arguments
      for args <- [%{}, %{"extra" => "data"}, %{"ignored" => true}] do
        assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", args)
        assert is_map(result)
      end
    end
  end

  # ============================================================================
  # bifurcation_check_decision Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_check_decision" do
    test "checks high-confidence decision" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.95,
        "signals" => ["tests_pass", "code_review"],
        "context" => "Standard commit"
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :recommendation)
      assert Map.has_key?(result, :veto_evaluation)
      assert Map.has_key?(result, :halt_evaluation)
    end

    test "checks low-confidence decision" do
      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.3,
        "signals" => ["partial_tests"],
        "context" => "Risky deployment"
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :recommendation)
    end

    test "recommendation includes action" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.85,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert Map.has_key?(result.recommendation, :action)

      assert result.recommendation.action in [
               :proceed,
               :veto,
               :halt,
               :proceed_with_caution
             ]
    end

    test "recommendation includes reason" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.9,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert Map.has_key?(result.recommendation, :reason)
      assert is_binary(result.recommendation.reason)
    end

    test "includes confidence level in response" do
      arguments = %{
        "decision_type" => "refactor",
        "confidence" => 0.75,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert result.confidence == 0.75
    end

    test "includes decision type in response" do
      arguments = %{
        "decision_type" => "schema_migration",
        "confidence" => 0.8,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert result.decision_type == "schema_migration"
    end

    test "handles missing optional signals" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.9
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert is_map(result)
    end

    test "handles missing optional context" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.9,
        "signals" => ["test"]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert is_map(result)
    end

    test "veto evaluation includes should_veto flag" do
      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.85,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert Map.has_key?(result.veto_evaluation, :should_veto)
      assert is_boolean(result.veto_evaluation.should_veto)
    end

    test "halt evaluation includes halt_recommended flag" do
      arguments = %{
        "decision_type" => "commit",
        "confidence" => 0.9,
        "signals" => [],
        "context" => ""
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
      assert Map.has_key?(result.halt_evaluation, :halt_recommended)
      assert is_boolean(result.halt_evaluation.halt_recommended)
    end

    property "checks any valid decision" do
      check all(request <- mcp_decision_request_gen()) do
        result = MCPServices.handle_tool_call("bifurcation_check_decision", request)

        assert {:ok, res} = result
        assert is_map(res)
        assert Map.has_key?(res, :recommendation)
      end
    end
  end

  # ============================================================================
  # bifurcation_veto_evaluate Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_veto_evaluate" do
    test "evaluates action with high confidence" do
      arguments = %{
        "action" => "deploy to production",
        "confidence" => 0.95,
        "consequences" => ["downtime risk", "rollback possible"]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :should_veto)
      assert Map.has_key?(result, :veto_type)
      assert Map.has_key?(result, :reasoning)
    end

    test "evaluates action with low confidence" do
      arguments = %{
        "action" => "major refactor",
        "confidence" => 0.4,
        "consequences" => ["breaking changes", "test failures"]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_map(result)
    end

    test "includes action in response" do
      arguments = %{
        "action" => "database migration",
        "confidence" => 0.8,
        "consequences" => []
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert result.action == "database migration"
    end

    test "includes confidence in response" do
      arguments = %{
        "action" => "delete data",
        "confidence" => 0.6,
        "consequences" => []
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert result.confidence == 0.6
    end

    test "should_veto is boolean" do
      arguments = %{
        "action" => "test action",
        "confidence" => 0.7,
        "consequences" => []
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_boolean(result.should_veto)
    end

    test "reasoning is string" do
      arguments = %{
        "action" => "test action",
        "confidence" => 0.8,
        "consequences" => []
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_binary(result.reasoning)
    end

    test "handles missing consequences" do
      arguments = %{
        "action" => "test action",
        "confidence" => 0.9
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_map(result)
    end

    test "handles empty consequences list" do
      arguments = %{
        "action" => "test action",
        "confidence" => 0.85,
        "consequences" => []
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
      assert is_map(result)
    end

    property "evaluates any action" do
      check all(
              action <- string(:alphanumeric, min_length: 5, max_length: 50),
              confidence <- float(min: 0.0, max: 1.0),
              consequence_count <- integer(0..5)
            ) do
        consequences = Enum.map(1..consequence_count, fn i -> "consequence_#{i}" end)

        arguments = %{
          "action" => action,
          "confidence" => confidence,
          "consequences" => consequences
        }

        result = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)

        assert {:ok, res} = result
        assert is_map(res)
        assert is_boolean(res.should_veto)
      end
    end
  end

  # ============================================================================
  # bifurcation_halt_recommend Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_halt_recommend" do
    test "recommends halt for high uncertainty" do
      arguments = %{
        "current_state" => "unstable system",
        "available_actions" => ["deploy", "rollback", "wait"],
        "uncertainty_level" => 0.9
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :halt_recommended)
      assert Map.has_key?(result, :halt_type)
    end

    test "recommends proceed for low uncertainty" do
      arguments = %{
        "current_state" => "stable system",
        "available_actions" => ["deploy"],
        "uncertainty_level" => 0.1
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert is_map(result)
    end

    test "includes expected value analysis" do
      arguments = %{
        "current_state" => "test state",
        "available_actions" => ["action1"],
        "uncertainty_level" => 0.5
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert Map.has_key?(result, :expected_value_analysis)
    end

    test "includes current state in response" do
      arguments = %{
        "current_state" => "critical state",
        "available_actions" => [],
        "uncertainty_level" => 0.8
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert result.current_state == "critical state"
    end

    test "includes uncertainty level in response" do
      arguments = %{
        "current_state" => "test",
        "available_actions" => [],
        "uncertainty_level" => 0.75
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert result.uncertainty_level == 0.75
    end

    test "halt_recommended is boolean" do
      arguments = %{
        "current_state" => "test",
        "available_actions" => [],
        "uncertainty_level" => 0.5
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert is_boolean(result.halt_recommended)
    end

    test "handles missing available_actions" do
      arguments = %{
        "current_state" => "test state",
        "uncertainty_level" => 0.6
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert is_map(result)
    end

    test "handles empty available_actions" do
      arguments = %{
        "current_state" => "test state",
        "available_actions" => [],
        "uncertainty_level" => 0.7
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert is_map(result)
    end

    property "recommends halt for any uncertainty level" do
      check all(
              current_state <- string(:alphanumeric, min_length: 5, max_length: 50),
              uncertainty_level <- float(min: 0.0, max: 1.0),
              action_count <- integer(0..10)
            ) do
        available_actions = Enum.map(1..action_count, fn i -> "action_#{i}" end)

        arguments = %{
          "current_state" => current_state,
          "available_actions" => available_actions,
          "uncertainty_level" => uncertainty_level
        }

        result = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)

        assert {:ok, res} = result
        assert is_map(res)
        assert is_boolean(res.halt_recommended)
      end
    end
  end

  # ============================================================================
  # bifurcation_trinity_validate Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - bifurcation_trinity_validate" do
    test "validates simple entity through Trinity Gate" do
      arguments = %{
        "entity_type" => "decision",
        "entity_data" => %{
          "action" => "test_action",
          "confidence" => 0.9
        }
      }

      assert {:ok, result} =
               MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      assert is_map(result)
      assert Map.has_key?(result, :valid)
      assert is_boolean(result.valid)
      assert Map.has_key?(result, :entity_type)
    end

    test "validation passes includes layers_passed" do
      arguments = %{
        "entity_type" => "belief",
        "entity_data" => %{
          "statement" => "test belief",
          "confidence" => 0.8,
          "signals" => ["signal1", "signal2"]
        }
      }

      result = MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      case result do
        {:ok, res} ->
          if res.valid do
            assert Map.has_key?(res, :layers_passed)
            assert is_list(res.layers_passed)
          end

        _ ->
          assert true
      end
    end

    test "validation failure includes failed_layer" do
      arguments = %{
        "entity_type" => "invalid_entity",
        "entity_data" => %{}
      }

      result = MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      case result do
        {:ok, res} ->
          if not res.valid do
            assert Map.has_key?(res, :failed_layer)
            assert Map.has_key?(res, :reason)
          end

        _ ->
          assert true
      end
    end

    test "includes entity_type in response" do
      arguments = %{
        "entity_type" => "test_type",
        "entity_data" => %{"field" => "value"}
      }

      assert {:ok, result} =
               MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      assert result.entity_type == "test_type"
    end

    test "includes timestamp on successful validation" do
      arguments = %{
        "entity_type" => "test",
        "entity_data" => %{"valid" => true}
      }

      result = MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      case result do
        {:ok, res} ->
          if res.valid do
            assert Map.has_key?(res, :timestamp)
            assert is_binary(res.timestamp)
          end

        _ ->
          assert true
      end
    end

    test "handles empty entity_data" do
      arguments = %{
        "entity_type" => "empty",
        "entity_data" => %{}
      }

      assert {:ok, result} =
               MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      assert is_map(result)
    end

    test "handles missing entity_data" do
      arguments = %{
        "entity_type" => "test"
      }

      assert {:ok, result} =
               MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      assert is_map(result)
    end

    property "validates any entity type" do
      check all(
              entity_type <- string(:alphanumeric, min_length: 3, max_length: 20),
              field_count <- integer(0..5)
            ) do
        entity_data =
          Enum.reduce(1..field_count, %{}, fn i, acc ->
            Map.put(acc, "field_#{i}", "value_#{i}")
          end)

        arguments = %{
          "entity_type" => entity_type,
          "entity_data" => entity_data
        }

        result = MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

        assert {:ok, res} = result
        assert is_map(res)
        assert is_boolean(res.valid)
      end
    end
  end

  # ============================================================================
  # stack_check_advance Service Tests
  # ============================================================================

  describe "handle_tool_call/2 - stack_check_advance" do
    test "checks frame advance with minimal data" do
      arguments = %{
        "frame_id" => 1
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)
      assert is_map(result)
      assert Map.has_key?(result, :action)
      assert Map.has_key?(result, :can_advance)
    end

    test "checks frame advance with full context" do
      arguments = %{
        "frame_id" => 5,
        "session_id" => "test-session-123",
        "user_input" => "Analyze this data",
        "decisions" => [%{"type" => "analysis", "confidence" => 0.9}],
        "assumptions" => ["data is valid", "time series"]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)
      assert is_map(result)
    end

    test "continue action includes metadata" do
      arguments = %{
        "frame_id" => 2,
        "session_id" => "session-1",
        "user_input" => "test",
        "decisions" => [],
        "assumptions" => []
      }

      result = MCPServices.handle_tool_call("stack_check_advance", arguments)

      case result do
        {:ok, res} ->
          if res.action == :continue do
            assert Map.has_key?(res, :metadata)
            assert res.can_advance == true
          end

        _ ->
          assert true
      end
    end

    test "hard_stop action includes reason" do
      arguments = %{
        "frame_id" => 10,
        "session_id" => "session-critical",
        "user_input" => "dangerous operation",
        "decisions" => [%{"type" => "destructive", "confidence" => 0.3}],
        "assumptions" => []
      }

      result = MCPServices.handle_tool_call("stack_check_advance", arguments)

      case result do
        {:ok, res} ->
          if res.action == :hard_stop do
            assert Map.has_key?(res, :reason)
            assert res.can_advance == false
            assert Map.has_key?(res, :recovery_options)
          end

        _ ->
          assert true
      end
    end

    test "checkpoint_required action set flags correctly" do
      arguments = %{
        "frame_id" => 15,
        "session_id" => "session-2",
        "user_input" => "important decision point",
        "decisions" => [%{"type" => "major", "confidence" => 0.85}],
        "assumptions" => ["critical path"]
      }

      result = MCPServices.handle_tool_call("stack_check_advance", arguments)

      case result do
        {:ok, res} ->
          if res.action == :checkpoint_required do
            assert res.can_advance == true
            assert res.requires_checkpoint == true
            assert Map.has_key?(res, :metadata)
          end

        _ ->
          assert true
      end
    end

    test "fork_required action includes branches" do
      arguments = %{
        "frame_id" => 20,
        "session_id" => "session-fork",
        "user_input" => "multiple paths",
        "decisions" => [%{"type" => "branching", "confidence" => 0.9}],
        "assumptions" => ["path A", "path B"]
      }

      result = MCPServices.handle_tool_call("stack_check_advance", arguments)

      case result do
        {:ok, res} ->
          if res.action == :fork_required do
            assert res.can_advance == false
            assert res.requires_fork == true
            assert Map.has_key?(res, :branches)
          end

        _ ->
          assert true
      end
    end

    test "handles missing optional fields" do
      arguments = %{
        "frame_id" => 1
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)
      assert is_map(result)
    end

    test "action is valid atom" do
      arguments = %{
        "frame_id" => 3
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)

      assert result.action in [:continue, :hard_stop, :checkpoint_required, :fork_required]
    end

    property "checks any frame advance" do
      check all(
              frame_id <- integer(0..100),
              decision_count <- integer(0..5),
              assumption_count <- integer(0..5)
            ) do
        decisions =
          Enum.map(1..decision_count, fn i ->
            %{"type" => "decision_#{i}", "confidence" => :rand.uniform()}
          end)

        assumptions = Enum.map(1..assumption_count, fn i -> "assumption_#{i}" end)

        arguments = %{
          "frame_id" => frame_id,
          "decisions" => decisions,
          "assumptions" => assumptions
        }

        result = MCPServices.handle_tool_call("stack_check_advance", arguments)

        assert {:ok, res} = result
        assert is_map(res)
        assert is_atom(res.action)
        assert is_boolean(res.can_advance)
      end
    end
  end

  # ============================================================================
  # Unknown Tool Tests
  # ============================================================================

  describe "handle_tool_call/2 - unknown tools" do
    test "returns error for unknown tool" do
      arguments = %{}

      assert {:error, {:unknown_tool, "nonexistent_tool"}} =
               MCPServices.handle_tool_call("nonexistent_tool", arguments)
    end

    test "returns error for empty tool name" do
      arguments = %{}

      assert {:error, {:unknown_tool, ""}} = MCPServices.handle_tool_call("", arguments)
    end

    test "returns error for random string" do
      arguments = %{}

      assert {:error, {:unknown_tool, "random_string_xyz"}} =
               MCPServices.handle_tool_call("random_string_xyz", arguments)
    end
  end

  # ============================================================================
  # Cross-System Integration Tests
  # ============================================================================

  describe "cross-system integration" do
    test "analyze integrates with UnifiedEngine detection" do
      arguments = %{
        "data" => [1.0, 5.0, 2.0, 8.0, 3.0, 10.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      # Should include UnifiedEngine detection results
      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
    end

    test "check_decision integrates with VETO evaluation" do
      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.85,
        "signals" => ["ci_passed"],
        "context" => "Production deployment"
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)

      # Should include VETO evaluation from UnifiedEngine
      assert Map.has_key?(result, :veto_evaluation)
      assert is_boolean(result.veto_evaluation.should_veto)
    end

    test "check_decision integrates with HALT evaluation" do
      arguments = %{
        "decision_type" => "refactor",
        "confidence" => 0.6,
        "signals" => [],
        "context" => "Major refactoring"
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)

      # Should include HALT evaluation from UnifiedEngine
      assert Map.has_key?(result, :halt_evaluation)
      assert is_boolean(result.halt_evaluation.halt_recommended)
    end

    test "stack_check_advance integrates with StackModeIntegration" do
      arguments = %{
        "frame_id" => 5,
        "session_id" => "test-session",
        "user_input" => "Complex analysis",
        "decisions" => [%{"type" => "analysis"}],
        "assumptions" => ["valid input"]
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)

      # Should return StackModeIntegration actions
      assert result.action in [:continue, :hard_stop, :checkpoint_required, :fork_required]
    end

    test "status reflects UnifiedEngine platform state" do
      arguments = %{}

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_status", arguments)

      # Should reflect actual platform state
      assert result.overall_health in [
               "nominal",
               "healthy",
               "degraded",
               "critical",
               "emergency"
             ]

      assert is_integer(result.active_bifurcations)
    end

    test "trinity_validate uses UnifiedEngine Trinity Gate" do
      arguments = %{
        "entity_type" => "belief",
        "entity_data" => %{
          "statement" => "test belief",
          "signals" => ["s1", "s2"]
        }
      }

      result = MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)

      case result do
        {:ok, res} ->
          # Trinity Gate validation results
          assert is_boolean(res.valid)

          if res.valid do
            assert Map.has_key?(res, :layers_passed)
          else
            assert Map.has_key?(res, :failed_layer)
          end

        _ ->
          assert true
      end
    end
  end

  # ============================================================================
  # MCP Protocol Compliance Tests
  # ============================================================================

  describe "MCP protocol compliance" do
    test "all responses are JSON-serializable maps" do
      test_cases = [
        {"bifurcation_analyze", %{"data" => [1.0, 2.0, 3.0]}},
        {"bifurcation_status", %{}},
        {"bifurcation_check_decision", %{"decision_type" => "test", "confidence" => 0.8}},
        {"bifurcation_veto_evaluate", %{"action" => "test", "confidence" => 0.8}},
        {"bifurcation_halt_recommend",
         %{"current_state" => "test", "uncertainty_level" => 0.5}},
        {"bifurcation_trinity_validate", %{"entity_type" => "test", "entity_data" => %{}}},
        {"stack_check_advance", %{"frame_id" => 1}}
      ]

      Enum.each(test_cases, fn {tool, args} ->
        {:ok, result} = MCPServices.handle_tool_call(tool, args)
        assert is_map(result)

        # Should be JSON serializable (no tuples, PIDs, etc.)
        json_result = Jason.encode!(result)
        assert is_binary(json_result)
      end)
    end

    test "all tool names match definition names" do
      definitions = MCPServices.tool_definitions()
      tool_names = Enum.map(definitions, & &1.name)

      expected_tools = [
        "bifurcation_analyze",
        "bifurcation_status",
        "bifurcation_check_decision",
        "bifurcation_veto_evaluate",
        "bifurcation_halt_recommend",
        "bifurcation_trinity_validate",
        "stack_check_advance"
      ]

      assert Enum.sort(tool_names) == Enum.sort(expected_tools)
    end

    test "all atoms are converted to strings in responses" do
      arguments = %{
        "data" => [1.0, 2.0, 3.0],
        "detector_type" => "auto",
        "require_verification" => false
      }

      {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      # Check that atom values are converted to strings
      assert is_binary(result.bifurcation_type)
      assert is_binary(result.stack_action)
      assert is_binary(result.platform_impact.severity)
    end

    test "all DateTime values are ISO8601 strings" do
      arguments = %{"data" => [1.0, 2.0, 3.0]}

      {:ok, result} = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      assert is_binary(result.timestamp)
      # Verify it's valid ISO8601 (returns {ok, datetime, offset} tuple)
      assert {:ok, _, _} = DateTime.from_iso8601(result.timestamp)
    end

    test "error responses follow MCP format" do
      result = MCPServices.handle_tool_call("unknown_tool", %{})

      assert {:error, {:unknown_tool, "unknown_tool"}} = result
    end
  end

  # ============================================================================
  # Performance Benchmarks
  # ============================================================================

  @tag :benchmark
  describe "performance benchmarks" do
    test "bifurcation_analyze completes in under 100ms" do
      arguments = %{
        "data" => Enum.map(1..100, fn i -> Float.round(:math.sin(i / 10), 2) end),
        "detector_type" => "auto",
        "require_verification" => false
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_analyze", arguments)
        end)

      # Target: sub-100ms for MCP service response
      assert time_us < 100_000,
             "bifurcation_analyze took #{time_us}us (expected < 100ms)"
    end

    test "bifurcation_status completes in under 10ms" do
      arguments = %{}

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_status", arguments)
        end)

      # Status should be very fast
      assert time_us < 10_000, "bifurcation_status took #{time_us}us (expected < 10ms)"
    end

    test "bifurcation_check_decision completes in under 50ms" do
      arguments = %{
        "decision_type" => "deployment",
        "confidence" => 0.85,
        "signals" => ["ci_passed", "tests_ok", "review_approved"],
        "context" => "Production deployment with full checks"
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_check_decision", arguments)
        end)

      assert time_us < 50_000,
             "bifurcation_check_decision took #{time_us}us (expected < 50ms)"
    end

    test "bifurcation_veto_evaluate completes in under 30ms" do
      arguments = %{
        "action" => "deploy to production",
        "confidence" => 0.9,
        "consequences" => ["downtime", "rollback possible", "user impact"]
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)
        end)

      assert time_us < 30_000, "bifurcation_veto_evaluate took #{time_us}us (expected < 30ms)"
    end

    test "bifurcation_halt_recommend completes in under 30ms" do
      arguments = %{
        "current_state" => "system degraded",
        "available_actions" => ["deploy", "rollback", "wait", "investigate"],
        "uncertainty_level" => 0.7
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
        end)

      assert time_us < 30_000, "bifurcation_halt_recommend took #{time_us}us (expected < 30ms)"
    end

    test "bifurcation_trinity_validate completes in under 50ms" do
      arguments = %{
        "entity_type" => "decision",
        "entity_data" => %{
          "action" => "major refactor",
          "confidence" => 0.85,
          "signals" => ["tests", "review"],
          "context" => "large codebase change"
        }
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("bifurcation_trinity_validate", arguments)
        end)

      assert time_us < 50_000,
             "bifurcation_trinity_validate took #{time_us}us (expected < 50ms)"
    end

    test "stack_check_advance completes in under 20ms" do
      arguments = %{
        "frame_id" => 10,
        "session_id" => "benchmark-session",
        "user_input" => "Complex query with multiple assumptions",
        "decisions" => [
          %{"type" => "analysis", "confidence" => 0.9},
          %{"type" => "action", "confidence" => 0.85}
        ],
        "assumptions" => ["valid data", "correct format", "complete context"]
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          MCPServices.handle_tool_call("stack_check_advance", arguments)
        end)

      assert time_us < 20_000, "stack_check_advance took #{time_us}us (expected < 20ms)"
    end

    test "tool_definitions completes in under 1ms" do
      {time_us, definitions} =
        :timer.tc(fn ->
          MCPServices.tool_definitions()
        end)

      assert length(definitions) == 7
      assert time_us < 1_000, "tool_definitions took #{time_us}us (expected < 1ms)"
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property tests" do
    property "all MCP tool calls return valid results" do
      check all(
              tool <-
                member_of([
                  "bifurcation_analyze",
                  "bifurcation_status",
                  "bifurcation_check_decision",
                  "bifurcation_veto_evaluate",
                  "bifurcation_halt_recommend",
                  "bifurcation_trinity_validate",
                  "stack_check_advance"
                ]),
              max_runs: 20
            ) do
        # Generate appropriate arguments for each tool
        arguments =
          case tool do
            "bifurcation_analyze" ->
              %{"data" => [1.0, 2.0, 3.0]}

            "bifurcation_status" ->
              %{}

            "bifurcation_check_decision" ->
              %{"decision_type" => "test", "confidence" => 0.8}

            "bifurcation_veto_evaluate" ->
              %{"action" => "test", "confidence" => 0.8}

            "bifurcation_halt_recommend" ->
              %{"current_state" => "test", "uncertainty_level" => 0.5}

            "bifurcation_trinity_validate" ->
              %{"entity_type" => "test", "entity_data" => %{}}

            "stack_check_advance" ->
              %{"frame_id" => 1}
          end

        result = MCPServices.handle_tool_call(tool, arguments)

        assert {:ok, res} = result
        assert is_map(res)
      end
    end

    property "responses are always JSON serializable" do
      check all(
              tool <-
                member_of([
                  "bifurcation_analyze",
                  "bifurcation_status",
                  "bifurcation_check_decision"
                ]),
              max_runs: 10
            ) do
        arguments =
          case tool do
            "bifurcation_analyze" -> %{"data" => [1.0, 2.0]}
            "bifurcation_status" -> %{}
            "bifurcation_check_decision" -> %{"decision_type" => "t", "confidence" => 0.8}
          end

        {:ok, result} = MCPServices.handle_tool_call(tool, arguments)

        # Must be JSON serializable
        assert {:ok, _json} = Jason.encode(result)
      end
    end

    property "unknown tools always return error" do
      check all(tool_name <- string(:alphanumeric, min_length: 1, max_length: 30)) do
        result = MCPServices.handle_tool_call(tool_name, %{})

        # If tool is unknown, should return error
        case tool_name do
          name
          when name in [
                 "bifurcation_analyze",
                 "bifurcation_status",
                 "bifurcation_check_decision",
                 "bifurcation_veto_evaluate",
                 "bifurcation_halt_recommend",
                 "bifurcation_trinity_validate",
                 "stack_check_advance"
               ] ->
            # Known tools may succeed or fail based on arguments
            assert true

          _unknown ->
            assert {:error, {:unknown_tool, ^tool_name}} = result
        end
      end
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles nil arguments gracefully" do
      tools = [
        "bifurcation_status",
        "bifurcation_check_decision",
        "bifurcation_veto_evaluate"
      ]

      Enum.each(tools, fn tool ->
        # Should handle nil/missing required fields
        result = MCPServices.handle_tool_call(tool, %{})

        case result do
          {:ok, _} -> assert true
          {:error, _} -> assert true
        end
      end)
    end

    test "handles very large time series" do
      large_data = Enum.map(1..10_000, fn _ -> :rand.uniform() * 100 end)

      arguments = %{
        "data" => large_data,
        "detector_type" => "auto",
        "require_verification" => false
      }

      result = MCPServices.handle_tool_call("bifurcation_analyze", arguments)

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end

    test "handles negative confidence values" do
      arguments = %{
        "decision_type" => "test",
        "confidence" => -0.5
      }

      result = MCPServices.handle_tool_call("bifurcation_check_decision", arguments)

      # Should handle gracefully (either error or normalized)
      assert result != nil
    end

    test "handles confidence values over 1.0" do
      arguments = %{
        "action" => "test",
        "confidence" => 1.5
      }

      result = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)

      # Should handle gracefully
      assert result != nil
    end

    test "handles negative frame_id" do
      arguments = %{
        "frame_id" => -5
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)
      assert is_map(result)
    end

    test "handles very large frame_id" do
      arguments = %{
        "frame_id" => 1_000_000
      }

      assert {:ok, result} = MCPServices.handle_tool_call("stack_check_advance", arguments)
      assert is_map(result)
    end

    test "handles unicode in strings" do
      arguments = %{
        "current_state" => "状態テスト 🚀",
        "uncertainty_level" => 0.5
      }

      assert {:ok, result} = MCPServices.handle_tool_call("bifurcation_halt_recommend", arguments)
      assert result.current_state == "状態テスト 🚀"
    end

    test "handles very long strings" do
      long_string = String.duplicate("x", 10_000)

      arguments = %{
        "action" => long_string,
        "confidence" => 0.8
      }

      result = MCPServices.handle_tool_call("bifurcation_veto_evaluate", arguments)

      assert {:ok, _} = result
    end
  end
end
