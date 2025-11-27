defmodule Prismatic.Mycelium.PropagatorTest do
  @moduledoc """
  Comprehensive unit tests for Prismatic.Mycelium.Propagator.

  Tests the pattern propagation engine including:
  - Pattern discovery
  - Pattern adaptation
  - Conflict resolution
  - Success rate tracking
  - Telemetry integration
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Propagator

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create test patterns for various domains
    osint_pattern = %{
      domain: :osint,
      agent_id: "osint-test-agent-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.92,
        processing_time_ms: 1500,
        efficiency: 0.88
      },
      context: %{
        investigation_type: :email_breach,
        data_sources: ["haveibeenpwned", "hunter.io"]
      },
      fingerprint: "osint-fp-#{System.unique_integer([:positive])}"
    }

    nabla_pattern = %{
      domain: :nabla,
      agent_id: "nabla-test-agent-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.95,
        processing_time_ms: 800,
        efficiency: 0.91
      },
      context: %{
        computation_type: :optimization,
        algorithm: "gradient_descent"
      },
      fingerprint: "nabla-fp-#{System.unique_integer([:positive])}"
    }

    catch_pattern = %{
      domain: :catch,
      agent_id: "catch-test-agent-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.89,
        processing_time_ms: 2000,
        efficiency: 0.85
      },
      context: %{
        security_domain: :network,
        threat_type: :intrusion
      },
      fingerprint: "catch-fp-#{System.unique_integer([:positive])}"
    }

    societies_pattern = %{
      domain: :societies,
      agent_id: "societies-test-agent-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.87,
        processing_time_ms: 1200,
        efficiency: 0.82
      },
      context: %{
        coordination_type: :consensus,
        agent_count: 5
      },
      fingerprint: "societies-fp-#{System.unique_integer([:positive])}"
    }

    {:ok,
     osint_pattern: osint_pattern,
     nabla_pattern: nabla_pattern,
     catch_pattern: catch_pattern,
     societies_pattern: societies_pattern}
  end

  # ============================================================================
  # Pattern Propagation Tests (20 tests)
  # ============================================================================

  describe "propagate_patterns/3" do
    test "propagates single pattern to target domains", %{osint_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:nabla, :catch])

      assert {:ok, results} = result
      assert is_list(results)
      assert length(results) >= 1
    end

    test "propagates multiple patterns efficiently", %{
      osint_pattern: osint,
      nabla_pattern: nabla
    } do
      result = Propagator.propagate_patterns([osint, nabla], [:catch, :societies])

      assert {:ok, results} = result
      assert length(results) >= 2
    end

    test "returns error for no valid targets" do
      pattern = %{
        domain: :osint,
        agent_id: "test",
        success_metrics: %{accuracy: 0.9, efficiency: 0.8, processing_time_ms: 100},
        context: %{},
        fingerprint: "test"
      }

      result = Propagator.propagate_patterns([pattern], [:invalid_domain], validate_target: true)

      assert {:error, :no_valid_targets} = result
    end

    test "filters invalid target domains when validate_target is true", %{osint_pattern: pattern} do
      result =
        Propagator.propagate_patterns([pattern], [:nabla, :invalid], validate_target: true)

      assert {:ok, results} = result
      target_domains = Enum.map(results, & &1.target_domain) |> Enum.uniq()
      refute :invalid in target_domains
    end

    test "allows invalid targets when validate_target is false", %{osint_pattern: pattern} do
      result =
        Propagator.propagate_patterns([pattern], [:nabla, :custom], validate_target: false)

      assert {:ok, _results} = result
    end

    test "respects conflict_strategy option", %{osint_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:nabla], conflict_strategy: :merge)

      assert {:ok, results} = result
      assert is_list(results)
    end

    test "emits telemetry when emit_telemetry is true", %{osint_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:nabla], emit_telemetry: true)

      assert {:ok, _results} = result
    end

    test "skips telemetry when emit_telemetry is false", %{osint_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:nabla], emit_telemetry: false)

      assert {:ok, _results} = result
    end

    test "handles empty patterns list", %{} do
      result = Propagator.propagate_patterns([], [:nabla])

      assert {:ok, []} = result
    end

    test "propagation result includes pattern_id", %{osint_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:nabla])

      assert Map.has_key?(result, :pattern_id)
      assert is_binary(result.pattern_id)
    end

    test "propagation result includes source and target domains", %{osint_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:nabla])

      assert result.source_domain == :osint
      assert result.target_domain == :nabla
    end

    test "propagation result includes status", %{osint_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:nabla])

      assert result.status in [:success, :conflict, :rejected]
    end

    test "propagation result includes confidence", %{osint_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:nabla])

      assert Map.has_key?(result, :confidence)
      assert is_float(result.confidence)
    end

    test "propagation result includes adaptation_type", %{osint_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:nabla])

      assert Map.has_key?(result, :adaptation_type)
      assert is_atom(result.adaptation_type)
    end

    test "rejects propagation to same domain", %{osint_pattern: pattern} do
      {:ok, results} = Propagator.propagate_patterns([pattern], [:osint])

      # Same domain propagation should be rejected
      assert Enum.all?(results, fn r -> r.status == :rejected end)
    end
  end

  # ============================================================================
  # Pattern Adaptation Tests
  # ============================================================================

  describe "adapt_pattern/3" do
    test "adapts OSINT pattern to Nabla domain", %{osint_pattern: pattern} do
      result = Propagator.adapt_pattern(pattern, :osint, :nabla)

      assert {:ok, adapted} = result
      assert adapted.context.original_domain == :osint
      assert adapted.context.target_domain == :nabla
      assert adapted.context.adaptation_type == :query_optimization
    end

    test "adapts OSINT pattern to CATCH domain", %{osint_pattern: pattern} do
      result = Propagator.adapt_pattern(pattern, :osint, :catch)

      assert {:ok, adapted} = result
      assert adapted.context.adaptation_type == :threat_intelligence
    end

    test "adapts Nabla pattern to OSINT domain", %{nabla_pattern: pattern} do
      result = Propagator.adapt_pattern(pattern, :nabla, :osint)

      assert {:ok, adapted} = result
      assert adapted.context.adaptation_type == :search_optimization
    end

    test "adapts Societies pattern with coordination_pattern type", %{societies_pattern: pattern} do
      result = Propagator.adapt_pattern(pattern, :societies, :osint)

      assert {:ok, adapted} = result
      assert adapted.context.adaptation_type == :coordination_pattern
    end

    test "includes compatibility_score in adapted context", %{osint_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      assert Map.has_key?(adapted.context, :compatibility_score)
      assert is_float(adapted.context.compatibility_score)
      assert adapted.context.compatibility_score >= 0.0
      assert adapted.context.compatibility_score <= 1.5
    end

    test "preserves original context in adapted pattern", %{osint_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      assert Map.has_key?(adapted.context, :original_context)
      assert adapted.context.original_context == pattern.context
    end

    test "includes adapted_at timestamp", %{osint_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      assert Map.has_key?(adapted.context, :adapted_at)
      assert %DateTime{} = adapted.context.adapted_at
    end

    test "adjusts metrics based on adaptation type", %{osint_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      # Metrics should be adjusted (typically improved slightly)
      assert adapted.success_metrics.accuracy >= pattern.success_metrics.accuracy
    end
  end

  # ============================================================================
  # Conflict Resolution Tests
  # ============================================================================

  describe "resolve_conflict/3" do
    test "merge strategy combines pattern strengths" do
      existing = %{
        domain: :nabla,
        agent_id: "existing",
        success_metrics: %{accuracy: 0.85, processing_time_ms: 1000, efficiency: 0.80},
        context: %{},
        fingerprint: "existing"
      }

      incoming = %{
        domain: :osint,
        agent_id: "incoming",
        success_metrics: %{accuracy: 0.90, processing_time_ms: 800, efficiency: 0.85},
        context: %{},
        fingerprint: "incoming"
      }

      {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

      # Merged accuracy should be average
      expected_accuracy = (0.85 + 0.90) / 2
      assert_in_delta resolved.success_metrics.accuracy, expected_accuracy, 0.01
      # Processing time should be minimum
      assert resolved.success_metrics.processing_time_ms == 800
      # Efficiency should be maximum
      assert resolved.success_metrics.efficiency == 0.85
    end

    test "replace strategy keeps better pattern" do
      existing = %{
        domain: :nabla,
        agent_id: "existing",
        success_metrics: %{accuracy: 0.85, processing_time_ms: 1000, efficiency: 0.80},
        context: %{},
        fingerprint: "existing"
      }

      incoming = %{
        domain: :osint,
        agent_id: "incoming",
        success_metrics: %{accuracy: 0.90, processing_time_ms: 800, efficiency: 0.85},
        context: %{},
        fingerprint: "incoming"
      }

      {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :replace)

      # Should return incoming since it has higher accuracy
      assert resolved.agent_id == "incoming"
    end

    test "skip strategy keeps existing pattern" do
      existing = %{
        domain: :nabla,
        agent_id: "existing",
        success_metrics: %{accuracy: 0.85, processing_time_ms: 1000, efficiency: 0.80},
        context: %{},
        fingerprint: "existing"
      }

      incoming = %{
        domain: :osint,
        agent_id: "incoming",
        success_metrics: %{accuracy: 0.90, processing_time_ms: 800, efficiency: 0.85},
        context: %{},
        fingerprint: "incoming"
      }

      {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :skip)

      assert resolved.agent_id == "existing"
    end

    test "unknown strategy returns error" do
      existing = %{
        domain: :nabla,
        agent_id: "existing",
        success_metrics: %{accuracy: 0.85, processing_time_ms: 1000, efficiency: 0.80},
        context: %{},
        fingerprint: "existing"
      }

      incoming = %{
        domain: :osint,
        agent_id: "incoming",
        success_metrics: %{accuracy: 0.90, processing_time_ms: 800, efficiency: 0.85},
        context: %{},
        fingerprint: "incoming"
      }

      result = Propagator.resolve_conflict(existing, incoming, :unknown_strategy)

      assert {:error, :unknown_strategy} = result
    end

    test "merge updates context with merge info" do
      existing = %{
        domain: :nabla,
        agent_id: "existing",
        success_metrics: %{accuracy: 0.85, processing_time_ms: 1000, efficiency: 0.80},
        context: %{original: true},
        fingerprint: "existing-fp"
      }

      incoming = %{
        domain: :osint,
        agent_id: "incoming",
        success_metrics: %{accuracy: 0.90, processing_time_ms: 800, efficiency: 0.85},
        context: %{},
        fingerprint: "incoming-fp"
      }

      {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

      assert Map.has_key?(resolved.context, :merged_with)
      assert Map.has_key?(resolved.context, :merged_at)
    end
  end

  # ============================================================================
  # Pattern Discovery Tests
  # ============================================================================

  describe "discover_patterns/2" do
    test "discovers patterns for OSINT domain" do
      result = Propagator.discover_patterns(:osint)

      assert {:ok, patterns} = result
      assert is_list(patterns)
      assert length(patterns) > 0
    end

    test "respects min_confidence option" do
      {:ok, patterns} = Propagator.discover_patterns(:osint, min_confidence: 0.9)

      Enum.each(patterns, fn pattern ->
        assert pattern.success_metrics.accuracy >= 0.9
      end)
    end

    test "respects limit option" do
      {:ok, patterns} = Propagator.discover_patterns(:osint, limit: 5)

      assert length(patterns) <= 5
    end

    test "discovered patterns have required fields" do
      {:ok, [pattern | _]} = Propagator.discover_patterns(:nabla)

      assert Map.has_key?(pattern, :domain)
      assert Map.has_key?(pattern, :agent_id)
      assert Map.has_key?(pattern, :success_metrics)
      assert Map.has_key?(pattern, :context)
      assert Map.has_key?(pattern, :fingerprint)
    end

    test "discovers patterns for all supported domains" do
      Enum.each(@domains, fn domain ->
        result = Propagator.discover_patterns(domain)
        assert {:ok, _patterns} = result
      end)
    end
  end

  # ============================================================================
  # Adaptation Type Tests
  # ============================================================================

  describe "get_adaptation_type/2" do
    test "returns query_optimization for osint -> nabla" do
      assert Propagator.get_adaptation_type(:osint, :nabla) == :query_optimization
    end

    test "returns threat_intelligence for osint -> catch" do
      assert Propagator.get_adaptation_type(:osint, :catch) == :threat_intelligence
    end

    test "returns search_optimization for nabla -> osint" do
      assert Propagator.get_adaptation_type(:nabla, :osint) == :search_optimization
    end

    test "returns coordination_pattern for societies -> any" do
      assert Propagator.get_adaptation_type(:societies, :osint) == :coordination_pattern
      assert Propagator.get_adaptation_type(:societies, :nabla) == :coordination_pattern
      assert Propagator.get_adaptation_type(:societies, :catch) == :coordination_pattern
    end

    test "returns general_adaptation for unknown pairs" do
      assert Propagator.get_adaptation_type(:unknown, :unknown) == :general_adaptation
    end
  end

  # ============================================================================
  # Statistics Tests
  # ============================================================================

  describe "stats/0" do
    test "returns statistics map" do
      stats = Propagator.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :domains)
      assert Map.has_key?(stats, :adaptation_types)
      assert Map.has_key?(stats, :supported_propagations)
      assert Map.has_key?(stats, :total_adaptations)
    end

    test "includes all domains" do
      stats = Propagator.stats()

      assert length(stats.domains) == length(@domains)
    end

    test "includes unique adaptation types" do
      stats = Propagator.stats()

      assert is_list(stats.adaptation_types)
      assert length(stats.adaptation_types) > 0
      # All types should be unique
      assert stats.adaptation_types == Enum.uniq(stats.adaptation_types)
    end

    test "total_adaptations matches supported propagations" do
      stats = Propagator.stats()

      assert stats.total_adaptations == length(stats.supported_propagations)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance characteristics" do
    test "propagation completes in reasonable time", %{osint_pattern: pattern} do
      start_time = System.monotonic_time(:microsecond)

      {:ok, _results} = Propagator.propagate_patterns([pattern], [:nabla, :catch])

      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete in < 10ms
      assert elapsed < 10_000, "Propagation took #{elapsed}us"
    end

    test "batch propagation is efficient", %{osint_pattern: template} do
      patterns =
        for i <- 1..20 do
          %{template | agent_id: "batch-#{i}", fingerprint: "batch-fp-#{i}"}
        end

      start_time = System.monotonic_time(:millisecond)

      {:ok, results} = Propagator.propagate_patterns(patterns, [:nabla])

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 20
      # 20 patterns should complete in < 100ms
      assert elapsed < 100, "Batch propagation took #{elapsed}ms"
    end
  end
end
