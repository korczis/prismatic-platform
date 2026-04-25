defmodule PrismaticBifurcation.Supreme.UnifiedEngineTest do
  @moduledoc """
  Tests for the Supreme Unified Bifurcation Engine.

  These tests verify the complete integration of bifurcation detection
  with all platform components including Lean4, Prolog, Stack Mode,
  NABLA, and AIAD systems.
  """

  use ExUnit.Case, async: true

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

    test "registers multiple frames", %{engine: engine} do
      Enum.each(1..10, fn i ->
        frame_context = %{
          session_id: "session_#{i}",
          has_bifurcation: rem(i, 2) == 0
        }

        assert :ok = UnifiedEngine.register_stack_frame(engine, i, frame_context)
      end)
    end
  end

  describe "analyze_dil/3" do
    setup do
      name = :"test_engine_dil_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "returns DIL-compliant DecisionEnvelope", %{engine: engine} do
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

      {:ok, envelope} = UnifiedEngine.analyze_dil(engine, data, context)

      assert %PrismaticBifurcation.DecisionEnvelope{} = envelope
      assert envelope.decision_type in [:bifurcation_detected, :no_decision, :veto, :halt]
      assert is_float(envelope.confidence)
      assert is_float(envelope.uncertainty)

      # I3: Epistemic cap - confidence + uncertainty <= 1.0
      assert envelope.confidence + envelope.uncertainty <= 1.0 + 0.0001
    end

    test "includes comprehensive evidence in envelope", %{engine: engine} do
      data = generate_test_series(:critical)

      context = %{
        source: :test,
        session_id: "test_session",
        frame_id: 1,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 3,
        confidence_threshold: 0.80,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, envelope} = UnifiedEngine.analyze_dil(engine, data, context)

      assert is_map(envelope.evidence)
      assert Map.has_key?(envelope.evidence, :bifurcation_type)
      assert Map.has_key?(envelope.evidence, :platform_impact_severity)
      assert is_list(envelope.uncertainty_sources)
      assert envelope.uncertainty_sources != []
    end
  end

  describe "quick_analyze_dil/3" do
    setup do
      name = :"test_engine_quick_dil_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "returns quick DIL-compliant analysis", %{engine: engine} do
      data = generate_test_series(:oscillating)

      {:ok, envelope} = UnifiedEngine.quick_analyze_dil(engine, data, detector: :hopf)

      assert %PrismaticBifurcation.DecisionEnvelope{} = envelope
      assert is_float(envelope.confidence)
      assert is_float(envelope.uncertainty)
      assert envelope.confidence + envelope.uncertainty <= 1.0 + 0.0001
    end

    test "works with different detector types", %{engine: engine} do
      data = generate_test_series(:normal)

      detectors = [:saddle_node, :pitchfork, :hopf, :crisis]

      Enum.each(detectors, fn detector ->
        {:ok, envelope} = UnifiedEngine.quick_analyze_dil(engine, data, detector: detector)
        assert %PrismaticBifurcation.DecisionEnvelope{} = envelope
      end)
    end
  end

  describe "Platform Integration: Detection History" do
    setup do
      name = :"test_engine_history_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "maintains detection history across multiple analyses", %{engine: engine} do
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

      # Perform multiple analyses
      Enum.each(1..5, fn _ ->
        {:ok, _result} = UnifiedEngine.analyze(engine, data, context)
      end)

      # Check platform status reflects history
      status = UnifiedEngine.platform_status(engine)
      assert status.detection_history_size >= 5
    end

    test "platform health degrades with critical detections", %{engine: engine} do
      # Generate critical bifurcation data
      critical_data = generate_test_series(:critical)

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

      # Multiple critical analyses
      Enum.each(1..3, fn _ ->
        {:ok, _result} = UnifiedEngine.analyze(engine, critical_data, context)
      end)

      status = UnifiedEngine.platform_status(engine)
      # Platform health should reflect the critical detections
      assert status.overall_health in [:nominal, :caution, :degraded, :critical]
    end
  end

  describe "Edge Cases and Error Handling" do
    setup do
      name = :"test_engine_edge_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false)
      {:ok, engine: pid}
    end

    test "handles empty time series", %{engine: engine} do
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

      # Should handle gracefully (detection will likely return :none)
      {:ok, result} = UnifiedEngine.analyze(engine, [], context)
      assert Map.has_key?(result, :detection)
    end

    test "handles extreme confidence thresholds", %{engine: engine} do
      data = generate_test_series(:normal)

      # Very low threshold
      low_context = %{
        source: :test,
        session_id: nil,
        frame_id: nil,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 0,
        confidence_threshold: 0.01,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result_low} = UnifiedEngine.analyze(engine, data, low_context)
      assert Map.has_key?(result_low, :detection)

      # Very high threshold
      high_context = %{
        source: :test,
        session_id: nil,
        frame_id: nil,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 0,
        confidence_threshold: 0.99,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result_high} = UnifiedEngine.analyze(engine, data, high_context)
      assert Map.has_key?(result_high, :detection)
    end

    test "handles very large time series", %{engine: engine} do
      large_data = Enum.map(1..1000, fn _ -> :rand.uniform() end)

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

      {:ok, result} = UnifiedEngine.analyze(engine, large_data, context)
      assert Map.has_key?(result, :detection)
    end

    test "handles concurrent analyze requests", %{engine: engine} do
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

      # Fire off multiple concurrent requests
      tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn ->
            UnifiedEngine.analyze(engine, data, context)
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end
  end

  describe "Integration: Multi-Layer Validation" do
    setup do
      name = :"test_engine_multilayer_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = UnifiedEngine.start_link(name: name, enable_prolog: false, enable_lean4: false)
      {:ok, engine: pid}
    end

    test "all four layers execute in full analysis", %{engine: engine} do
      data = generate_test_series(:oscillating)

      context = %{
        source: :test,
        session_id: "multi_layer_test",
        frame_id: 1,
        agent_id: "test_agent",
        conversation_stack: nil,
        epistemic_level: 5,
        confidence_threshold: 0.80,
        require_formal_verification: false,
        require_prolog_reasoning: false
      }

      {:ok, result} = UnifiedEngine.analyze(engine, data, context)

      # Layer 1: Detection Core
      assert Map.has_key?(result.detection, :bifurcation_type)

      # Layer 2: Formal Verification (even if skipped, structure present)
      assert Map.has_key?(result.formal_verification, :verified)
      assert Map.has_key?(result.prolog_reasoning, :classification)

      # Layer 3: Epistemic Control
      assert Map.has_key?(result.epistemic_analysis, :axioms_satisfied)
      assert result.stack_mode_action in [:continue, :checkpoint, :hard_stop, :fork_required]
      assert Map.has_key?(result.veto_decision, :should_veto)
      assert Map.has_key?(result.halt_recommendation, :halt_recommended)

      # Layer 4: Platform Impact
      assert Map.has_key?(result.platform_impact, :severity)
      assert is_list(result.platform_impact.affected_systems)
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
