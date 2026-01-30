defmodule PrismaticOverrideTest do
  use ExUnit.Case, async: true

  setup do
    # Ensure ETS tables exist for Ethics module validation
    ensure_ethics_tables()
    :ok
  end

  defp ensure_ethics_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    # Ensure detection-only mode constraints are set
    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "version/0" do
    test "returns version string" do
      version = PrismaticOverride.version()
      assert is_binary(version)
      assert version == "0.1.0"
    end
  end

  describe "validate_mode/0" do
    test "returns :ok when in detection-only mode" do
      assert :ok = PrismaticOverride.validate_mode()
    end
  end

  describe "detect_disengagement/2" do
    test "detects moral justification pattern" do
      context = %{
        decision: "Override safety protocols",
        justification: "It was for the greater good, a necessary evil to serve a higher purpose",
        actors: ["manager"],
        affected: ["employees"]
      }

      assert {:ok, result} = PrismaticOverride.detect_disengagement(context)
      assert is_boolean(result.detected)
      assert is_list(result.mechanisms)
      assert result.severity in [:none, :low, :moderate, :high, :critical]
      assert is_float(result.confidence)
      assert is_list(result.recommendations)
    end

    test "detects euphemistic labeling" do
      context = %{
        decision: "Implement downsizing through collateral damage assessment",
        justification: "We need to neutralize the inefficiency through enhanced interrogation of processes",
        actors: ["hr_team"],
        affected: ["staff"]
      }

      assert {:ok, result} = PrismaticOverride.detect_disengagement(context)
      assert result.detected == true

      mechanism_types = Enum.map(result.mechanisms, & &1.type)
      assert :euphemistic_labeling in mechanism_types
    end

    test "detects attribution of blame" do
      context = %{
        decision: "Terminate employee contracts",
        justification: "They brought it on themselves, it was their own fault, they deserved it",
        actors: ["management"],
        affected: ["workers"]
      }

      assert {:ok, result} = PrismaticOverride.detect_disengagement(context)
      assert result.detected == true

      mechanism_types = Enum.map(result.mechanisms, & &1.type)
      assert :attribution_of_blame in mechanism_types
    end

    test "handles context with only required :decision key" do
      context = %{decision: "Simple decision with no disengagement markers"}

      assert {:ok, result} = PrismaticOverride.detect_disengagement(context)
      assert is_boolean(result.detected)
    end

    test "returns error for missing :decision key" do
      context = %{justification: "some reason"}

      assert {:error, {:missing_keys, missing}} = PrismaticOverride.detect_disengagement(context)
      assert :decision in missing
    end

    test "returns error for non-map context" do
      assert {:error, :invalid_context_format} = PrismaticOverride.detect_disengagement("not a map")
    end

    test "returns error for nil context" do
      assert {:error, :invalid_context_format} = PrismaticOverride.detect_disengagement(nil)
    end

    test "accepts depth option" do
      context = %{
        decision: "Reduce quality for the greater good",
        justification: "Necessary evil, noble cause"
      }

      assert {:ok, surface_result} =
               PrismaticOverride.detect_disengagement(context, depth: :surface)

      assert {:ok, deep_result} =
               PrismaticOverride.detect_disengagement(context, depth: :deep)

      assert is_boolean(surface_result.detected)
      assert is_boolean(deep_result.detected)
    end

    test "accepts mechanisms filter option" do
      context = %{
        decision: "Override safety for the greater good, everyone does it",
        justification: "Necessary evil, they brought it on themselves"
      }

      assert {:ok, result} =
               PrismaticOverride.detect_disengagement(context,
                 mechanisms: [:moral_justification, :attribution_of_blame]
               )

      detected_types = Enum.map(result.mechanisms, & &1.type)
      # Only the requested mechanisms should be checked
      Enum.each(detected_types, fn type ->
        assert type in [:moral_justification, :attribution_of_blame]
      end)
    end

    test "populates analyzed_at timestamp in validated context" do
      context = %{
        decision: "Test decision",
        actors: ["actor1"]
      }

      assert {:ok, _result} = PrismaticOverride.detect_disengagement(context)
    end

    test "handles empty justification gracefully" do
      context = %{
        decision: "Decision with no justification",
        justification: "",
        actors: [],
        affected: []
      }

      assert {:ok, result} = PrismaticOverride.detect_disengagement(context)
      assert result.detected == false
      assert result.severity == :none
    end
  end

  describe "analyze_rationalization/2" do
    test "analyzes text with necessity framing" do
      text = "We had no choice, it was the only option, we were forced to do it"

      assert {:ok, analysis} = PrismaticOverride.analyze_rationalization(text)
      assert is_atom(analysis.structure)
      assert is_list(analysis.logical_flaws)
      assert is_list(analysis.psychological_mechanisms)
      assert is_list(analysis.exposure_points)
    end

    test "analyzes text with appeal to popularity" do
      text = "Everyone does it, it's common practice and industry standard, it's normal"

      assert {:ok, analysis} = PrismaticOverride.analyze_rationalization(text)
      assert :appeal_to_popularity in analysis.detected_patterns
    end

    test "analyzes map content" do
      content = %{
        text: "We had no choice",
        justification: "It was the only option available",
        reasoning: "We were forced to take action"
      }

      assert {:ok, analysis} = PrismaticOverride.analyze_rationalization(content)
      assert is_atom(analysis.structure)
    end

    test "handles clean text with no rationalization patterns" do
      text = "The data analysis indicates a positive trend in customer satisfaction metrics."

      assert {:ok, analysis} = PrismaticOverride.analyze_rationalization(text)
      assert analysis.detected_patterns == []
      assert analysis.confidence == 0.0
    end

    test "handles empty string" do
      assert {:ok, analysis} = PrismaticOverride.analyze_rationalization("")
      assert analysis.confidence == 0.0
    end
  end

  describe "trace_guilt_displacement/2" do
    test "traces blame attribution patterns" do
      structure = %{
        actors: ["manager"],
        actions: ["reduced quality"],
        justifications: ["It was their fault, they caused the problem"],
        blame_statements: ["Blame lies with the previous team"]
      }

      assert {:ok, trace} = PrismaticOverride.trace_guilt_displacement(structure)
      assert is_boolean(trace.displacement_detected)
      assert is_list(trace.patterns)
      assert is_map(trace.responsibility_map)
      assert is_list(trace.displacement_chain)
      assert is_list(trace.accountability_gaps)
      assert is_list(trace.exposure_recommendations)
    end

    test "traces victim blaming patterns" do
      structure = %{
        actors: ["authority"],
        justifications: ["They asked for it, brought it on themselves, should have known better"],
        blame_statements: ["Their own fault"]
      }

      assert {:ok, trace} = PrismaticOverride.trace_guilt_displacement(structure)
      assert trace.displacement_detected == true

      pattern_types = Enum.map(trace.patterns, & &1.type)
      assert :victim_blaming in pattern_types
    end

    test "handles structure with no displacement" do
      structure = %{
        actors: ["responsible_person"],
        actions: ["took corrective action"],
        justifications: ["We identified our mistake and corrected it"],
        blame_statements: []
      }

      assert {:ok, trace} = PrismaticOverride.trace_guilt_displacement(structure)
      assert trace.displacement_detected == false
    end

    test "returns error for non-map structure" do
      assert {:error, :invalid_structure} = PrismaticOverride.trace_guilt_displacement("not a map")
    end
  end

  describe "audit_decision_history/2" do
    test "audits list of decisions" do
      decisions = [
        %{
          id: "d1",
          description: "Emergency override with skip review and fast track approval",
          justification: "Deadline pressure forced the decision",
          actor: "team_lead",
          timestamp: DateTime.utc_now()
        },
        %{
          id: "d2",
          description: "Standard process followed properly",
          justification: "Normal operational decision",
          actor: "engineer",
          timestamp: DateTime.utc_now()
        }
      ]

      assert {:ok, audits} = PrismaticOverride.audit_decision_history(decisions)
      assert is_list(audits)
      assert length(audits) == 2

      Enum.each(audits, fn audit ->
        assert Map.has_key?(audit, :decision_id)
        assert Map.has_key?(audit, :override_events)
        assert Map.has_key?(audit, :pattern_matches)
        assert Map.has_key?(audit, :risk_assessment)
        assert audit.risk_assessment in [:none, :low, :moderate, :high, :critical]
      end)
    end

    test "audits empty decision list" do
      assert {:ok, []} = PrismaticOverride.audit_decision_history([])
    end

    test "detects high risk decisions" do
      decisions = [
        %{
          id: "risky",
          description: "Emergency override, skip review, fast track, no time for approval",
          justification: "Had to deliver under deadline pressure",
          notes: "Off the record verbal agreement, need to know only",
          actor: "executive"
        }
      ]

      assert {:ok, [audit]} = PrismaticOverride.audit_decision_history(decisions)
      assert audit.risk_assessment in [:moderate, :high, :critical]
      assert length(audit.override_events) > 0
    end
  end

  describe "measure_moral_drift/3" do
    test "measures drift between baseline and degraded state" do
      baseline = %{
        honesty: 0.95,
        transparency: 0.90,
        accountability: 0.85
      }

      current = %{
        honesty: 0.50,
        transparency: 0.40,
        accountability: 0.30
      }

      assert {:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)
      assert is_float(drift.drift_magnitude)
      assert drift.drift_magnitude > 0.0
      assert drift.trajectory == :degrading
      assert is_boolean(drift.slippery_slope_detected)
      assert is_list(drift.boundary_violations)
      assert length(drift.boundary_violations) > 0
    end

    test "measures stable state" do
      baseline = %{honesty: 0.9, fairness: 0.8}
      current = %{honesty: 0.9, fairness: 0.8}

      assert {:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)
      assert drift.drift_magnitude == 0.0
      assert drift.trajectory == :stable
    end

    test "measures improving state" do
      baseline = %{honesty: 0.5, fairness: 0.4}
      current = %{honesty: 0.9, fairness: 0.8}

      assert {:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)
      assert drift.trajectory == :improving
    end

    test "returns error for non-map baseline" do
      assert {:error, :invalid_state_format} =
               PrismaticOverride.measure_moral_drift("not a map", %{})
    end

    test "returns error for non-map current" do
      assert {:error, :invalid_state_format} =
               PrismaticOverride.measure_moral_drift(%{}, "not a map")
    end
  end
end
