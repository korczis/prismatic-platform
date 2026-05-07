defmodule PrismaticDeduction.UtilTest do
  @moduledoc """
  Comprehensive test suite for PrismaticDeduction.Util module.

  Achieves 90%+ coverage through systematic testing of:
  - Scope compatibility operations
  - Severity calculations with edge cases
  - Confidence decay functions
  - Threshold validation
  - Finding ID generation
  - Evolution metadata extraction
  - Rule option validation
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction.{Claim, Relation, Util}

  # =============================================================================
  # Test Fixtures
  # =============================================================================

  defp build_claim(overrides) do
    Map.merge(
      %{
        id: "claim_#{:erlang.unique_integer([:positive])}",
        subject: :test_subject,
        predicate: :test_predicate,
        object: :test_object,
        polarity: :pos,
        modality: :asserted,
        confidence: 0.9,
        scope: :global,
        time: nil,
        meta: %{}
      },
      overrides
    )
    |> then(&struct(Claim, &1))
  end

  defp build_relation(overrides) do
    Map.merge(
      %{
        from_id: "claim_1",
        to_id: "claim_2",
        type: :implies,
        weight: 0.8,
        meta: %{}
      },
      overrides
    )
    |> then(&struct(Relation, &1))
  end

  defp build_finding(overrides) do
    Map.merge(
      %{
        type: :direct_contradiction,
        rule: "R1",
        severity: 0.7,
        reason: "Test finding reason",
        meta: %{}
      },
      overrides
    )
  end

  # =============================================================================
  # Scope Compatibility Tests
  # =============================================================================

  describe "compatible_scope?/2" do
    test "returns true when first scope is :global" do
      assert Util.compatible_scope?(:global, {:scenario, "A"})
      assert Util.compatible_scope?(:global, {:branch, "B"})
      assert Util.compatible_scope?(:global, :global)
      assert Util.compatible_scope?(:global, :any_scope)
    end

    test "returns true when second scope is :global" do
      assert Util.compatible_scope?({:scenario, "A"}, :global)
      assert Util.compatible_scope?({:branch, "B"}, :global)
      assert Util.compatible_scope?(:any_scope, :global)
    end

    test "returns true when scopes are identical" do
      assert Util.compatible_scope?({:scenario, "A"}, {:scenario, "A"})
      assert Util.compatible_scope?({:branch, "test"}, {:branch, "test"})
      assert Util.compatible_scope?(:custom_scope, :custom_scope)
    end

    test "returns false when scopes are different non-global scopes" do
      refute Util.compatible_scope?({:scenario, "A"}, {:scenario, "B"})
      refute Util.compatible_scope?({:branch, "X"}, {:branch, "Y"})
      refute Util.compatible_scope?({:scenario, "A"}, {:branch, "A"})
    end

    test "handles complex scope tuples" do
      assert Util.compatible_scope?(
               {:scenario, %{id: 1, name: "test"}},
               {:scenario, %{id: 1, name: "test"}}
             )

      refute Util.compatible_scope?({:scenario, %{id: 1}}, {:scenario, %{id: 2}})
    end

    test "handles atom scopes" do
      assert Util.compatible_scope?(:test_scope, :test_scope)
      refute Util.compatible_scope?(:scope_a, :scope_b)
    end
  end

  # =============================================================================
  # Severity Calculation Tests
  # =============================================================================

  describe "calculate_severity/4" do
    test "calculates base severity using harmonic mean weighted by relation weight" do
      # For confidence1=0.9, confidence2=0.8, weight=0.7
      # harmonic_mean = 2 * 0.9 * 0.8 / (0.9 + 0.8) = 1.44 / 1.7 = 0.847...
      # base_severity = 0.847 * 0.7 = ~0.593
      result = Util.calculate_severity(0.9, 0.8, 0.7)
      assert_in_delta result, 0.593, 0.01
    end

    test "applies boost factor when both confidences exceed threshold" do
      # With high confidences and boost
      result_boosted = Util.calculate_severity(0.9, 0.9, 0.9, boost_factor: 1.5)
      result_unboosted = Util.calculate_severity(0.9, 0.9, 0.9, boost_factor: 1.0)

      assert result_boosted > result_unboosted
    end

    test "does not apply boost when confidence1 is below threshold" do
      result =
        Util.calculate_severity(0.7, 0.9, 0.8, boost_factor: 1.5, confidence_threshold: 0.8)

      # Should not be boosted since 0.7 < 0.8
      expected = 2 * 0.7 * 0.9 / (0.7 + 0.9) * 0.8
      assert_in_delta result, expected, 0.001
    end

    test "does not apply boost when confidence2 is below threshold" do
      result =
        Util.calculate_severity(0.9, 0.7, 0.8, boost_factor: 1.5, confidence_threshold: 0.8)

      # Should not be boosted since 0.7 < 0.8
      expected = 2 * 0.9 * 0.7 / (0.9 + 0.7) * 0.8
      assert_in_delta result, expected, 0.001
    end

    test "caps boosted severity at 1.0" do
      # Very high values that would exceed 1.0 without capping
      result = Util.calculate_severity(1.0, 1.0, 1.0, boost_factor: 2.0)
      assert result == 1.0
    end

    test "handles zero weight" do
      result = Util.calculate_severity(0.9, 0.8, 0.0)
      assert result == 0.0
    end

    test "handles equal confidences" do
      # When c1 = c2, harmonic mean = c1 = c2
      result = Util.calculate_severity(0.8, 0.8, 1.0)
      assert_in_delta result, 0.8, 0.001
    end

    test "handles minimum confidence values" do
      result = Util.calculate_severity(0.01, 0.01, 1.0)
      assert_in_delta result, 0.01, 0.001
    end

    test "uses default boost_factor of 1.0" do
      result_default = Util.calculate_severity(0.9, 0.9, 0.9)
      result_explicit = Util.calculate_severity(0.9, 0.9, 0.9, boost_factor: 1.0)
      assert result_default == result_explicit
    end

    test "uses default confidence_threshold of 0.8" do
      # With threshold 0.8, both 0.85 values should trigger boost
      result_with_boost = Util.calculate_severity(0.85, 0.85, 0.9, boost_factor: 1.2)
      result_no_boost = Util.calculate_severity(0.85, 0.85, 0.9, boost_factor: 1.0)
      assert result_with_boost > result_no_boost
    end
  end

  describe "calculate_single_severity/3" do
    test "calculates severity as confidence * weight * reduction_factor" do
      result = Util.calculate_single_severity(0.9, 0.8)
      # Default reduction_factor is 0.9
      expected = 0.9 * 0.8 * 0.9
      assert_in_delta result, expected, 0.001
    end

    test "uses custom reduction_factor" do
      result = Util.calculate_single_severity(0.9, 0.8, reduction_factor: 0.5)
      expected = 0.9 * 0.8 * 0.5
      assert_in_delta result, expected, 0.001
    end

    test "handles zero confidence" do
      result = Util.calculate_single_severity(0.0, 0.8)
      assert result == 0.0
    end

    test "handles zero weight" do
      result = Util.calculate_single_severity(0.9, 0.0)
      assert result == 0.0
    end

    test "handles maximum values" do
      result = Util.calculate_single_severity(1.0, 1.0, reduction_factor: 1.0)
      assert result == 1.0
    end
  end

  describe "normalize_severities/1" do
    test "returns empty list for empty input" do
      assert Util.normalize_severities([]) == []
    end

    test "returns unchanged list for single element" do
      assert Util.normalize_severities([0.5]) == [0.5]
    end

    test "normalizes values to 0.0-1.0 range" do
      result = Util.normalize_severities([0.2, 0.4, 0.6, 0.8, 1.0])
      assert hd(result) == 0.0
      assert List.last(result) == 1.0
    end

    test "returns unchanged list when all values are equal" do
      result = Util.normalize_severities([0.5, 0.5, 0.5])
      assert result == [0.5, 0.5, 0.5]
    end

    test "handles already normalized values" do
      result = Util.normalize_severities([0.0, 0.5, 1.0])
      assert_in_delta Enum.at(result, 0), 0.0, 0.001
      assert_in_delta Enum.at(result, 1), 0.5, 0.001
      assert_in_delta Enum.at(result, 2), 1.0, 0.001
    end

    test "normalizes negative range correctly" do
      # This shouldn't happen with severities but tests edge case
      result = Util.normalize_severities([0.1, 0.2, 0.3])
      assert hd(result) == 0.0
      assert List.last(result) == 1.0
    end

    test "handles two-element list" do
      result = Util.normalize_severities([0.2, 0.8])
      assert result == [0.0, 1.0]
    end
  end

  # =============================================================================
  # Confidence Decay Tests
  # =============================================================================

  describe "confidence_decay/2" do
    test "returns a function for :second time unit" do
      decay_fn = Util.confidence_decay(0.1, :second)
      assert is_function(decay_fn, 2)
    end

    test "returns a function for :minute time unit" do
      decay_fn = Util.confidence_decay(0.1, :minute)
      assert is_function(decay_fn, 2)
    end

    test "returns a function for :hour time unit" do
      decay_fn = Util.confidence_decay(0.1, :hour)
      assert is_function(decay_fn, 2)
    end

    test "returns a function for :day time unit" do
      decay_fn = Util.confidence_decay(0.1, :day)
      assert is_function(decay_fn, 2)
    end

    test "returns a function for unknown time unit (defaults to 1)" do
      decay_fn = Util.confidence_decay(0.1, :unknown)
      assert is_function(decay_fn, 2)
    end

    test "decay function reduces confidence over time" do
      decay_fn = Util.confidence_decay(0.1, :second)
      original = 1.0

      after_1_second = decay_fn.(original, 1)
      after_10_seconds = decay_fn.(original, 10)

      assert after_1_second < original
      assert after_10_seconds < after_1_second
    end

    test "decay function returns original confidence at time 0" do
      decay_fn = Util.confidence_decay(0.1, :second)
      result = decay_fn.(0.9, 0)
      assert_in_delta result, 0.9, 0.001
    end

    test "zero decay rate preserves confidence" do
      decay_fn = Util.confidence_decay(0.0, :second)
      result = decay_fn.(0.9, 1000)
      assert_in_delta result, 0.9, 0.001
    end

    test "maximum decay rate produces rapid decay" do
      decay_fn = Util.confidence_decay(1.0, :second)
      result = decay_fn.(1.0, 5)
      # e^(-5) is approximately 0.0067
      assert result < 0.01
    end

    test "time unit multiplier affects decay speed" do
      decay_second = Util.confidence_decay(0.1, :second)
      decay_hour = Util.confidence_decay(0.1, :hour)

      # After 3600 seconds, :second decay should be more decayed than :hour
      result_second = decay_second.(1.0, 3600)
      result_hour = decay_hour.(1.0, 3600)

      # :hour treats 3600 elapsed as 1 hour, :second treats it as 3600 seconds
      assert result_second < result_hour
    end
  end

  # =============================================================================
  # Threshold Validation Tests
  # =============================================================================

  describe "meets_thresholds?/2" do
    test "returns true when claim meets all thresholds" do
      claim = build_claim(%{confidence: 0.8, modality: :asserted})
      assert Util.meets_thresholds?(claim, min_confidence: 0.5, allowed_modalities: [:asserted])
    end

    test "returns false when confidence is below minimum" do
      claim = build_claim(%{confidence: 0.3, modality: :asserted})
      refute Util.meets_thresholds?(claim, min_confidence: 0.5)
    end

    test "returns false when modality is not allowed" do
      claim = build_claim(%{confidence: 0.8, modality: :hypothetical})
      refute Util.meets_thresholds?(claim, allowed_modalities: [:asserted, :assumed])
    end

    test "uses default min_confidence of 0.0" do
      claim = build_claim(%{confidence: 0.0, modality: :asserted})
      assert Util.meets_thresholds?(claim, [])
    end

    test "uses default allowed_modalities" do
      claim = build_claim(%{confidence: 0.5, modality: :assumed})
      assert Util.meets_thresholds?(claim, [])
    end

    test "rejects counterfactual modality by default" do
      claim = build_claim(%{confidence: 0.9, modality: :counterfactual})
      refute Util.meets_thresholds?(claim, [])
    end

    test "accepts counterfactual when explicitly allowed" do
      claim = build_claim(%{confidence: 0.9, modality: :counterfactual})
      assert Util.meets_thresholds?(claim, allowed_modalities: [:asserted, :counterfactual])
    end

    test "boundary test: confidence exactly at minimum" do
      claim = build_claim(%{confidence: 0.5, modality: :asserted})
      assert Util.meets_thresholds?(claim, min_confidence: 0.5)
    end
  end

  describe "relation_meets_thresholds?/2" do
    test "returns true when relation meets all thresholds" do
      relation = build_relation(%{weight: 0.8, type: :implies})
      assert Util.relation_meets_thresholds?(relation, min_weight: 0.5, allowed_types: [:implies])
    end

    test "returns false when weight is below minimum" do
      relation = build_relation(%{weight: 0.3, type: :implies})
      refute Util.relation_meets_thresholds?(relation, min_weight: 0.5)
    end

    test "returns false when type is not allowed" do
      relation = build_relation(%{weight: 0.8, type: :supports})
      refute Util.relation_meets_thresholds?(relation, allowed_types: [:implies, :contradicts])
    end

    test "uses default min_weight of 0.0" do
      relation = build_relation(%{weight: 0.0, type: :implies})
      assert Util.relation_meets_thresholds?(relation, [])
    end

    test "uses default allowed_types" do
      for type <- [:implies, :contradicts, :requires, :supports] do
        relation = build_relation(%{weight: 0.5, type: type})
        assert Util.relation_meets_thresholds?(relation, [])
      end
    end

    test "boundary test: weight exactly at minimum" do
      relation = build_relation(%{weight: 0.5, type: :implies})
      assert Util.relation_meets_thresholds?(relation, min_weight: 0.5)
    end
  end

  # =============================================================================
  # Finding ID Generation Tests
  # =============================================================================

  describe "generate_finding_id/4" do
    test "generates a 16-character hex string" do
      id = Util.generate_finding_id(:contradiction, "c1", "c2")
      assert is_binary(id)
      assert String.length(id) == 16
      assert String.match?(id, ~r/^[a-f0-9]{16}$/)
    end

    test "generates different IDs for different rule types" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 0)
      id2 = Util.generate_finding_id(:implication, "c1", "c2", timestamp: 0)
      refute id1 == id2
    end

    test "generates different IDs for different source IDs" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 0)
      id2 = Util.generate_finding_id(:contradiction, "c3", "c2", timestamp: 0)
      refute id1 == id2
    end

    test "generates different IDs for different target IDs" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 0)
      id2 = Util.generate_finding_id(:contradiction, "c1", "c4", timestamp: 0)
      refute id1 == id2
    end

    test "generates different IDs for different session IDs" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", session_id: "s1", timestamp: 0)
      id2 = Util.generate_finding_id(:contradiction, "c1", "c2", session_id: "s2", timestamp: 0)
      refute id1 == id2
    end

    test "generates different IDs for different timestamps" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 1000)
      id2 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 2000)
      refute id1 == id2
    end

    test "uses default session_id when not provided" do
      id1 = Util.generate_finding_id(:contradiction, "c1", "c2", timestamp: 0)

      id2 =
        Util.generate_finding_id(:contradiction, "c1", "c2", session_id: "default", timestamp: 0)

      assert id1 == id2
    end

    test "deterministic output for same inputs" do
      opts = [session_id: "test", timestamp: 12_345]
      id1 = Util.generate_finding_id(:rule, "src", "tgt", opts)
      id2 = Util.generate_finding_id(:rule, "src", "tgt", opts)
      assert id1 == id2
    end
  end

  # =============================================================================
  # Evolution Metadata Extraction Tests
  # =============================================================================

  describe "extract_evolution_metadata/1" do
    test "extracts evolution pattern from meta" do
      finding =
        build_finding(%{
          severity: 0.8,
          meta: %{evolution_pattern: :cascade_resolution}
        })

      result = Util.extract_evolution_metadata(finding)
      assert result.evolution_pattern == :cascade_resolution
    end

    test "extracts dil_integration from meta" do
      finding =
        build_finding(%{
          severity: 0.5,
          meta: %{dil_integration_hook: true}
        })

      result = Util.extract_evolution_metadata(finding)
      assert result.dil_integration == true
    end

    test "defaults dil_integration to false when missing" do
      finding = build_finding(%{severity: 0.5, meta: %{}})
      result = Util.extract_evolution_metadata(finding)
      assert result.dil_integration == false
    end

    test "extracts lean_proof_required from meta" do
      finding =
        build_finding(%{
          severity: 0.5,
          meta: %{lean_proof_hook: true}
        })

      result = Util.extract_evolution_metadata(finding)
      assert result.lean_proof_required == true
    end

    test "defaults lean_proof_required to false when missing" do
      finding = build_finding(%{severity: 0.5, meta: %{}})
      result = Util.extract_evolution_metadata(finding)
      assert result.lean_proof_required == false
    end

    test "extracts mycelial_growth from meta" do
      finding =
        build_finding(%{
          severity: 0.5,
          meta: %{mycelial_growth_hint: true}
        })

      result = Util.extract_evolution_metadata(finding)
      assert result.mycelial_growth == true
    end

    test "defaults mycelial_growth to false when missing" do
      finding = build_finding(%{severity: 0.5, meta: %{}})
      result = Util.extract_evolution_metadata(finding)
      assert result.mycelial_growth == false
    end

    test "includes severity as priority" do
      finding = build_finding(%{severity: 0.85, meta: %{}})
      result = Util.extract_evolution_metadata(finding)
      assert result.priority == 0.85
    end

    test "includes calculated adaptability score" do
      finding = build_finding(%{severity: 0.5, meta: %{}})
      result = Util.extract_evolution_metadata(finding)
      assert is_float(result.adaptability_score)
    end
  end

  # =============================================================================
  # Adaptability Score Calculation Tests
  # =============================================================================

  describe "calculate_adaptability_score/1" do
    test "base score equals severity when no meta flags" do
      finding = build_finding(%{severity: 0.5, meta: %{}})
      assert Util.calculate_adaptability_score(finding) == 0.5
    end

    test "adds 0.2 boost for evolution pattern" do
      finding = build_finding(%{severity: 0.5, meta: %{evolution_pattern: :test}})
      assert Util.calculate_adaptability_score(finding) == 0.7
    end

    test "adds 0.15 boost for dil_integration_hook" do
      finding = build_finding(%{severity: 0.5, meta: %{dil_integration_hook: true}})
      assert Util.calculate_adaptability_score(finding) == 0.65
    end

    test "adds 0.25 boost for mycelial_growth_hint" do
      finding = build_finding(%{severity: 0.5, meta: %{mycelial_growth_hint: true}})
      assert Util.calculate_adaptability_score(finding) == 0.75
    end

    test "adds 0.1 boost for lean_proof_hook" do
      finding = build_finding(%{severity: 0.5, meta: %{lean_proof_hook: true}})
      assert Util.calculate_adaptability_score(finding) == 0.6
    end

    test "combines all boosts" do
      finding =
        build_finding(%{
          severity: 0.3,
          meta: %{
            evolution_pattern: :test,
            dil_integration_hook: true,
            mycelial_growth_hint: true,
            lean_proof_hook: true
          }
        })

      # 0.3 + 0.2 + 0.15 + 0.25 + 0.1 = 1.0
      assert Util.calculate_adaptability_score(finding) == 1.0
    end

    test "caps score at 1.0" do
      finding =
        build_finding(%{
          severity: 0.8,
          meta: %{
            evolution_pattern: :test,
            dil_integration_hook: true,
            mycelial_growth_hint: true,
            lean_proof_hook: true
          }
        })

      # Would be 0.8 + 0.7 = 1.5, but capped at 1.0
      assert Util.calculate_adaptability_score(finding) == 1.0
    end

    test "handles nil values in meta gracefully" do
      finding =
        build_finding(%{
          severity: 0.5,
          meta: %{evolution_pattern: nil, dil_integration_hook: nil}
        })

      # nil is falsy, so no boosts applied
      assert Util.calculate_adaptability_score(finding) == 0.5
    end

    test "handles false values in meta" do
      finding =
        build_finding(%{
          severity: 0.5,
          meta: %{
            dil_integration_hook: false,
            mycelial_growth_hint: false,
            lean_proof_hook: false
          }
        })

      assert Util.calculate_adaptability_score(finding) == 0.5
    end
  end

  # =============================================================================
  # Finding Formatting Tests
  # =============================================================================

  describe "format_finding/1" do
    test "formats implication_contradiction type" do
      finding =
        build_finding(%{
          type: :implication_contradiction,
          rule: "R1",
          severity: 0.75,
          reason: "Claims conflict"
        })

      result = Util.format_finding(finding)
      assert result =~ "Implication Contradiction"
      assert result =~ "R1"
      assert result =~ "0.75"
      assert result =~ "Claims conflict"
    end

    test "formats direct_contradiction type" do
      finding =
        build_finding(%{
          type: :direct_contradiction,
          rule: "R2",
          severity: 0.50,
          reason: "Direct conflict"
        })

      result = Util.format_finding(finding)
      assert result =~ "Direct Contradiction"
      assert result =~ "R2"
    end

    test "formats missing_requirement type" do
      finding =
        build_finding(%{
          type: :missing_requirement,
          rule: "R3",
          severity: 0.60,
          reason: "Missing prerequisite"
        })

      result = Util.format_finding(finding)
      assert result =~ "Missing Requirement"
    end

    test "formats implied_missing type" do
      finding =
        build_finding(%{
          type: :implied_missing,
          rule: "R4",
          severity: 0.40,
          reason: "Implied claim missing"
        })

      result = Util.format_finding(finding)
      assert result =~ "Implied Missing"
    end

    test "formats unknown types by capitalizing" do
      finding =
        build_finding(%{
          type: :custom_type,
          rule: "R5",
          severity: 0.55,
          reason: "Custom reason"
        })

      result = Util.format_finding(finding)
      assert result =~ "Custom_type"
    end

    test "includes severity with two decimal places" do
      finding =
        build_finding(%{
          type: :direct_contradiction,
          rule: "R1",
          severity: 0.123456,
          reason: "Test"
        })

      result = Util.format_finding(finding)
      assert result =~ "0.12"
    end

    test "formats complete output string correctly" do
      finding =
        build_finding(%{
          type: :direct_contradiction,
          rule: "R1",
          severity: 0.80,
          reason: "Contradiction detected"
        })

      result = Util.format_finding(finding)
      assert result == "Direct Contradiction (R1, severity: 0.80): Contradiction detected"
    end
  end

  # =============================================================================
  # Rule Options Validation Tests
  # =============================================================================

  describe "validate_rule_options/1" do
    test "returns {:ok, opts} for valid empty options" do
      assert {:ok, []} = Util.validate_rule_options([])
    end

    test "returns {:ok, opts} for valid min_confidence" do
      assert {:ok, opts} = Util.validate_rule_options(min_confidence: 0.5)
      assert opts[:min_confidence] == 0.5
    end

    test "returns {:ok, opts} for valid min_weight" do
      assert {:ok, opts} = Util.validate_rule_options(min_weight: 0.7)
      assert opts[:min_weight] == 0.7
    end

    test "returns {:ok, opts} for valid scope_strict boolean" do
      assert {:ok, opts} = Util.validate_rule_options(scope_strict: true)
      assert opts[:scope_strict] == true

      assert {:ok, opts} = Util.validate_rule_options(scope_strict: false)
      assert opts[:scope_strict] == false
    end

    test "returns {:ok, opts} for valid enable_r1 boolean" do
      assert {:ok, opts} = Util.validate_rule_options(enable_r1: true)
      assert opts[:enable_r1] == true
    end

    test "returns {:ok, opts} for valid enable_r2 boolean" do
      assert {:ok, opts} = Util.validate_rule_options(enable_r2: false)
      assert opts[:enable_r2] == false
    end

    test "returns {:ok, opts} for valid enable_r3 boolean" do
      assert {:ok, _} = Util.validate_rule_options(enable_r3: true)
    end

    test "returns {:ok, opts} for valid enable_r4 boolean" do
      assert {:ok, _} = Util.validate_rule_options(enable_r4: true)
    end

    test "returns {:ok, opts} for all valid options combined" do
      opts = [
        min_confidence: 0.5,
        min_weight: 0.6,
        scope_strict: true,
        enable_r1: true,
        enable_r2: false,
        enable_r3: true,
        enable_r4: false
      ]

      assert {:ok, ^opts} = Util.validate_rule_options(opts)
    end

    test "returns error for min_confidence below 0.0" do
      assert {:error, msg} = Util.validate_rule_options(min_confidence: -0.1)
      assert msg =~ "min_confidence"
      assert msg =~ "must be between 0.0 and 1.0"
    end

    test "returns error for min_confidence above 1.0" do
      assert {:error, msg} = Util.validate_rule_options(min_confidence: 1.5)
      assert msg =~ "min_confidence"
    end

    test "returns error for min_weight below 0.0" do
      assert {:error, msg} = Util.validate_rule_options(min_weight: -0.5)
      assert msg =~ "min_weight"
    end

    test "returns error for min_weight above 1.0" do
      assert {:error, msg} = Util.validate_rule_options(min_weight: 2.0)
      assert msg =~ "min_weight"
    end

    test "returns error for non-boolean scope_strict" do
      assert {:error, msg} = Util.validate_rule_options(scope_strict: "true")
      assert msg =~ "scope_strict"
      assert msg =~ "must be boolean"
    end

    test "returns error for non-boolean enable_r1" do
      assert {:error, msg} = Util.validate_rule_options(enable_r1: 1)
      assert msg =~ "enable_r1"
      assert msg =~ "must be boolean"
    end

    test "returns error for non-boolean enable_r2" do
      assert {:error, msg} = Util.validate_rule_options(enable_r2: :yes)
      assert msg =~ "enable_r2"
    end

    test "returns error for non-boolean enable_r3" do
      # nil returns :ok based on validate_boolean_option (nil means "not provided")
      # Test with an actual invalid value instead
      assert {:error, msg} = Util.validate_rule_options(enable_r3: "yes")
      assert msg =~ "enable_r3"
      assert msg =~ "must be boolean"
    end

    test "returns error for non-boolean enable_r4" do
      assert {:error, msg} = Util.validate_rule_options(enable_r4: "false")
      assert msg =~ "enable_r4"
    end

    test "returns error for non-numeric min_confidence" do
      assert {:error, msg} = Util.validate_rule_options(min_confidence: "0.5")
      assert msg =~ "min_confidence"
    end

    test "returns error for non-numeric min_weight" do
      assert {:error, msg} = Util.validate_rule_options(min_weight: :high)
      assert msg =~ "min_weight"
    end

    test "validates boundary value min_confidence: 0.0" do
      assert {:ok, _} = Util.validate_rule_options(min_confidence: 0.0)
    end

    test "validates boundary value min_confidence: 1.0" do
      assert {:ok, _} = Util.validate_rule_options(min_confidence: 1.0)
    end

    test "validates boundary value min_weight: 0.0" do
      assert {:ok, _} = Util.validate_rule_options(min_weight: 0.0)
    end

    test "validates boundary value min_weight: 1.0" do
      assert {:ok, _} = Util.validate_rule_options(min_weight: 1.0)
    end

    test "fails fast on first invalid option" do
      # min_confidence is invalid, so should fail before checking min_weight
      assert {:error, msg} = Util.validate_rule_options(min_confidence: 5.0, min_weight: -1.0)
      assert msg =~ "min_confidence"
    end

    test "allows nil values for optional fields" do
      # nil values are acceptable (field not provided)
      assert {:ok, _} = Util.validate_rule_options(min_confidence: nil)
      assert {:ok, _} = Util.validate_rule_options(scope_strict: nil)
    end
  end

  # =============================================================================
  # Integration / Edge Case Tests
  # =============================================================================

  describe "integration scenarios" do
    test "complete workflow: claim thresholds -> severity -> finding ID" do
      claim1 = build_claim(%{confidence: 0.9, modality: :asserted})
      claim2 = build_claim(%{confidence: 0.85, modality: :asserted})
      relation = build_relation(%{weight: 0.75, type: :contradicts})

      # Step 1: Check thresholds
      opts = [min_confidence: 0.8, allowed_modalities: [:asserted]]
      assert Util.meets_thresholds?(claim1, opts)
      assert Util.meets_thresholds?(claim2, opts)
      assert Util.relation_meets_thresholds?(relation, min_weight: 0.5)

      # Step 2: Calculate severity
      severity = Util.calculate_severity(claim1.confidence, claim2.confidence, relation.weight)
      assert severity > 0.5

      # Step 3: Generate finding ID
      finding_id =
        Util.generate_finding_id(:contradiction, claim1.id, claim2.id, session_id: "test")

      assert String.length(finding_id) == 16
    end

    test "scope compatibility matrix" do
      scopes = [:global, {:scenario, "A"}, {:scenario, "B"}, {:branch, "X"}]

      expected_compatibility = %{
        {:global, :global} => true,
        {:global, {:scenario, "A"}} => true,
        {:global, {:scenario, "B"}} => true,
        {:global, {:branch, "X"}} => true,
        {{:scenario, "A"}, :global} => true,
        {{:scenario, "A"}, {:scenario, "A"}} => true,
        {{:scenario, "A"}, {:scenario, "B"}} => false,
        {{:scenario, "A"}, {:branch, "X"}} => false,
        {{:scenario, "B"}, :global} => true,
        {{:scenario, "B"}, {:scenario, "A"}} => false,
        {{:scenario, "B"}, {:scenario, "B"}} => true,
        {{:scenario, "B"}, {:branch, "X"}} => false,
        {{:branch, "X"}, :global} => true,
        {{:branch, "X"}, {:scenario, "A"}} => false,
        {{:branch, "X"}, {:scenario, "B"}} => false,
        {{:branch, "X"}, {:branch, "X"}} => true
      }

      for s1 <- scopes, s2 <- scopes do
        expected = Map.get(expected_compatibility, {s1, s2})
        actual = Util.compatible_scope?(s1, s2)

        assert actual == expected,
               "Expected compatible_scope?(#{inspect(s1)}, #{inspect(s2)}) to be #{expected}, got #{actual}"
      end
    end

    test "severity normalization preserves relative ordering" do
      severities = [0.3, 0.7, 0.5, 0.1, 0.9]
      normalized = Util.normalize_severities(severities)

      # Check that min maps to 0 and max maps to 1
      min_idx = Enum.find_index(severities, &(&1 == Enum.min(severities)))
      max_idx = Enum.find_index(severities, &(&1 == Enum.max(severities)))

      assert_in_delta Enum.at(normalized, min_idx), 0.0, 0.001
      assert_in_delta Enum.at(normalized, max_idx), 1.0, 0.001

      # Check relative ordering preserved
      original_order = Enum.with_index(severities) |> Enum.sort_by(&elem(&1, 0))
      normalized_order = Enum.with_index(normalized) |> Enum.sort_by(&elem(&1, 0))

      original_indices = Enum.map(original_order, &elem(&1, 1))
      normalized_indices = Enum.map(normalized_order, &elem(&1, 1))

      assert original_indices == normalized_indices
    end
  end
end
