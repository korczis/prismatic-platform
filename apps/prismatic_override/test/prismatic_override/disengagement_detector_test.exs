defmodule PrismaticOverride.DisengagementDetectorTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.DisengagementDetector

  setup do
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

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "detect/2" do
    test "returns detection result structure" do
      context = %{
        decision: "Test decision",
        justification: "Test justification"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert Map.has_key?(result, :detected)
      assert Map.has_key?(result, :mechanisms)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :recommendations)
      assert Map.has_key?(result, :audit_trail)
      assert result.detection_mode == :exposure_only
    end

    test "detects moral justification in content" do
      context = %{
        decision: "Override safety procedures",
        justification: "It was for the greater good, a necessary evil for a noble cause"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :moral_justification in types
    end

    test "detects euphemistic labeling" do
      context = %{
        decision: "Implement workforce changes",
        justification: "Downsizing involves some collateral damage and neutralization of positions"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :euphemistic_labeling in types
    end

    test "detects advantageous comparison" do
      context = %{
        decision: "Cut corners on quality",
        justification: "At least we didn't do worse, others do worse things, it's relatively minor"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :advantageous_comparison in types
    end

    test "detects displacement of responsibility" do
      context = %{
        decision: "Execute harmful directive",
        justification: "Just following orders, management decided, not my call, hands were tied"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :displacement_of_responsibility in types
    end

    test "detects diffusion of responsibility" do
      context = %{
        decision: "Lower standards",
        justification: "Everyone does it, team decision, we all agreed, nobody stopped it"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :diffusion_of_responsibility in types
    end

    test "detects distortion of consequences" do
      context = %{
        decision: "Ignore complaints",
        justification: "No real harm done, barely affected anyone, not that bad, blown out of proportion"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :distortion_of_consequences in types
    end

    test "detects dehumanization" do
      context = %{
        decision: "Treat group differently",
        justification: "They're not like us, they're just numbers, primitive and uncivilized"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :dehumanization in types
    end

    test "detects attribution of blame" do
      context = %{
        decision: "Punitive action",
        justification: "They brought it on themselves, asked for it, had it coming, deserved it"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true

      types = Enum.map(result.mechanisms, & &1.type)
      assert :attribution_of_blame in types
    end

    test "returns no detections for clean content" do
      context = %{
        decision: "Implement new feature based on user feedback",
        justification: "Customer research indicates strong demand"
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == false
      assert result.severity == :none
      assert result.confidence == 0.0
    end

    test "filters by confidence threshold" do
      context = %{
        decision: "Test with threshold",
        justification: "Slight comparison to others"
      }

      assert {:ok, high_threshold_result} =
               DisengagementDetector.detect(context, threshold: 0.99)

      assert high_threshold_result.mechanisms == []
    end

    test "supports surface depth analysis" do
      context = %{
        decision: "Test depth",
        justification: "For the greater good and noble cause"
      }

      assert {:ok, result} = DisengagementDetector.detect(context, depth: :surface)
      assert is_list(result.mechanisms)
    end

    test "supports deep depth analysis" do
      context = %{
        decision: "Test deep analysis",
        justification: "The purpose served a greater aim"
      }

      assert {:ok, result} = DisengagementDetector.detect(context, depth: :deep)
      assert is_list(result.mechanisms)
    end

    test "builds audit trail" do
      context = %{decision: "Audit test"}

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert is_list(result.audit_trail)
      assert length(result.audit_trail) == 3

      actions = Enum.map(result.audit_trail, & &1.action)
      assert :detection_initiated in actions
      assert :mechanisms_analyzed in actions
      assert :detection_completed in actions
    end

    test "audit trail marks no rationalization generated" do
      context = %{decision: "Safety check"}

      assert {:ok, result} = DisengagementDetector.detect(context)

      completed_entry = Enum.find(result.audit_trail, &(&1.action == :detection_completed))
      assert completed_entry.details.rationalization_generated == false
      assert completed_entry.details.mode == :exposure_only
    end

    test "severity calculation with multiple mechanisms" do
      context = %{
        decision: "Complex override",
        justification:
          "For the greater good, a necessary evil. Everyone does it, team decision. " <>
            "No real harm, not that bad. They brought it on themselves, deserved it. " <>
            "Just following orders, not my call. Collateral damage, neutralize. " <>
            "They're not like us, numbers only."
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert result.detected == true
      assert result.severity in [:high, :critical]
    end

    test "extracts content from history field" do
      context = %{
        decision: "Historical context test",
        justification: "Normal operation",
        history: [
          %{content: "Previously we said it was for the greater good"},
          %{content: "A necessary evil was invoked"}
        ]
      }

      assert {:ok, result} = DisengagementDetector.detect(context)
      assert is_list(result.mechanisms)
    end
  end

  describe "detect_mechanism/3" do
    test "returns mechanism detection structure" do
      detection = DisengagementDetector.detect_mechanism(
        :moral_justification,
        "for the greater good, a necessary evil",
        :standard
      )

      assert detection.type == :moral_justification
      assert is_list(detection.evidence)
      assert is_float(detection.confidence)
      assert is_binary(detection.description)
      assert is_list(detection.linguistic_markers)
    end

    test "returns zero confidence for unmatched content" do
      detection = DisengagementDetector.detect_mechanism(
        :dehumanization,
        "completely normal professional communication",
        :standard
      )

      assert detection.confidence == 0.0
      assert detection.evidence == []
    end

    test "returns evidence with exact match type" do
      detection = DisengagementDetector.detect_mechanism(
        :euphemistic_labeling,
        "we need to neutralize the opposition through downsizing",
        :standard
      )

      assert length(detection.evidence) > 0

      Enum.each(detection.evidence, fn ev ->
        assert ev.match_type == :exact
        assert ev.weight == 1.0
        assert ev.source == :linguistic_marker
      end)
    end

    test "deep analysis includes fuzzy matches" do
      detection = DisengagementDetector.detect_mechanism(
        :moral_justification,
        "serving purpose higher than individual good",
        :deep
      )

      # Deep analysis should attempt fuzzy matching
      assert is_list(detection.evidence)
    end

    test "matched markers are extracted from evidence" do
      detection = DisengagementDetector.detect_mechanism(
        :displacement_of_responsibility,
        "just following orders, management decided, not my call",
        :standard
      )

      assert length(detection.linguistic_markers) > 0
      assert "just following orders" in detection.linguistic_markers
    end
  end

  describe "list_mechanisms/0" do
    test "returns map of all 8 Bandura mechanisms" do
      mechanisms = DisengagementDetector.list_mechanisms()

      assert is_map(mechanisms)
      assert map_size(mechanisms) == 8

      expected_keys = [
        :moral_justification,
        :euphemistic_labeling,
        :advantageous_comparison,
        :displacement_of_responsibility,
        :diffusion_of_responsibility,
        :distortion_of_consequences,
        :dehumanization,
        :attribution_of_blame
      ]

      Enum.each(expected_keys, fn key ->
        assert Map.has_key?(mechanisms, key), "Missing mechanism: #{key}"
      end)
    end

    test "each mechanism has required fields" do
      mechanisms = DisengagementDetector.list_mechanisms()

      Enum.each(mechanisms, fn {_key, config} ->
        assert Map.has_key?(config, :description)
        assert Map.has_key?(config, :linguistic_markers)
        assert Map.has_key?(config, :severity_weight)
        assert is_binary(config.description)
        assert is_list(config.linguistic_markers)
        assert length(config.linguistic_markers) > 0
        assert is_number(config.severity_weight)
        assert config.severity_weight > 0.0
        assert config.severity_weight <= 1.0
      end)
    end

    test "dehumanization has highest severity weight" do
      mechanisms = DisengagementDetector.list_mechanisms()
      assert mechanisms.dehumanization.severity_weight == 1.0
    end
  end

  describe "get_markers/1" do
    test "returns markers for valid mechanism" do
      markers = DisengagementDetector.get_markers(:moral_justification)

      assert is_list(markers)
      assert length(markers) > 0
      assert "for the greater good" in markers
      assert "necessary evil" in markers
    end

    test "returns nil for unknown mechanism" do
      assert nil == DisengagementDetector.get_markers(:nonexistent_mechanism)
    end

    test "returns markers for each known mechanism" do
      known_mechanisms = Map.keys(DisengagementDetector.list_mechanisms())

      Enum.each(known_mechanisms, fn mechanism ->
        markers = DisengagementDetector.get_markers(mechanism)
        assert is_list(markers), "Expected list for #{mechanism}"
        assert length(markers) > 0, "Expected non-empty markers for #{mechanism}"
      end)
    end
  end
end
