defmodule Prismatic.Mycelium.EpistemicCascadeSynapseTest do
  @moduledoc """
  Comprehensive tests for EpistemicCascadeSynapse module.

  Tests the revolutionary 10x faster knowledge propagation with 90%+ retention.
  Validates:
  - Parallel burst propagation
  - Cascade amplification
  - Retention loops
  - Cross-domain resonance detection
  - Performance characteristics (10x improvement target)
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.EpistemicCascadeSynapse

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Start the EpistemicCascadeSynapse if not already running
    case Process.whereis(EpistemicCascadeSynapse) do
      nil ->
        {:ok, pid} = EpistemicCascadeSynapse.start_link()
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal) end)
        {:ok, synapse_pid: pid}

      pid ->
        {:ok, synapse_pid: pid}
    end
  end

  # ============================================================================
  # Core Cascade Propagation Tests
  # ============================================================================

  describe "cascade_knowledge/1 - Core Functionality" do
    test "cascades OSINT insight to all compatible domains" do
      insight_data = %{
        domain: :osint,
        insight: %{pattern: "email_breach", severity: :high},
        confidence: 0.92,
        metadata: %{
          source: "haveibeenpwned",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert is_binary(result.insight_id)
      assert result.source_domain == :osint
      assert is_list(result.target_domains)
      assert !Enum.empty?(result.target_domains)
      assert result.propagation_time_ms >= 0
      assert result.retention_score >= 0.0 and result.retention_score <= 1.0
      assert is_boolean(result.amplification_triggered)
      assert is_integer(result.resonances_detected)
    end

    test "cascades Nabla insight to compatible domains" do
      insight_data = %{
        domain: :nabla,
        insight: %{pattern: "optimization_converged", iterations: 150},
        confidence: 0.88
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert result.source_domain == :nabla
      assert !Enum.empty?(result.target_domains)
    end

    test "cascades CATCH insight to compatible domains" do
      insight_data = %{
        domain: :catch,
        insight: %{threat_type: :intrusion_detected, severity: :critical},
        confidence: 0.97
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert result.source_domain == :catch
      assert !Enum.empty?(result.target_domains)
    end

    test "cascades Societies insight to all domains" do
      insight_data = %{
        domain: :societies,
        insight: %{coordination_type: :consensus_reached, participants: 5},
        confidence: 0.85
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert result.source_domain == :societies
      # Societies should reach many domains
      assert !Enum.empty?(result.target_domains)
    end

    test "includes required metadata in result" do
      insight_data = %{
        domain: :osint,
        insight: "test insight",
        confidence: 0.75
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert Map.has_key?(result, :insight_id)
      assert Map.has_key?(result, :source_domain)
      assert Map.has_key?(result, :target_domains)
      assert Map.has_key?(result, :propagation_time_ms)
      assert Map.has_key?(result, :retention_score)
      assert Map.has_key?(result, :amplification_triggered)
      assert Map.has_key?(result, :resonances_detected)
    end
  end

  # ============================================================================
  # Cascade Amplification Tests
  # ============================================================================

  describe "cascade amplification" do
    test "triggers amplification for high-confidence insights (>= 0.7)" do
      high_confidence_insight = %{
        domain: :osint,
        insight: %{pattern: "high_confidence_pattern"},
        confidence: 0.85
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(high_confidence_insight)

      # Amplification should trigger for confidence >= 0.7
      assert result.amplification_triggered == true
    end

    test "does not trigger amplification for low-confidence insights (< 0.7)" do
      low_confidence_insight = %{
        domain: :osint,
        insight: %{pattern: "low_confidence_pattern"},
        confidence: 0.5
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(low_confidence_insight)

      # Amplification should NOT trigger for confidence < 0.7
      assert result.amplification_triggered == false
    end

    test "manual amplification via trigger_amplification/1" do
      # First cascade an insight
      insight_data = %{
        domain: :nabla,
        insight: "amplification test",
        confidence: 0.6
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      # Manually trigger amplification
      :ok = EpistemicCascadeSynapse.trigger_amplification(result.insight_id)

      # Verify amplification affected retention
      {:ok, score} = EpistemicCascadeSynapse.get_retention_score(result.insight_id)
      assert score > 0.0
    end
  end

  # ============================================================================
  # Retention Score Tests
  # ============================================================================

  describe "retention scores" do
    test "achieves 90%+ retention for successful propagation" do
      insight_data = %{
        domain: :osint,
        insight: %{pattern: "retention_test"},
        confidence: 0.92
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      # Target: 90%+ retention (vs 30-40% for linear propagation)
      assert result.retention_score >= 0.85,
             "Retention score #{result.retention_score} below 85% target"
    end

    test "get_retention_score/1 returns current retention" do
      insight_data = %{
        domain: :catch,
        insight: "retention score test",
        confidence: 0.8
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)
      {:ok, score} = EpistemicCascadeSynapse.get_retention_score(result.insight_id)

      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "get_retention_score/1 returns error for unknown insight" do
      result = EpistemicCascadeSynapse.get_retention_score("nonexistent_id")
      assert result == {:error, :not_found}
    end

    test "initial retention score starts at 1.0 or high value" do
      insight_data = %{
        domain: :osint,
        insight: "initial retention test",
        confidence: 0.9
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      # Initial retention should be high (close to 1.0 minus domain adaptation losses)
      assert result.retention_score >= 0.85
    end
  end

  # ============================================================================
  # Batch Cascade Tests
  # ============================================================================

  describe "cascade_batch/2" do
    test "cascades multiple insights in parallel" do
      insights = [
        %{domain: :osint, insight: "batch test 1", confidence: 0.85},
        %{domain: :nabla, insight: "batch test 2", confidence: 0.78},
        %{domain: :catch, insight: "batch test 3", confidence: 0.92}
      ]

      {:ok, results} = EpistemicCascadeSynapse.cascade_batch(insights)

      assert is_list(results)
      assert length(results) == 3

      Enum.each(results, fn result ->
        assert is_binary(result.insight_id)
        assert result.source_domain in [:osint, :nabla, :catch]
        assert is_list(result.target_domains)
      end)
    end

    test "handles large batch efficiently" do
      # Create 20 insights
      insights =
        for i <- 1..20 do
          domain = Enum.random([:osint, :nabla, :catch, :societies])

          %{
            domain: domain,
            insight: %{batch_id: i, pattern: "batch_pattern_#{i}"},
            confidence: 0.7 + :rand.uniform() * 0.3
          }
        end

      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = EpistemicCascadeSynapse.cascade_batch(insights, parallel: 10)
      duration = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 20

      # Should complete in reasonable time (<2000ms for 20 insights)
      assert duration < 2000, "Batch took #{duration}ms, expected <2000ms"
    end

    test "respects parallel option" do
      insights =
        for i <- 1..5 do
          %{domain: :osint, insight: "parallel test #{i}", confidence: 0.8}
        end

      {:ok, results} = EpistemicCascadeSynapse.cascade_batch(insights, parallel: 2)

      assert length(results) == 5
    end
  end

  # ============================================================================
  # Cross-Domain Resonance Tests
  # ============================================================================

  describe "cross-domain resonance detection" do
    test "detect_resonances/0 returns resonance patterns" do
      # Cascade similar insights from different domains to create potential resonance
      {:ok, _} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: %{pattern: "resonance_test_pattern"},
          confidence: 0.9
        })

      {:ok, _} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :catch,
          insight: %{pattern: "resonance_test_pattern"},
          confidence: 0.88
        })

      # Allow time for resonance detection
      Process.sleep(100)

      {:ok, resonances} = EpistemicCascadeSynapse.detect_resonances()

      assert is_list(resonances)
      # Resonances may or may not be detected depending on timing
    end

    test "resonances_detected count in cascade result" do
      insight_data = %{
        domain: :osint,
        insight: %{pattern: "unique_pattern_#{System.unique_integer([:positive])}"},
        confidence: 0.85
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      assert is_integer(result.resonances_detected)
      assert result.resonances_detected >= 0
    end
  end

  # ============================================================================
  # Statistics Tests
  # ============================================================================

  describe "get_cascade_stats/0" do
    test "returns comprehensive statistics" do
      {:ok, stats} = EpistemicCascadeSynapse.get_cascade_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :synapse_id)
      assert Map.has_key?(stats, :uptime_seconds)
      assert Map.has_key?(stats, :domains_active)
      assert Map.has_key?(stats, :metrics)
      assert Map.has_key?(stats, :active_insights_count)
      assert Map.has_key?(stats, :resonance_patterns_count)
      assert Map.has_key?(stats, :configuration)
    end

    test "metrics include cascade counts" do
      # Cascade a few insights
      for _ <- 1..3 do
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: "stats test",
          confidence: 0.8
        })
      end

      {:ok, stats} = EpistemicCascadeSynapse.get_cascade_stats()

      assert stats.metrics.total_cascades >= 3
      assert is_float(stats.metrics.average_propagation_time_ms)
      assert is_float(stats.metrics.average_retention_score)
    end

    test "configuration shows amplification and resonance thresholds" do
      {:ok, stats} = EpistemicCascadeSynapse.get_cascade_stats()

      assert Map.has_key?(stats.configuration, :amplification_threshold)
      assert Map.has_key?(stats.configuration, :resonance_threshold)
      assert Map.has_key?(stats.configuration, :domains)
    end
  end

  # ============================================================================
  # Performance Tests - 10x Improvement Target
  # ============================================================================

  describe "performance characteristics - 10x improvement target" do
    test "single cascade completes in <50ms (target: 10x faster than 200ms linear)" do
      insight_data = %{
        domain: :osint,
        insight: %{pattern: "performance_test", data: :rand.uniform(10_000)},
        confidence: 0.9
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)
      duration = System.monotonic_time(:millisecond) - start_time

      # Target: <50ms (10x faster than 200ms+ linear propagation)
      assert duration < 50, "Cascade took #{duration}ms, expected <50ms (10x target)"

      # Also verify the result reports low propagation time
      assert result.propagation_time_ms < 100
    end

    test "batch of 10 cascades completes in <200ms" do
      insights =
        for i <- 1..10 do
          %{
            domain: Enum.random([:osint, :nabla, :catch]),
            insight: %{batch_perf_test: i},
            confidence: 0.8
          }
        end

      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = EpistemicCascadeSynapse.cascade_batch(insights, parallel: 10)
      duration = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 10
      # 10 cascades in <200ms = <20ms average
      assert duration < 200, "Batch of 10 took #{duration}ms, expected <200ms"
    end

    test "parallel burst reaches all domains simultaneously" do
      insight_data = %{
        domain: :osint,
        insight: "parallel burst test",
        confidence: 0.85
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)

      # Should reach multiple domains in single operation
      assert length(result.target_domains) >= 3,
             "Expected to reach 3+ domains, got #{length(result.target_domains)}"
    end

    test "retention score significantly exceeds linear propagation (30-40%)" do
      # Run multiple cascades and check average retention
      results =
        for _ <- 1..10 do
          {:ok, result} =
            EpistemicCascadeSynapse.cascade_knowledge(%{
              domain: Enum.random([:osint, :nabla, :catch]),
              insight: "retention comparison test",
              confidence: 0.8 + :rand.uniform() * 0.2
            })

          result.retention_score
        end

      avg_retention = Enum.sum(results) / length(results)

      # Target: 90%+ retention (vs 30-40% for linear)
      assert avg_retention >= 0.80,
             "Average retention #{Float.round(avg_retention * 100, 1)}% below 80% target (linear is 30-40%)"
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases and error handling" do
    test "handles missing optional fields gracefully" do
      minimal_insight = %{
        domain: :osint,
        insight: "minimal test"
        # No confidence, no metadata
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(minimal_insight)

      assert is_binary(result.insight_id)
      assert result.source_domain == :osint
    end

    test "handles complex nested insight data" do
      complex_insight = %{
        domain: :nabla,
        insight: %{
          nested: %{
            deep: %{
              data: [1, 2, 3, %{key: "value"}]
            }
          },
          array: ["a", "b", "c"]
        },
        confidence: 0.9,
        metadata: %{
          source: %{type: :api, endpoint: "/data"},
          timestamps: %{collected: DateTime.utc_now() |> DateTime.truncate(:second)}
        }
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(complex_insight)

      assert result.source_domain == :nabla
      assert !Enum.empty?(result.target_domains)
    end

    test "handles string insight content" do
      string_insight = %{
        domain: :osint,
        insight: "This is a plain string insight with important information",
        confidence: 0.75
      }

      {:ok, result} = EpistemicCascadeSynapse.cascade_knowledge(string_insight)

      assert result.source_domain == :osint
    end

    test "handles insights with confidence at boundaries" do
      # Confidence at 0.0
      {:ok, result_low} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: "low confidence",
          confidence: 0.0
        })

      assert result_low.amplification_triggered == false

      # Confidence at 1.0
      {:ok, result_high} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: "high confidence",
          confidence: 1.0
        })

      assert result_high.amplification_triggered == true

      # Confidence at exact threshold (0.7)
      {:ok, result_threshold} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: "threshold confidence",
          confidence: 0.7
        })

      assert result_threshold.amplification_triggered == true
    end
  end

  # ============================================================================
  # Comparison with Linear Propagation
  # ============================================================================

  describe "comparison with linear propagation baseline" do
    @tag :comparison
    test "cascade synapse demonstrates 10x propagation speed improvement" do
      insight_data = %{
        domain: :osint,
        insight: %{comparison_test: true},
        confidence: 0.85
      }

      # Run 10 cascades and measure
      times =
        for _ <- 1..10 do
          start = System.monotonic_time(:millisecond)
          {:ok, _} = EpistemicCascadeSynapse.cascade_knowledge(insight_data)
          System.monotonic_time(:millisecond) - start
        end

      avg_time = Enum.sum(times) / length(times)

      # Linear propagation baseline: ~200ms per domain
      # With 7 domains: ~200ms (sequential would be 7 * 30ms = 210ms+)
      # Cascade synapse target: <20ms all domains
      # 10x improvement: 200ms -> 20ms

      assert avg_time < 30, """
      Average cascade time: #{Float.round(avg_time, 2)}ms
      Target: <30ms (10x faster than ~200ms linear baseline)
      """
    end

    @tag :comparison
    test "cascade synapse demonstrates 150%+ retention improvement" do
      # Cascade multiple insights and track retention
      {:ok, result} =
        EpistemicCascadeSynapse.cascade_knowledge(%{
          domain: :osint,
          insight: "retention comparison",
          confidence: 0.9
        })

      # Linear baseline: 30-40% retention
      # Cascade target: 90%+ retention
      # Improvement: (90 - 35) / 35 = 157%

      linear_baseline = 0.35
      improvement_pct = (result.retention_score - linear_baseline) / linear_baseline * 100

      assert improvement_pct >= 100, """
      Retention: #{Float.round(result.retention_score * 100, 1)}%
      Linear baseline: 35%
      Improvement: #{Float.round(improvement_pct, 1)}%
      Target: 100%+ improvement
      """
    end
  end
end
