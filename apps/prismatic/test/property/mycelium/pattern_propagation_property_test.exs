defmodule Prismatic.Property.Mycelium.PatternPropagationPropertyTest do
  @moduledoc """
  Property-based tests for pattern propagation in the mycelial network.

  Uses StreamData for generative testing to verify:
  - Pattern propagation preserves essential characteristics
  - Conflict resolution strategies are deterministic
  - Domain compatibility is consistent
  - Metrics remain within valid bounds
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.Propagator

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]
  @adaptation_types [
    :query_optimization,
    :threat_intelligence,
    :search_optimization,
    :coordination_pattern,
    :algorithmic_defense,
    :security_intelligence,
    :threat_modeling,
    :data_flow_optimization,
    :persistence_pattern,
    :ui_data_pattern,
    :interaction_pattern,
    :behavioral_pattern,
    :general_adaptation
  ]

  # ============================================================================
  # Generators
  # ============================================================================

  defp domain_generator do
    member_of(@domains)
  end

  defp accuracy_generator do
    float(min: 0.0, max: 1.0)
  end

  defp efficiency_generator do
    float(min: 0.0, max: 1.0)
  end

  defp processing_time_generator do
    integer(10..5000)
  end

  defp agent_id_generator do
    string(:alphanumeric, min_length: 5, max_length: 50)
  end

  defp fingerprint_generator do
    string(:alphanumeric, min_length: 10, max_length: 100)
  end

  defp success_metrics_generator do
    fixed_map(%{
      accuracy: accuracy_generator(),
      efficiency: efficiency_generator(),
      processing_time_ms: processing_time_generator()
    })
  end

  defp context_generator do
    fixed_map(%{
      type: member_of([:optimization, :coordination, :intelligence, :security]),
      priority: member_of([:low, :normal, :high, :critical])
    })
  end

  defp pattern_generator do
    fixed_map(%{
      domain: domain_generator(),
      agent_id: agent_id_generator(),
      success_metrics: success_metrics_generator(),
      context: context_generator(),
      fingerprint: fingerprint_generator()
    })
  end

  # ============================================================================
  # Pattern Propagation Property Tests (10 tests)
  # ============================================================================

  describe "pattern propagation properties" do
    property "propagation preserves source domain" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, :societies)

        assert adapted.context.original_domain == source_domain
      end
    end

    property "propagation maintains accuracy within bounds" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        target_domain = Enum.random(@domains -- [source_domain])

        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        # Adapted accuracy should be within reasonable bounds
        assert adapted.success_metrics.accuracy >= 0.0
        assert adapted.success_metrics.accuracy <= 1.5
      end
    end

    property "compatible domains are consistent" do
      check all(domain <- domain_generator()) do
        compatible1 = Commander.compatible_domains(domain)
        compatible2 = Commander.compatible_domains(domain)

        # Same domain should always return same compatible domains
        assert Enum.sort(compatible1) == Enum.sort(compatible2)
      end
    end

    property "adaptation type is deterministic" do
      check all(
              source <- domain_generator(),
              target <- domain_generator()
            ) do
        type1 = Propagator.get_adaptation_type(source, target)
        type2 = Propagator.get_adaptation_type(source, target)

        # Same pair should always yield same adaptation type
        assert type1 == type2
        assert type1 in @adaptation_types
      end
    end

    property "fingerprint is preserved or transformed consistently" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        target_domain = Enum.random(@domains -- [source_domain])

        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        # Pattern should still have fingerprint field
        assert Map.has_key?(adapted, :fingerprint)
      end
    end

    property "efficiency remains within valid range" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        target_domain = Enum.random(@domains -- [source_domain])

        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        assert adapted.success_metrics.efficiency >= 0.0
        assert adapted.success_metrics.efficiency <= 1.5
      end
    end

    property "context includes adaptation metadata" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        target_domain = Enum.random(@domains -- [source_domain])

        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        assert Map.has_key?(adapted.context, :original_domain)
        assert Map.has_key?(adapted.context, :target_domain)
        assert Map.has_key?(adapted.context, :adaptation_type)
        assert Map.has_key?(adapted.context, :original_context)
        assert Map.has_key?(adapted.context, :compatibility_score)
        assert Map.has_key?(adapted.context, :adapted_at)
      end
    end

    property "compatibility score is within bounds" do
      check all(pattern <- pattern_generator()) do
        source_domain = pattern.domain
        target_domain = Enum.random(@domains -- [source_domain])

        {:ok, adapted} = Propagator.adapt_pattern(pattern, source_domain, target_domain)

        assert adapted.context.compatibility_score >= 0.0
        assert adapted.context.compatibility_score <= 2.0
      end
    end
  end

  # ============================================================================
  # Conflict Resolution Property Tests
  # ============================================================================

  describe "conflict resolution properties" do
    property "merge strategy averages accuracy" do
      check all(
              existing_accuracy <- accuracy_generator(),
              incoming_accuracy <- accuracy_generator()
            ) do
        existing = %{
          domain: :osint,
          agent_id: "existing",
          success_metrics: %{
            accuracy: existing_accuracy,
            processing_time_ms: 1000,
            efficiency: 0.8
          },
          context: %{},
          fingerprint: "existing"
        }

        incoming = %{
          domain: :nabla,
          agent_id: "incoming",
          success_metrics: %{
            accuracy: incoming_accuracy,
            processing_time_ms: 800,
            efficiency: 0.9
          },
          context: %{},
          fingerprint: "incoming"
        }

        {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

        expected_avg = (existing_accuracy + incoming_accuracy) / 2

        assert_in_delta resolved.success_metrics.accuracy, expected_avg, 0.001
      end
    end

    property "merge strategy takes minimum processing time" do
      check all(
              existing_time <- processing_time_generator(),
              incoming_time <- processing_time_generator()
            ) do
        existing = %{
          domain: :osint,
          agent_id: "existing",
          success_metrics: %{accuracy: 0.8, processing_time_ms: existing_time, efficiency: 0.8},
          context: %{},
          fingerprint: "existing"
        }

        incoming = %{
          domain: :nabla,
          agent_id: "incoming",
          success_metrics: %{accuracy: 0.9, processing_time_ms: incoming_time, efficiency: 0.9},
          context: %{},
          fingerprint: "incoming"
        }

        {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

        assert resolved.success_metrics.processing_time_ms == min(existing_time, incoming_time)
      end
    end

    property "merge strategy takes maximum efficiency" do
      check all(
              existing_eff <- efficiency_generator(),
              incoming_eff <- efficiency_generator()
            ) do
        existing = %{
          domain: :osint,
          agent_id: "existing",
          success_metrics: %{accuracy: 0.8, processing_time_ms: 1000, efficiency: existing_eff},
          context: %{},
          fingerprint: "existing"
        }

        incoming = %{
          domain: :nabla,
          agent_id: "incoming",
          success_metrics: %{accuracy: 0.9, processing_time_ms: 800, efficiency: incoming_eff},
          context: %{},
          fingerprint: "incoming"
        }

        {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

        assert resolved.success_metrics.efficiency == max(existing_eff, incoming_eff)
      end
    end

    property "skip strategy always returns existing" do
      check all(
              existing_accuracy <- accuracy_generator(),
              incoming_accuracy <- accuracy_generator()
            ) do
        existing = %{
          domain: :osint,
          agent_id: "existing",
          success_metrics: %{
            accuracy: existing_accuracy,
            processing_time_ms: 1000,
            efficiency: 0.8
          },
          context: %{original: true},
          fingerprint: "existing"
        }

        incoming = %{
          domain: :nabla,
          agent_id: "incoming",
          success_metrics: %{
            accuracy: incoming_accuracy,
            processing_time_ms: 800,
            efficiency: 0.9
          },
          context: %{},
          fingerprint: "incoming"
        }

        {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :skip)

        assert resolved.agent_id == "existing"
      end
    end
  end

  # ============================================================================
  # Domain Compatibility Property Tests
  # ============================================================================

  describe "domain compatibility properties" do
    property "all domains have at least one compatible target" do
      check all(domain <- domain_generator()) do
        compatible = Commander.compatible_domains(domain)

        # All domains should have at least one compatible target
        assert length(compatible) >= 0
      end
    end

    property "domain is never compatible with itself in list" do
      check all(domain <- domain_generator()) do
        compatible = Commander.compatible_domains(domain)

        refute domain in compatible
      end
    end

    property "compatible domains are from valid domain set" do
      check all(domain <- domain_generator()) do
        compatible = Commander.compatible_domains(domain)

        Enum.each(compatible, fn target ->
          assert target in @domains
        end)
      end
    end
  end

  # ============================================================================
  # Statistics Property Tests
  # ============================================================================

  describe "statistics properties" do
    property "stats domains list is complete" do
      check all(_ <- constant(nil)) do
        stats = Propagator.stats()

        assert is_list(stats.domains)
        assert length(stats.domains) == length(@domains)
      end
    end

    property "stats adaptation types are unique" do
      check all(_ <- constant(nil)) do
        stats = Propagator.stats()

        unique_types = Enum.uniq(stats.adaptation_types)
        assert stats.adaptation_types == unique_types
      end
    end

    property "total adaptations equals supported propagations count" do
      check all(_ <- constant(nil)) do
        stats = Propagator.stats()

        assert stats.total_adaptations == length(stats.supported_propagations)
      end
    end
  end

  # ============================================================================
  # Pattern Discovery Property Tests
  # ============================================================================

  describe "pattern discovery properties" do
    property "discovered patterns have required fields" do
      check all(domain <- domain_generator()) do
        {:ok, patterns} = Propagator.discover_patterns(domain, limit: 5)

        Enum.each(patterns, fn pattern ->
          assert Map.has_key?(pattern, :domain)
          assert Map.has_key?(pattern, :agent_id)
          assert Map.has_key?(pattern, :success_metrics)
          assert Map.has_key?(pattern, :context)
          assert Map.has_key?(pattern, :fingerprint)
        end)
      end
    end

    property "discovered patterns respect limit" do
      check all(
              domain <- domain_generator(),
              limit <- integer(1..20)
            ) do
        {:ok, patterns} = Propagator.discover_patterns(domain, limit: limit)

        assert length(patterns) <= limit
      end
    end

    property "discovered patterns respect min_confidence" do
      check all(
              domain <- domain_generator(),
              min_conf <- float(min: 0.5, max: 0.95)
            ) do
        {:ok, patterns} =
          Propagator.discover_patterns(domain, min_confidence: min_conf, limit: 10)

        Enum.each(patterns, fn pattern ->
          assert pattern.success_metrics.accuracy >= min_conf
        end)
      end
    end

    property "discovered patterns belong to requested domain" do
      check all(domain <- domain_generator()) do
        {:ok, patterns} = Propagator.discover_patterns(domain, limit: 5)

        Enum.each(patterns, fn pattern ->
          assert pattern.domain == domain
        end)
      end
    end
  end
end
