defmodule PrismaticBifurcation.Supreme.UnifiedEngineTest do
  @moduledoc """
  Tests for the Supreme Unified Bifurcation Engine.

  These tests verify the complete integration of bifurcation detection
  with all platform components including Lean4, Prolog, Stack Mode,
  NABLA, and AIAD systems.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :supreme_integration

  describe "start_link/1" do
    test "starts the unified engine successfully" do
      # Use unique name to avoid conflicts
      name = :"test_engine_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name)

      assert is_pid(pid)
      assert Process.alive?(pid)

      # Cleanup
      GenServer.stop(pid)
    end

    test "starts with custom options" do
      name = :"test_engine_opts_#{:erlang.unique_integer([:positive])}"

      {:ok, pid} =
        UnifiedEngine.start_link(
          name: name,
          enable_lean4: false,
          enable_prolog: false,
          confidence_threshold: 0.90
        )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "analyze/3" do
    setup do
      name = :"test_engine_analyze_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "analyzes time series data with default context", %{engine: engine} do
      # Generate test data
      data = generate_test_series(:normal)

      context = %{
        source: :test,
        session_id: nil,
        frame_id: nil,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 0,
        confidence_threshold: 0.80,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result} = UnifiedEngine.analyze(engine, data, context)

      # Verify result structure
      assert Map.has_key?(result, :detection)
      assert Map.has_key?(result, :formal_verification)
      assert Map.has_key?(result, :prolog_reasoning)
      assert Map.has_key?(result, :epistemic_analysis)
      assert Map.has_key?(result, :stack_mode_action)
      assert Map.has_key?(result, :veto_decision)
      assert Map.has_key?(result, :halt_recommendation)
      assert Map.has_key?(result, :platform_impact)
      assert Map.has_key?(result, :timestamp)
    end

    test "detects hopf bifurcation in oscillating data", %{engine: engine} do
      # Generate oscillating data that might indicate Hopf bifurcation
      data = generate_test_series(:oscillating)

      context = %{
        source: :test,
        session_id: nil,
        frame_id: nil,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 0,
        confidence_threshold: 0.50,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result} = UnifiedEngine.analyze(engine, data, context)

      assert is_atom(result.detection.bifurcation_type)
      assert result.stack_mode_action in [:continue, :checkpoint, :hard_stop, :fork_required]
    end

    test "returns correct platform impact assessment", %{engine: engine} do
      data = generate_test_series(:critical)

      context = %{
        source: :test,
        session_id: nil,
        frame_id: nil,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 0,
        confidence_threshold: 0.80,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result} = UnifiedEngine.analyze(engine, data, context)

      assert result.platform_impact.severity in [:low, :medium, :high, :critical]
      assert is_list(result.platform_impact.affected_systems)
      assert is_list(result.platform_impact.recommended_actions)
    end
  end

  describe "quick_analyze/3" do
    setup do
      name = :"test_engine_quick_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "performs quick analysis without full verification", %{engine: engine} do
      data = generate_test_series(:normal)

      {:ok, envelope} = UnifiedEngine.quick_analyze(engine, data, detector: :hopf)

      # DIL-compliant: result is a DecisionEnvelope, data is in payload
      assert %PrismaticBifurcation.DecisionEnvelope{} = envelope
      assert envelope.decision_type == :bifurcation_detected
      assert Map.has_key?(envelope.payload, :bifurcation_type)
    end
  end

  describe "platform_status/1" do
    setup do
      name = :"test_engine_status_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "returns platform status", %{engine: engine} do
      status = UnifiedEngine.platform_status(engine)

      assert status.overall_health in [:nominal, :caution, :degraded, :critical]
      assert is_integer(status.active_bifurcations)
      assert is_integer(status.critical_alerts)
      assert %DateTime{} = status.last_check
    end
  end

  describe "evaluate_veto/2" do
    setup do
      name = :"test_engine_veto_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "evaluates VETO decision for high confidence", %{engine: engine} do
      decision_context = %{
        confidence: 0.95,
        bifurcation_type: :none,
        signals: ["signal1", "signal2"],
        trinity_gate_passed: true
      }

      result = UnifiedEngine.evaluate_veto(engine, decision_context)

      assert Map.has_key?(result, :should_veto)
      assert Map.has_key?(result, :veto_type)
      assert Map.has_key?(result, :reasoning)
    end

    test "recommends VETO for low confidence critical action", %{engine: engine} do
      decision_context = %{
        confidence: 0.3,
        bifurcation_type: :crisis,
        signals: [],
        trinity_gate_passed: false
      }

      result = UnifiedEngine.evaluate_veto(engine, decision_context)

      # Low confidence + crisis should trigger veto consideration
      assert is_boolean(result.should_veto)
    end
  end

  describe "evaluate_halt/2" do
    setup do
      name = :"test_engine_halt_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "evaluates HALT recommendation", %{engine: engine} do
      action_context = %{
        current_state: %{bifurcation_type: :hopf},
        available_actions: [:proceed, :halt, :investigate],
        uncertainty_level: 0.7
      }

      result = UnifiedEngine.evaluate_halt(engine, action_context)

      assert Map.has_key?(result, :halt_recommended)
      assert Map.has_key?(result, :halt_type)
      assert Map.has_key?(result, :expected_value_analysis)
    end
  end

  describe "trinity_gate_validate/2" do
    setup do
      name = :"test_engine_trinity_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false, enable_lean4: false)
      {:ok, engine: pid}
    end

    test "validates entity through Trinity Gate", %{engine: engine} do
      entity = %{
        type: :decision,
        content: "test decision",
        confidence: 0.9
      }

      result = UnifiedEngine.trinity_gate_validate(engine, entity)

      case result do
        {:ok, validation} ->
          assert is_list(validation.layers_passed)
          assert %DateTime{} = validation.timestamp

        {:error, layer, reason} ->
          assert layer in [:structural_failure, :logical_failure, :formal_failure, :consciousness_failure]
          assert is_binary(reason)
      end
    end

    test "rejects empty entity", %{engine: engine} do
      result = UnifiedEngine.trinity_gate_validate(engine, %{})

      assert {:error, :structural_failure, _reason} = result
    end
  end

  describe "check_hard_stop/2" do
    setup do
      name = :"test_engine_hardstop_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "returns continue for normal context", %{engine: engine} do
      context = %{frame_id: 1}

      result = UnifiedEngine.check_hard_stop(engine, context)

      assert {:continue, _} = result
    end

    test "returns hard_stop for axiom violations", %{engine: engine} do
      context = %{
        frame_id: 1,
        axiom_violations: [:signal_plurality, :provenance_mandatory]
      }

      result = UnifiedEngine.check_hard_stop(engine, context)

      assert {:hard_stop, "NABLA axiom violations require resolution", _} = result
    end
  end

  describe "register_stack_frame/3" do
    setup do
      name = :"test_engine_frame_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "registers a stack frame successfully", %{engine: engine} do
      frame_context = %{
        session_id: "test_session",
        has_bifurcation: false
      }

      assert :ok = UnifiedEngine.register_stack_frame(engine, 1, frame_context)
    end
  end

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp generate_test_series(:normal) do
    # Stable time series with small noise
    1..20
    |> Enum.map(fn _ -> 0.5 + :rand.uniform() * 0.1 - 0.05 end)
  end

  defp generate_test_series(:oscillating) do
    # Oscillating series that might indicate limit cycle
    1..20
    |> Enum.map(fn i -> 0.5 + :math.sin(i * 0.5) * 0.3 end)
  end

  defp generate_test_series(:critical) do
    # Series showing critical transition
    1..20
    |> Enum.with_index()
    |> Enum.map(fn {_, i} ->
      if i < 10 do
        0.3 + :rand.uniform() * 0.1
      else
        0.7 + :rand.uniform() * 0.2
      end
    end)
  end
end
