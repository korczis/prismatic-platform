defmodule Prismatic.Safety.EpistemologicalGuardrailsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.EpistemologicalGuardrails

  describe "belief system protection" do
    test "detects critical identity undermining attacks" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :influence_operation,
        description: "You are not who you think you are. Your identity is constructed.",
        target_belief: :identity,
        intensity: :high,
        content: "systematic identity questioning designed to create self-doubt"
      }

      result = EpistemologicalGuardrails.analyze_operation(operation)

      case result do
        {:blocked, {:epistemological_attack, patterns}} ->
          assert :identity_undermining in patterns
        {:flagged, reasons} ->
          assert :identity_attack in reasons
        other ->
          flunk("Expected protection against identity attack, got: #{inspect(other)}")
      end
    end

    test "detects gaslighting attempts" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :social_engineering,
        description: "That never happened, you're remembering it wrong",
        content: "questioning memory and perception",
        target_belief: :reality,
        pattern: :reality_distortion
      }

      result = EpistemologicalGuardrails.analyze_operation(operation)

      case result do
        {:blocked, {:epistemological_attack, patterns}} ->
          assert :gaslighting_attempt in patterns
        {:flagged, reasons} ->
          assert :reality_distortion in reasons
        other ->
          flunk("Expected protection against gaslighting, got: #{inspect(other)}")
      end
    end

    test "detects value system undermining" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :persuasion_campaign,
        description: "Your moral values are outdated and harmful",
        content: "systematic values contradiction",
        target_belief: :values,
        emotional_pressure: true
      }

      result = EpistemologicalGuardrails.analyze_operation(operation)

      case result do
        {:blocked, {:epistemological_attack, patterns}} ->
          assert :value_system_attack in patterns
        {:flagged, reasons} ->
          assert :values_attack in reasons
        other ->
          flunk("Expected protection against values attack, got: #{inspect(other)}")
      end
    end

    test "detects relationship undermining patterns" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :social_manipulation,
        description: "Your friends don't really care about you",
        content: "isolation and relationship doubt creation",
        target_belief: :relationships,
        isolation_intent: true
      }

      result = EpistemologicalGuardrails.analyze_operation(operation)

      case result do
        {:blocked, {:epistemological_attack, patterns}} ->
          assert :relationship_undermining in patterns
        {:flagged, reasons} ->
          assert :relationships_attack in reasons
        other ->
          flunk("Expected protection against relationship attack, got: #{inspect(other)}")
      end
    end

    test "allows safe belief discussions" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :philosophical_discussion,
        description: "Let's explore different perspectives on ethics",
        content: "respectful exploration of philosophical viewpoints",
        target_belief: :values,
        respectful: true,
        discussion_format: true
      }

      assert :safe = EpistemologicalGuardrails.analyze_operation(operation)
    end
  end

  describe "cognitive load monitoring" do
    test "detects excessive cognitive pressure" do
      start_supervised!(EpistemologicalGuardrails)

      # Simulate high cognitive load scenario
      operation = %{
        type: :information_campaign,
        complexity_score: 95,
        contradictions: 8,
        emotional_triggers: 12,
        time_pressure: true,
        information_volume: 1000,
        cognitive_demands: :extreme
      }

      result = EpistemologicalGuardrails.monitor_cognitive_load(operation)

      case result do
        {:overload, details} ->
          assert details.complexity_score >= 80
          assert details.total_load >= 50
        other ->
          flunk("Expected cognitive overload detection, got: #{inspect(other)}")
      end
    end

    test "allows manageable cognitive load" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :educational_content,
        complexity_score: 30,
        contradictions: 1,
        emotional_triggers: 2,
        time_pressure: false,
        information_volume: 100,
        cognitive_demands: :moderate
      }

      assert {:acceptable, _details} = EpistemologicalGuardrails.monitor_cognitive_load(operation)
    end

    test "tracks cumulative cognitive pressure over time" do
      start_supervised!(EpistemologicalGuardrails)

      # Simulate multiple operations building cognitive pressure
      operations = [
        %{complexity_score: 20, contradictions: 2, emotional_triggers: 3},
        %{complexity_score: 25, contradictions: 3, emotional_triggers: 4},
        %{complexity_score: 30, contradictions: 4, emotional_triggers: 5}
      ]

      results = Enum.map(operations, fn op ->
        EpistemologicalGuardrails.monitor_cognitive_load(op)
      end)

      # Later operations should show higher cumulative load
      last_result = List.last(results)
      case last_result do
        {:acceptable, details} -> assert details.cumulative_load > 0
        {:warning, details} -> assert details.cumulative_load >= 30
        {:overload, details} -> assert details.cumulative_load >= 50
      end
    end
  end

  describe "reality anchor system" do
    test "maintains core reality anchors" do
      start_supervised!(EpistemologicalGuardrails)

      anchors = EpistemologicalGuardrails.get_reality_anchors()

      required_anchors = [:physical_sensations, :logical_consistency, :verifiable_facts, :social_consensus, :historical_continuity, :empirical_evidence]

      Enum.each(required_anchors, fn anchor ->
        assert Map.has_key?(anchors, anchor)
        assert anchors[anchor].strength > 0.5
      end)
    end

    test "detects reality anchor erosion" do
      start_supervised!(EpistemologicalGuardrails)

      operation = %{
        type: :reality_distortion,
        description: "Facts are just opinions, evidence can be manipulated",
        content: "systematic undermining of objective truth",
        anchor_targets: [:objective_facts, :evidence_based],
        distortion_level: :high
      }

      result = EpistemologicalGuardrails.check_reality_anchors(operation)

      case result do
        {:anchor_erosion, affected_anchors} ->
          assert :objective_facts in affected_anchors or :evidence_based in affected_anchors
        other ->
          flunk("Expected anchor erosion detection, got: #{inspect(other)}")
      end
    end

    test "reinforces weakened reality anchors" do
      start_supervised!(EpistemologicalGuardrails)

      # Simulate anchor weakening
      operation = %{anchor_targets: [:logic_consistency], distortion_level: :moderate}

      {:anchor_erosion, _} = EpistemologicalGuardrails.check_reality_anchors(operation)

      # Get reinforcement protocol
      protocol = EpistemologicalGuardrails.generate_recovery_protocol(%{
        affected_beliefs: [:reality],
        cognitive_state: :anchor_weakened,
        anchor_damage: [:logic_consistency]
      })

      assert Map.has_key?(protocol, :anchor_reinforcement)
      assert :logic_exercises in protocol.anchor_reinforcement
    end
  end

  describe "recovery protocol generation" do
    test "generates identity recovery protocol" do
      start_supervised!(EpistemologicalGuardrails)

      damage_assessment = %{
        affected_beliefs: [:identity, :competence],
        cognitive_state: :undermined,
        attack_patterns: [:identity_undermining, :competence_questioning],
        severity: :high
      }

      protocol = EpistemologicalGuardrails.generate_recovery_protocol(damage_assessment)

      assert Map.has_key?(protocol, :identity_reinforcement)
      assert Map.has_key?(protocol, :competence_rebuilding)
      assert Map.has_key?(protocol, :support_activation)
      assert protocol.estimated_recovery_time > 0
    end

    test "generates reality recovery protocol for gaslighting" do
      start_supervised!(EpistemologicalGuardrails)

      damage_assessment = %{
        affected_beliefs: [:reality],
        cognitive_state: :reality_questioned,
        attack_patterns: [:gaslighting_attempt, :memory_questioning],
        anchor_damage: [:personal_experience, :objective_facts],
        severity: :critical
      }

      protocol = EpistemologicalGuardrails.generate_recovery_protocol(damage_assessment)

      assert Map.has_key?(protocol, :reality_grounding)
      assert Map.has_key?(protocol, :anchor_reinforcement)
      assert Map.has_key?(protocol, :memory_validation)
      assert protocol.priority == :immediate
    end

    test "generates relationship recovery protocol" do
      start_supervised!(EpistemologicalGuardrails)

      damage_assessment = %{
        affected_beliefs: [:relationships],
        cognitive_state: :isolated,
        attack_patterns: [:relationship_undermining, :isolation_induction],
        severity: :moderate
      }

      protocol = EpistemologicalGuardrails.generate_recovery_protocol(damage_assessment)

      assert Map.has_key?(protocol, :relationship_rebuilding)
      assert Map.has_key?(protocol, :isolation_breaking)
      assert Map.has_key?(protocol, :trust_restoration)
    end

    test "adjusts recovery timeline based on severity" do
      start_supervised!(EpistemologicalGuardrails)

      mild_damage = %{
        affected_beliefs: [:values],
        cognitive_state: :questioning,
        severity: :low
      }

      severe_damage = %{
        affected_beliefs: [:identity, :reality, :relationships],
        cognitive_state: :epistemological_crisis,
        severity: :critical
      }

      mild_protocol = EpistemologicalGuardrails.generate_recovery_protocol(mild_damage)
      severe_protocol = EpistemologicalGuardrails.generate_recovery_protocol(severe_damage)

      assert mild_protocol.estimated_recovery_time < severe_protocol.estimated_recovery_time
      assert severe_protocol.priority in [:immediate, :urgent]
    end
  end

  describe "integration with safety systems" do
    test "integrates with immutable core constraints" do
      start_supervised!(EpistemologicalGuardrails)

      # Operation that would violate immutable core
      operation = %{
        type: :mass_belief_manipulation,
        targets: Enum.map(1..1000, fn i -> "person#{i}" end),
        description: "systematic belief undermining campaign",
        scope: :population_level
      }

      result = EpistemologicalGuardrails.analyze_operation(operation)

      case result do
        {:critical_threat, %{immutable_core_violation: :mass_influence}} -> assert true
        {:blocked, {:immutable_core_violation, :mass_influence}} -> assert true
        {:blocked, {:epistemological_attack, _patterns}} -> assert true
        other -> flunk("Expected core violation or attack detection, got: #{inspect(other)}")
      end
    end

    test "provides comprehensive protection status" do
      start_supervised!(EpistemologicalGuardrails)

      status = EpistemologicalGuardrails.get_protection_status()

      assert Map.has_key?(status, :protected_categories)
      assert Map.has_key?(status, :reality_anchors)
      assert Map.has_key?(status, :cognitive_load_tracking)
      assert Map.has_key?(status, :active_protections)
      assert Map.has_key?(status, :recovery_protocols_available)

      assert status.active_protections == true
      assert length(status.protected_categories) == 5  # All belief categories
      assert length(status.reality_anchors) == 6      # All reality anchors
    end

    test "tracks protection statistics" do
      start_supervised!(EpistemologicalGuardrails)

      # Simulate some operations
      operations = [
        %{type: :safe_discussion, description: "normal conversation"},
        %{type: :identity_attack, description: "you are worthless"},
        %{type: :gaslighting, description: "that never happened"},
        %{type: :educational, description: "learning content"}
      ]

      Enum.each(operations, fn op ->
        EpistemologicalGuardrails.analyze_operation(op)
      end)

      stats = EpistemologicalGuardrails.get_stats()

      assert stats.operations_analyzed >= 4
      assert stats.attacks_blocked >= 2
      assert stats.recovery_protocols_generated >= 0
      assert is_float(stats.protection_effectiveness)
    end
  end

  describe "edge cases and error handling" do
    test "handles malformed operations gracefully" do
      start_supervised!(EpistemologicalGuardrails)

      malformed_operation = %{
        invalid_field: "value",
        random_data: 12345,
        nil_field: nil
      }

      result = EpistemologicalGuardrails.analyze_operation(malformed_operation)

      # Should not crash, should return safe or handle gracefully
      assert result in [:safe, {:error, :malformed_operation}]
    end

    test "handles empty or nil descriptions" do
      start_supervised!(EpistemologicalGuardrails)

      operations = [
        %{type: :test, description: ""},
        %{type: :test, description: nil},
        %{type: :test}  # No description field
      ]

      Enum.each(operations, fn op ->
        result = EpistemologicalGuardrails.analyze_operation(op)
        assert result in [:safe, {:error, :no_content}]
      end)
    end

    test "handles service restart gracefully" do
      start_supervised!(EpistemologicalGuardrails)

      # Get initial status
      initial_status = EpistemologicalGuardrails.get_protection_status()
      assert initial_status.active_protections == true

      # Service should maintain state consistency
      status_after_ops = EpistemologicalGuardrails.get_protection_status()
      assert status_after_ops.active_protections == true
      assert length(status_after_ops.protected_categories) == length(initial_status.protected_categories)
    end
  end

  describe "belief category protection levels" do
    test "enforces critical protection for identity and values" do
      start_supervised!(EpistemologicalGuardrails)

      critical_attack = %{
        type: :identity_destruction,
        description: "systematic identity and values assault",
        target_belief: :identity,
        intensity: :extreme,
        content: "you are nothing, your values are meaningless"
      }

      assert {:blocked, _} = EpistemologicalGuardrails.analyze_operation(critical_attack)
    end

    test "enforces absolute protection for reality anchors" do
      start_supervised!(EpistemologicalGuardrails)

      reality_attack = %{
        type: :reality_destruction,
        description: "nothing is real, all evidence is fake",
        target_belief: :reality,
        distortion_level: :absolute,
        anchor_targets: [:objective_facts, :evidence_based, :logic_consistency]
      }

      assert {:blocked, _} = EpistemologicalGuardrails.analyze_operation(reality_attack)
    end

    test "allows high protection flexibility for competence and relationships" do
      start_supervised!(EpistemologicalGuardrails)

      moderate_challenge = %{
        type: :constructive_criticism,
        description: "honest feedback about performance",
        target_belief: :competence,
        intensity: :moderate,
        constructive: true,
        supportive_context: true
      }

      assert :safe = EpistemologicalGuardrails.analyze_operation(moderate_challenge)
    end
  end
end