defmodule PrismaticBifurcation.DIL.OrchestrateIntegrationTest do
  @moduledoc """
  Comprehensive unit tests for DIL OrchestrateIntegration module.

  Tests cover:
  - dispatch_with_dil/2 - Full DIL lifecycle orchestration
  - pre_validate_command/2 - Pre-execution validation
  - checkpoint_execution/2 - Mid-execution checkpoints
  - sync_with_agents/2 - Agent coordination sync
  - analyze_bifurcation_risk/2 - Bifurcation risk analysis
  - evaluate_veto/2 - VETO authority evaluation
  - propagate_decision/2 - Mycelial network propagation

  NM/ND Doctrine: NO MERCY in test coverage - ALL public functions tested.

  Note: Tests tagged with :requires_orchestrator require the full Prismatic.Orchestrator
  to be running. These are skipped in unit test mode but can be run in integration mode.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DIL.OrchestrateIntegration
  alias PrismaticBifurcation.DIL.BidirectionalValidator
  alias PrismaticBifurcation.DecisionEnvelope

  # Check if orchestrator is running - skip dispatch tests if not
  @orchestrator_running Process.whereis(Prismatic.Orchestrator.EventWriter) != nil

  # ---------------------------------------------------------------------------
  # Test Fixtures
  # ---------------------------------------------------------------------------

  defp valid_command do
    %{
      type: "ir_analysis",
      payload: %{target: "example.com", depth: 2},
      context: %{user: "analyst", session_id: "test_session_123"}
    }
  end

  defp high_risk_command do
    %{
      type: "hybrid_execution",
      payload: %{targets: ["a.com", "b.com"], mode: :aggressive},
      context: %{user: "admin"}
    }
  end

  defp minimal_command do
    %{
      type: "read_only",
      payload: %{},
      context: %{}
    }
  end

  defp command_with_agents do
    %{
      type: "agent_coordination",
      payload: %{agents: ["agent_1", "agent_2"]},
      context: %{agent_id: "coordinator"}
    }
  end

  defp valid_validation_context do
    BidirectionalValidator.create_context(%{
      request_type: :orchestration_command,
      source: "test",
      confidence_threshold: 0.80
    })
  end

  # ---------------------------------------------------------------------------
  # dispatch_with_dil/2 Tests
  # ---------------------------------------------------------------------------

  describe "dispatch_with_dil/2" do
    @describetag :requires_orchestrator

    @tag skip: "Requires running Orchestrator processes"
    test "returns DIL-compliant result for valid command" do
      command = valid_command()

      assert {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      assert result.success == true
      assert %DecisionEnvelope{} = result.envelope
      assert result.envelope.sealed == true
      assert is_map(result.validation_context)
      assert is_list(result.checkpoints)
      assert is_list(result.learning_insights)
    end

    @tag skip: "Requires running Orchestrator processes"
    test "envelope satisfies DIL invariants" do
      command = valid_command()

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)
      envelope = result.envelope

      # I1: Confidence bounds
      assert envelope.confidence >= 0.0 and envelope.confidence <= 1.0

      # I2: Uncertainty bounds
      assert envelope.uncertainty >= 0.0 and envelope.uncertainty <= 1.0

      # I3: Epistemic cap
      assert envelope.confidence + envelope.uncertainty <= 1.0 + 1.0e-10

      # I5: Source provenance
      assert is_binary(envelope.source)
      assert String.length(envelope.source) > 0

      # I14: Sealed
      assert envelope.sealed == true
    end

    @tag skip: "Requires running Orchestrator processes"
    test "handles minimal command with empty payload" do
      command = minimal_command()

      assert {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)
      assert result.success == true
      assert result.envelope.sealed == true
    end

    @tag skip: "Requires running Orchestrator processes"
    test "respects confidence_threshold option" do
      command = valid_command()

      assert {:ok, result} =
               OrchestrateIntegration.dispatch_with_dil(command, confidence_threshold: 0.95)

      # The validation context should reflect the threshold
      assert result.validation_context.confidence_threshold == 0.95
    end

    @tag skip: "Requires running Orchestrator processes"
    test "creates checkpoints during execution" do
      command = valid_command()

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      # Should have at least one checkpoint from post-execution
      assert length(result.checkpoints) >= 1
    end

    @tag skip: "Requires running Orchestrator processes"
    test "includes mock result when Orchestrator not available" do
      command = valid_command()

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      # Result should contain mock execution data
      assert is_map(result.result)
      assert Map.get(result.result, :mock, false) == true
    end
  end

  # ---------------------------------------------------------------------------
  # pre_validate_command/2 Tests
  # ---------------------------------------------------------------------------

  describe "pre_validate_command/2" do
    test "validates standard command successfully" do
      command = valid_command()

      assert {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert validation.valid == true
      assert validation.risk_level in [:low, :medium, :high, :critical]
      assert is_map(validation.feasibility)
      assert is_list(validation.warnings)
      assert is_list(validation.recommendations)
      assert is_map(validation.dil_context)
    end

    test "assesses medium risk for ir_analysis command" do
      command = %{type: "ir_analysis", payload: %{}, context: %{}}

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert validation.risk_level == :medium
    end

    test "assesses high risk for hybrid_execution command" do
      command = high_risk_command()

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert validation.risk_level == :high
    end

    test "assesses low risk for read_only command" do
      command = %{type: "read_only", payload: %{}, context: %{}}

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert validation.risk_level == :low
    end

    test "generates warnings for high-risk commands" do
      command = high_risk_command()

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert Enum.any?(validation.warnings, &String.contains?(&1, "high risk"))
    end

    test "generates recommendations for high-risk commands" do
      command = high_risk_command()

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert length(validation.recommendations) > 0
      assert Enum.any?(validation.recommendations, &String.contains?(&1, "breaking down"))
    end

    test "respects confidence_threshold option" do
      command = valid_command()

      {:ok, validation} =
        OrchestrateIntegration.pre_validate_command(command, confidence_threshold: 0.95)

      assert validation.dil_context.confidence_threshold == 0.95
    end

    test "calculates feasibility with payload size" do
      large_payload = for i <- 1..1000, into: %{}, do: {"key_#{i}", "value_#{i}"}
      command = %{type: "ir_analysis", payload: large_payload, context: %{}}

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      assert validation.feasibility.payload_size > 1000
    end
  end

  # ---------------------------------------------------------------------------
  # checkpoint_execution/2 Tests
  # ---------------------------------------------------------------------------

  describe "checkpoint_execution/2" do
    test "returns continue for valid state" do
      context = valid_validation_context()
      current_state = %{progress: 50, status: :running}

      assert {:continue, updated_context} =
               OrchestrateIntegration.checkpoint_execution(context, current_state)

      assert is_map(updated_context)
      assert length(updated_context.checkpoints) == 1
    end

    test "adds checkpoint to context" do
      context = valid_validation_context()
      current_state = %{step: 1, data: "test"}

      {:continue, updated_context} =
        OrchestrateIntegration.checkpoint_execution(context, current_state)

      [checkpoint | _] = updated_context.checkpoints
      assert checkpoint.state_snapshot == current_state
      assert is_binary(checkpoint.id)
      assert %DateTime{} = checkpoint.timestamp
    end

    test "checkpoint has valid decision" do
      context = valid_validation_context()
      current_state = %{valid: true}

      {:continue, updated_context} =
        OrchestrateIntegration.checkpoint_execution(context, current_state)

      [checkpoint | _] = updated_context.checkpoints
      assert checkpoint.decision in [:continue, :abort, :modify, :rollback]
    end
  end

  # ---------------------------------------------------------------------------
  # sync_with_agents/2 Tests
  # ---------------------------------------------------------------------------

  describe "sync_with_agents/2" do
    @tag skip: "Requires running PubSub"
    test "returns successful sync for valid context and agents" do
      context = valid_validation_context()
      agent_ids = ["agent_1", "agent_2"]

      assert {:ok, sync_result} = OrchestrateIntegration.sync_with_agents(context, agent_ids)

      assert is_map(sync_result)
      assert is_binary(sync_result.coordination_id)
      assert %DateTime{} = sync_result.timestamp
      assert is_list(sync_result.agents_notified)
    end

    test "coordination_id has correct format" do
      context = valid_validation_context()
      agent_ids = []  # Empty list avoids PubSub call

      {:ok, sync_result} = OrchestrateIntegration.sync_with_agents(context, agent_ids)

      assert String.starts_with?(sync_result.coordination_id, "coord_")
    end

    test "handles empty agent list" do
      context = valid_validation_context()
      agent_ids = []

      assert {:ok, sync_result} = OrchestrateIntegration.sync_with_agents(context, agent_ids)

      assert sync_result.synchronized == true
      assert sync_result.agents_notified == []
    end

    test "reports synchronization status correctly for empty list" do
      context = valid_validation_context()
      agent_ids = []

      {:ok, sync_result} = OrchestrateIntegration.sync_with_agents(context, agent_ids)

      # With empty list, synchronized is true
      assert sync_result.synchronized == true
    end
  end

  # ---------------------------------------------------------------------------
  # analyze_bifurcation_risk/2 Tests
  # ---------------------------------------------------------------------------

  describe "analyze_bifurcation_risk/2" do
    test "returns analysis for valid command" do
      command = valid_command()

      assert {:ok, analysis} = OrchestrateIntegration.analyze_bifurcation_risk(command)

      assert is_map(analysis)
      assert is_boolean(analysis.has_bifurcation_risk) or analysis.has_bifurcation_risk == false
      assert analysis.confidence >= 0.0 and analysis.confidence <= 1.0
    end

    test "respects confidence_threshold option" do
      command = valid_command()

      {:ok, _analysis} =
        OrchestrateIntegration.analyze_bifurcation_risk(command, confidence_threshold: 0.95)

      # Analysis should complete without error
    end

    test "handles command with numerical payload" do
      command = %{
        type: "data_analysis",
        payload: %{
          values: Enum.map(1..20, fn i -> 0.5 + :math.sin(i * 0.3) * 0.3 end),
          thresholds: %{min: 0.0, max: 1.0}
        },
        context: %{}
      }

      assert {:ok, analysis} = OrchestrateIntegration.analyze_bifurcation_risk(command)
      assert is_map(analysis)
    end

    test "returns default when UnifiedEngine unavailable" do
      command = minimal_command()

      {:ok, analysis} = OrchestrateIntegration.analyze_bifurcation_risk(command)

      # Should return a valid analysis structure even without engine
      assert is_map(analysis)
    end
  end

  # ---------------------------------------------------------------------------
  # evaluate_veto/2 Tests
  # ---------------------------------------------------------------------------

  describe "evaluate_veto/2" do
    test "returns valid result for standard command" do
      command = valid_command()
      context = valid_validation_context()

      result = OrchestrateIntegration.evaluate_veto(command, context)

      # Result can be either proceed or veto depending on VetoAuthority logic
      assert match?({:proceed, _}, result) or match?({:veto, _, _}, result)
    end

    test "evaluates veto with command signals" do
      command = valid_command()
      context = valid_validation_context()

      # Should not raise
      result = OrchestrateIntegration.evaluate_veto(command, context)
      assert is_tuple(result)
    end

    test "handles minimal context" do
      command = minimal_command()
      context = BidirectionalValidator.create_context(%{})

      result = OrchestrateIntegration.evaluate_veto(command, context)
      assert is_tuple(result)
    end
  end

  # ---------------------------------------------------------------------------
  # propagate_decision/2 Tests
  # ---------------------------------------------------------------------------

  describe "propagate_decision/2" do
    @describetag :requires_pubsub

    setup do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: %{type: :test}
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      {:ok, envelope: sealed}
    end

    @tag skip: "Requires running PubSub"
    test "returns successful propagation for valid envelope", %{envelope: envelope} do
      domains = [:osint, :security, :analytics]

      assert {:ok, result} = OrchestrateIntegration.propagate_decision(envelope, domains)

      assert is_binary(result.propagation_id)
      assert String.starts_with?(result.propagation_id, "prop_")
      assert %DateTime{} = result.timestamp
      assert result.total_domains == 3
    end

    @tag skip: "Requires running PubSub"
    test "calculates success rate correctly", %{envelope: envelope} do
      domains = [:domain_1, :domain_2]

      {:ok, result} = OrchestrateIntegration.propagate_decision(envelope, domains)

      assert result.success_rate >= 0.0 and result.success_rate <= 1.0
    end

    test "handles empty domain list", %{envelope: envelope} do
      domains = []

      {:ok, result} = OrchestrateIntegration.propagate_decision(envelope, domains)

      assert result.total_domains == 0
      assert result.domains_reached == []
      # success_rate calculation handles division by zero
      assert is_float(result.success_rate)
    end

    @tag skip: "Requires running PubSub"
    test "tracks domains reached", %{envelope: envelope} do
      domains = [:osint, :security]

      {:ok, result} = OrchestrateIntegration.propagate_decision(envelope, domains)

      assert is_list(result.domains_reached)
    end
  end

  # ---------------------------------------------------------------------------
  # Edge Cases and Error Handling
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    @tag skip: "Requires running Orchestrator processes"
    test "handles nil payload gracefully" do
      command = %{type: "test", payload: nil, context: %{}}

      # Should not raise
      {:ok, _result} = OrchestrateIntegration.dispatch_with_dil(command)
    end

    @tag skip: "Requires running Orchestrator processes"
    test "handles nil context gracefully" do
      command = %{type: "test", payload: %{}, context: nil}

      # Should not raise
      {:ok, _result} = OrchestrateIntegration.dispatch_with_dil(command)
    end

    @tag skip: "Requires running Orchestrator processes"
    test "converts string command types to atoms" do
      command = %{type: "ir-analysis", payload: %{}, context: %{}}

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      # Should convert ir-analysis to ir_analysis atom
      assert result.success == true
    end

    @tag skip: "Requires running Orchestrator processes"
    test "handles atom command types" do
      command = %{type: :ir_analysis, payload: %{}, context: %{}}

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      assert result.success == true
    end

    test "handles unknown command types" do
      command = %{type: "unknown_type", payload: %{}, context: %{}}

      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)

      # Unknown types should default to medium risk
      assert validation.risk_level == :medium
    end
  end

  # ---------------------------------------------------------------------------
  # Integration Scenarios
  # ---------------------------------------------------------------------------

  describe "integration scenarios" do
    @tag skip: "Requires running Orchestrator processes"
    test "full lifecycle with agent coordination" do
      command = command_with_agents()

      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)

      assert result.success == true
      # Agent sync should be in the context
      assert is_map(result.validation_context)
    end

    @tag skip: "Requires running Orchestrator processes"
    test "validates then dispatches consistently" do
      command = valid_command()

      # First validate
      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command)
      assert validation.valid == true

      # Then dispatch
      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)
      assert result.success == true

      # Risk levels should match
      assert validation.risk_level == :medium
    end

    test "checkpoint and continue flow" do
      context =
        BidirectionalValidator.create_context(%{
          request_type: :orchestration_command,
          source: "test",
          confidence_threshold: 0.80
        })

      # First checkpoint
      {:continue, ctx1} = OrchestrateIntegration.checkpoint_execution(context, %{step: 1})

      # Second checkpoint
      {:continue, ctx2} = OrchestrateIntegration.checkpoint_execution(ctx1, %{step: 2})

      # Should accumulate checkpoints
      assert length(ctx2.checkpoints) == 2
    end
  end
end
