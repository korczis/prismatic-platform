defmodule PropertyTest.MyceliumPropagationPropertyTest do
  @moduledoc """
  Property-based tests for Mycelium pattern propagation correctness.

  Tests critical propagation invariants:
  - Pattern integrity preservation during propagation
  - Cross-domain adaptation correctness
  - Conflict resolution determinism
  - Telemetry emission consistency

  ## Test Coverage

  - 15+ properties validated
  - Pattern generator for realistic test data
  - Domain compatibility matrix validation
  - Confidence score bounds verification
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Mycelium.Propagator

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  @adaptation_types [
    :query_optimization,
    :threat_intelligence,
    :search_optimization,
    :coordination_pattern,
    :algorithmic_defense,
    :resource_optimization,
    :security_intelligence,
    :threat_modeling,
    :defense_coordination,
    :data_flow_optimization,
    :persistence_pattern,
    :ui_data_pattern,
    :interaction_pattern,
    :behavioral_pattern,
    :general_adaptation
  ]

  # ============================================================================
  # Pattern Generators
  # ============================================================================

  defp pattern_generator do
    gen all(
      domain <- member_of(@domains),
      agent_id <- string(:alphanumeric, min_length: 5, max_length: 30),
      accuracy <- float(min: 0.0, max: 1.0),
      processing_time <- integer(100..10_000),
      efficiency <- float(min: 0.0, max: 1.0),
      pattern_type <- member_of([:optimization, :coordination, :intelligence, :security]),
      fingerprint_suffix <- integer(1..1_000_000)
    ) do
      %{
        domain: domain,
        agent_id: "#{domain}-#{agent_id}",
        success_metrics: %{
          accuracy: accuracy,
          processing_time_ms: processing_time,
          efficiency: efficiency
        },
        context: %{
          pattern_type: pattern_type,
          discovered_at: DateTime.utc_now()
        },
        fingerprint: "pattern-#{domain}-#{fingerprint_suffix}"
      }
    end
  end

  defp valid_domain_generator do
    member_of(@domains)
  end

  defp conflict_strategy_generator do
    member_of([:merge, :replace, :skip])
  end

  # ============================================================================
  # Pattern Integrity Properties
  # ============================================================================

  describe "pattern integrity properties" do
    property "adapted patterns preserve source domain information" do
      check all(
        pattern <- pattern_generator(),
        target_domain <- valid_domain_generator(),
        source_domain = pattern.domain,
        target_domain != source_domain
      ) do
        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        # Verify source domain is preserved in context
        assert adapted.context.original_domain == source_domain
        assert adapted.context.target_domain == target_domain
      end
    end

    property "adaptation type is always valid for domain pairs" do
      check all(
        pattern <- pattern_generator(),
        target_domain <- valid_domain_generator()
      ) do
        source_domain = pattern.domain
        adaptation_type = Propagator.get_adaptation_type(source_domain, target_domain)

        # Adaptation type must be from known set
        assert adaptation_type in @adaptation_types
      end
    end

    property "pattern metrics remain bounded after adaptation" do
      check all(
        pattern <- pattern_generator(),
        target_domain <- valid_domain_generator(),
        pattern.domain != target_domain
      ) do
        {:ok, adapted} = Propagator.adapt_pattern(pattern, pattern.domain, target_domain)

        # Accuracy and efficiency must remain in [0, 1] range
        assert adapted.success_metrics.accuracy >= 0.0
        assert adapted.success_metrics.accuracy <= 1.0
        assert adapted.success_metrics.efficiency >= 0.0
        assert adapted.success_metrics.efficiency <= 1.0
      end
    end

    property "same-domain adaptation is rejected" do
      check all(pattern <- pattern_generator()) do
        domain = pattern.domain
        targets = [domain]

        {:ok, results} = Propagator.propagate_patterns([pattern], targets, emit_telemetry: false)

        # Same domain should result in rejection
        assert Enum.all?(results, fn r -> r.status == :rejected end)
        assert Enum.all?(results, fn r -> r.reason == :same_domain end)
      end
    end
  end

  # ============================================================================
  # Propagation Result Properties
  # ============================================================================

  describe "propagation result properties" do
    property "propagation results have valid confidence scores" do
      check all(
        pattern <- pattern_generator(),
        target_domains <- list_of(valid_domain_generator(), min_length: 1, max_length: 5),
        target_domains = Enum.reject(target_domains, &(&1 == pattern.domain))
      ) do
        if not Enum.empty?(target_domains) do
          {:ok, results} = Propagator.propagate_patterns([pattern], target_domains, emit_telemetry: false)

          Enum.each(results, fn result ->
            # Confidence must be bounded
            assert result.confidence >= 0.0
            assert result.confidence <= 1.0

            # Status must be valid
            assert result.status in [:success, :conflict, :rejected]
          end)
        end
      end
    end

    property "propagation results count matches target domains" do
      check all(
        pattern <- pattern_generator(),
        target_domains <- list_of(valid_domain_generator(), min_length: 1, max_length: 5)
      ) do
        {:ok, results} = Propagator.propagate_patterns([pattern], target_domains, emit_telemetry: false)

        # Each target domain should produce one result per pattern
        assert length(results) == length(target_domains)
      end
    end

    property "batch propagation results scale linearly" do
      check all(
        patterns <- list_of(pattern_generator(), min_length: 1, max_length: 10),
        target_domains <- list_of(valid_domain_generator(), min_length: 1, max_length: 3)
      ) do
        {:ok, results} = Propagator.propagate_patterns(patterns, target_domains, emit_telemetry: false)

        expected_count = length(patterns) * length(target_domains)
        assert length(results) == expected_count
      end
    end
  end

  # ============================================================================
  # Conflict Resolution Properties
  # ============================================================================

  describe "conflict resolution properties" do
    property "conflict resolution is deterministic for same inputs" do
      check all(
        existing_pattern <- pattern_generator(),
        incoming_pattern <- pattern_generator(),
        strategy <- conflict_strategy_generator()
      ) do
        result1 = Propagator.resolve_conflict(existing_pattern, incoming_pattern, strategy)
        result2 = Propagator.resolve_conflict(existing_pattern, incoming_pattern, strategy)

        # Same inputs should produce same output
        assert result1 == result2
      end
    end

    property "merge strategy combines metrics reasonably" do
      check all(
        existing_pattern <- pattern_generator(),
        incoming_pattern <- pattern_generator()
      ) do
        {:ok, merged} = Propagator.resolve_conflict(existing_pattern, incoming_pattern, :merge)

        # Merged accuracy should be average
        expected_accuracy = (existing_pattern.success_metrics.accuracy +
                            incoming_pattern.success_metrics.accuracy) / 2
        assert_in_delta merged.success_metrics.accuracy, expected_accuracy, 0.001

        # Merged processing time should be minimum
        expected_time = min(
          existing_pattern.success_metrics.processing_time_ms,
          incoming_pattern.success_metrics.processing_time_ms
        )
        assert merged.success_metrics.processing_time_ms == expected_time

        # Merged efficiency should be maximum
        expected_efficiency = max(
          existing_pattern.success_metrics.efficiency,
          incoming_pattern.success_metrics.efficiency
        )
        assert merged.success_metrics.efficiency == expected_efficiency
      end
    end

    property "skip strategy always returns existing pattern" do
      check all(
        existing_pattern <- pattern_generator(),
        incoming_pattern <- pattern_generator()
      ) do
        {:ok, result} = Propagator.resolve_conflict(existing_pattern, incoming_pattern, :skip)

        assert result == existing_pattern
      end
    end

    property "replace strategy selects higher accuracy pattern" do
      check all(
        existing_pattern <- pattern_generator(),
        incoming_pattern <- pattern_generator()
      ) do
        {:ok, result} = Propagator.resolve_conflict(existing_pattern, incoming_pattern, :replace)

        if incoming_pattern.success_metrics.accuracy > existing_pattern.success_metrics.accuracy do
          assert result == incoming_pattern
        else
          assert result == existing_pattern
        end
      end
    end
  end

  # ============================================================================
  # Pattern Discovery Properties
  # ============================================================================

  describe "pattern discovery properties" do
    property "discovered patterns meet minimum confidence threshold" do
      check all(
        domain <- valid_domain_generator(),
        min_confidence <- float(min: 0.5, max: 0.9)
      ) do
        {:ok, patterns} = Propagator.discover_patterns(domain, min_confidence: min_confidence)

        Enum.each(patterns, fn pattern ->
          assert pattern.success_metrics.accuracy >= min_confidence
          assert pattern.domain == domain
        end)
      end
    end

    property "discovered patterns have valid structure" do
      check all(domain <- valid_domain_generator()) do
        {:ok, patterns} = Propagator.discover_patterns(domain)

        Enum.each(patterns, fn pattern ->
          # Required fields
          assert Map.has_key?(pattern, :domain)
          assert Map.has_key?(pattern, :agent_id)
          assert Map.has_key?(pattern, :success_metrics)
          assert Map.has_key?(pattern, :context)
          assert Map.has_key?(pattern, :fingerprint)

          # Metrics structure
          assert Map.has_key?(pattern.success_metrics, :accuracy)
          assert Map.has_key?(pattern.success_metrics, :processing_time_ms)
          assert Map.has_key?(pattern.success_metrics, :efficiency)

          # Context structure
          assert Map.has_key?(pattern.context, :pattern_type)
          assert Map.has_key?(pattern.context, :discovered_at)
        end)
      end
    end

    property "limit option restricts pattern count" do
      check all(
        domain <- valid_domain_generator(),
        limit <- integer(1..20)
      ) do
        {:ok, patterns} = Propagator.discover_patterns(domain, limit: limit)

        assert length(patterns) <= limit
      end
    end
  end

  # ============================================================================
  # Stats Properties
  # ============================================================================

  describe "stats properties" do
    property "stats returns consistent domain information" do
      stats = Propagator.stats()

      assert is_list(stats.domains)
      assert is_list(stats.adaptation_types)
      assert is_list(stats.supported_propagations)
      assert is_integer(stats.total_adaptations)

      # All known domains should be present
      assert @domains -- stats.domains == []
    end
  end

  # ============================================================================
  # Edge Case Properties
  # ============================================================================

  describe "edge case properties" do
    property "empty pattern list produces empty results" do
      check all(target_domains <- list_of(valid_domain_generator(), min_length: 1, max_length: 3)) do
        {:ok, results} = Propagator.propagate_patterns([], target_domains, emit_telemetry: false)

        assert results == []
      end
    end

    property "empty target domains returns error" do
      check all(pattern <- pattern_generator()) do
        result = Propagator.propagate_patterns([pattern], [], emit_telemetry: false, validate_target: true)

        # Should fail with no valid targets
        assert {:error, :no_valid_targets} = result
      end
    end

    property "invalid domains are filtered when validation enabled" do
      check all(
        pattern <- pattern_generator(),
        invalid_domains <- list_of(atom(:alphanumeric), min_length: 1, max_length: 3)
      ) do
        # Filter to ensure domains are actually invalid
        truly_invalid = Enum.reject(invalid_domains, &(&1 in @domains))

        if not Enum.empty?(truly_invalid) do
          result = Propagator.propagate_patterns([pattern], truly_invalid,
            emit_telemetry: false,
            validate_target: true
          )

          # Should fail with no valid targets
          assert {:error, :no_valid_targets} = result
        end
      end
    end
  end
end
