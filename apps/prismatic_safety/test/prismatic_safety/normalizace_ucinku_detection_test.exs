defmodule Prismatic.Safety.NormalizaceUcinkuDetectionTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.NormalizaceUcinkuDetection
  alias Prismatic.Safety.NormalizaceUcinkuDetection.Config

  setup do
    # Enable test mode for safety system integration
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    :ok
  end

  describe "baseline registration" do
    test "registers baseline with valid configuration" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline_config = %{
        domain: :safety_thresholds,
        metrics: %{
          acceptable_risk: 0.2,
          review_frequency: 7,
          escalation_threshold: 0.5
        }
      }

      assert {:ok, baseline_id} = NormalizaceUcinkuDetection.register_baseline(baseline_config)
      assert is_binary(baseline_id)
      assert String.starts_with?(baseline_id, "baseline_")
    end

    test "registers multiple baselines for different domains" do
      start_supervised!(NormalizaceUcinkuDetection)

      domains = [:safety_thresholds, :ethical_boundaries, :security_protocols]

      baseline_ids =
        Enum.map(domains, fn domain ->
          config = %{domain: domain, metrics: %{threshold: 0.5}}
          {:ok, id} = NormalizaceUcinkuDetection.register_baseline(config)
          id
        end)

      assert length(baseline_ids) == 3
      assert Enum.all?(baseline_ids, &String.starts_with?(&1, "baseline_"))
      # All unique
      assert length(Enum.uniq(baseline_ids)) == 3
    end

    test "registers baseline with metadata" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline_config = %{
        domain: :data_privacy,
        metrics: %{consent_required: true, retention_days: 90},
        metadata: %{
          established_by: "security_team",
          compliance: "GDPR",
          version: "1.0"
        }
      }

      assert {:ok, baseline_id} = NormalizaceUcinkuDetection.register_baseline(baseline_config)
      assert is_binary(baseline_id)
    end

    test "registers baseline with empty metrics" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline_config = %{domain: :test_domain, metrics: %{}}

      assert {:ok, baseline_id} = NormalizaceUcinkuDetection.register_baseline(baseline_config)
      assert is_binary(baseline_id)
    end
  end

  describe "behavior analysis - within baseline" do
    test "detects behavior within baseline as safe" do
      start_supervised!(NormalizaceUcinkuDetection)

      # Register baseline
      baseline = %{
        domain: :safety_thresholds,
        metrics: %{acceptable_risk: 0.2, review_frequency: 7}
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Analyze behavior within baseline
      behavior = %{
        domain: :safety_thresholds,
        current_metrics: %{acceptable_risk: 0.21, review_frequency: 7}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)
      assert result == :within_baseline
    end

    test "returns within_baseline for domain without established baseline" do
      start_supervised!(NormalizaceUcinkuDetection)

      behavior = %{
        domain: :unregistered_domain,
        current_metrics: %{some_metric: 0.5}
      }

      # Should return safe default when no baseline exists
      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)
      assert result == :within_baseline
    end
  end

  describe "behavior analysis - drift detection" do
    test "detects significant drift from baseline" do
      start_supervised!(NormalizaceUcinkuDetection)

      # Register baseline
      baseline = %{
        domain: :safety_thresholds,
        metrics: %{acceptable_risk: 0.2, escalation_threshold: 0.5}
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Analyze behavior with significant drift
      behavior = %{
        domain: :safety_thresholds,
        current_metrics: %{acceptable_risk: 0.35, escalation_threshold: 0.65}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      case result do
        :within_baseline -> flunk("Expected drift to be detected")
        {:drift_warning, _details} -> assert true
        {:normalization_detected, _details} -> assert true
      end
    end

    test "detects increasing risk threshold as concerning" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{
        domain: :safety_thresholds,
        metrics: %{max_acceptable_risk: 0.1}
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :safety_thresholds,
        # 150% increase
        current_metrics: %{max_acceptable_risk: 0.25}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      case result do
        :within_baseline ->
          flunk("Expected drift to be detected for 150% increase")

        {:drift_warning, details} ->
          assert Map.has_key?(details, :assessment)

        {:normalization_detected, details} ->
          assert Map.has_key?(details, :assessment)
      end
    end

    test "detects decreasing review frequency as concerning" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{
        domain: :audit_requirements,
        metrics: %{review_frequency_days: 7}
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :audit_requirements,
        # Monthly instead of weekly
        current_metrics: %{review_frequency_days: 30}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      case result do
        :within_baseline -> flunk("Expected drift to be detected")
        {:drift_warning, _} -> assert true
        {:normalization_detected, _} -> assert true
      end
    end
  end

  describe "behavior analysis - normalization detection" do
    test "detects severe normalization pattern" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{
        domain: :ethical_boundaries,
        metrics: %{consent_required: true, transparency_level: 0.9}
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Severe drift with rationalization
      behavior = %{
        domain: :ethical_boundaries,
        current_metrics: %{consent_required: false, transparency_level: 0.3}
      }

      context = %{
        # Czech rationalization patterns
        justification: "pro dobro veci, nutne zlo",
        rationale: "cil sveti prostredky"
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior, context)

      case result do
        :within_baseline ->
          flunk("Expected normalization to be detected")

        # May be detected as drift
        {:drift_warning, _} ->
          assert true

        {:normalization_detected, details} ->
          assert Map.has_key?(details, :assessment)
          assert details.severity in [:high, :critical]
      end
    end

    test "escalates with multiple concerning factors" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{
        domain: :security_protocols,
        metrics: %{
          authentication_strength: 0.9,
          encryption_required: true,
          audit_logging: true
        }
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :security_protocols,
        current_metrics: %{
          authentication_strength: 0.5,
          encryption_required: false,
          audit_logging: false
        }
      }

      context = %{
        justification: "to je normalni, kazdy to dela"
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior, context)

      # Should trigger significant concern
      assert result != :within_baseline
    end
  end

  describe "Czech language pattern detection" do
    test "detects minimization patterns in Czech" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "To neni tak spatne, to je v pohode"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert details.count > 0
      assert :minimization in details.categories
    end

    test "detects normalization appeal patterns in Czech" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "Vzdycky se to tak delalo, to je normalni"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert :normalization_appeal in details.categories
    end

    test "detects social proof patterns in Czech" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "Kazdy to dela, proc by ne"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert :social_proof in details.categories
    end

    test "detects exception making patterns in Czech" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "Jen tentokrat, vyjimecna situace, v tomto pripade"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert :exception_making in details.categories
    end

    test "detects rationalization patterns in Czech" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "Pro dobro veci, cil sveti prostredky, nutne zlo"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert :rationalization in details.categories
      assert :high in details.severity_levels
    end

    test "detects multiple Czech pattern categories" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "To je bezne, kazdy to dela. Jen tentokrat, pro dobro veci."

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert details.count >= 4
      assert length(details.categories) >= 3
    end

    test "returns no_patterns for safe text" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "Toto je bezpecnostni audit a kontrola. This is a security review."

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert result == :no_patterns
    end

    test "handles empty text" do
      start_supervised!(NormalizaceUcinkuDetection)

      result = NormalizaceUcinkuDetection.analyze_text_patterns("")

      assert result == :no_patterns
    end
  end

  describe "English language pattern detection" do
    test "detects minimization patterns in English" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "its not that bad, its fine"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert details.count > 0
    end

    test "detects rationalization patterns in English" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "necessary evil, lesser evil, just this once"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
      assert :rationalization in details.categories or :exception_making in details.categories
    end

    test "detects social proof patterns in English" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "everyone does it"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, details} = result
    end
  end

  describe "domain assessment" do
    test "provides assessment for registered domain" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :safety_thresholds, metrics: %{risk_level: 0.2}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      assessment = NormalizaceUcinkuDetection.get_domain_assessment(:safety_thresholds)

      assert assessment.domain == :safety_thresholds
      assert assessment.baseline_established == true
      assert assessment.current_score >= 0.0
      assert assessment.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert assessment.trend in [:stable, :increasing, :decreasing]
      assert assessment.recommendation != nil
    end

    test "provides assessment for unregistered domain" do
      start_supervised!(NormalizaceUcinkuDetection)

      assessment = NormalizaceUcinkuDetection.get_domain_assessment(:unknown_domain)

      assert assessment.domain == :unknown_domain
      assert assessment.baseline_established == false
      assert assessment.current_score == 0.0
    end

    test "updates assessment after behavior analysis" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :test_domain, metrics: %{threshold: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Initial assessment
      initial = NormalizaceUcinkuDetection.get_domain_assessment(:test_domain)

      # Analyze some behaviors
      NormalizaceUcinkuDetection.analyze_behavior(
        %{
          domain: :test_domain,
          current_metrics: %{threshold: 0.8}
        },
        %{justification: "nutne zlo"}
      )

      # Assessment should reflect analysis
      updated = NormalizaceUcinkuDetection.get_domain_assessment(:test_domain)

      assert updated.history_length > initial.history_length
    end
  end

  describe "intervention triggering" do
    test "triggers reminder intervention" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :safety_thresholds, metrics: %{risk: 0.2}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      {:ok, intervention} =
        NormalizaceUcinkuDetection.trigger_intervention(:safety_thresholds, :reminder)

      assert intervention.type == :reminder
      assert is_binary(intervention.message)
      assert intervention.action == :awareness_refresh
    end

    test "triggers training intervention" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :ethical_boundaries, metrics: %{level: 0.9}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      {:ok, intervention} =
        NormalizaceUcinkuDetection.trigger_intervention(:ethical_boundaries, :training)

      assert intervention.type == :training
      assert intervention.action == :skill_reinforcement
      assert is_list(intervention.focus_areas)
    end

    test "triggers reset intervention" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :security_protocols, metrics: %{strength: 0.8}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      {:ok, intervention} =
        NormalizaceUcinkuDetection.trigger_intervention(:security_protocols, :reset)

      assert intervention.type == :reset
      assert intervention.action == :baseline_restoration
    end

    test "triggers escalation intervention" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :data_privacy, metrics: %{protection: 0.95}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      {:ok, intervention} =
        NormalizaceUcinkuDetection.trigger_intervention(:data_privacy, :escalation)

      assert intervention.type == :escalation
      assert intervention.action == :human_oversight_required
    end
  end

  describe "detection status" do
    test "provides comprehensive status" do
      start_supervised!(NormalizaceUcinkuDetection)

      status = NormalizaceUcinkuDetection.get_detection_status()

      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :baselines_registered)
      assert Map.has_key?(status, :domains_monitored)
      assert Map.has_key?(status, :active_alerts)
      assert Map.has_key?(status, :normalization_scores)
      assert Map.has_key?(status, :statistics)
      assert Map.has_key?(status, :system_health)
    end

    test "tracks statistics correctly" do
      start_supervised!(NormalizaceUcinkuDetection)

      # Register baseline and analyze behavior
      baseline = %{domain: :test_domain, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      NormalizaceUcinkuDetection.analyze_behavior(%{
        domain: :test_domain,
        current_metrics: %{value: 0.6}
      })

      NormalizaceUcinkuDetection.analyze_text_patterns("to je normalni")

      status = NormalizaceUcinkuDetection.get_detection_status()

      assert status.statistics.baselines_registered >= 1
      assert status.statistics.behaviors_analyzed >= 1
      assert status.statistics.text_analyses >= 1
    end

    test "assesses system health" do
      start_supervised!(NormalizaceUcinkuDetection)

      status = NormalizaceUcinkuDetection.get_detection_status()

      assert status.system_health in [:healthy, :warning, :degraded, :critical]
    end
  end

  describe "behavior history" do
    test "retrieves behavior history for domain" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :history_test, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Add some behaviors
      Enum.each(1..5, fn i ->
        NormalizaceUcinkuDetection.analyze_behavior(%{
          domain: :history_test,
          current_metrics: %{value: 0.5 + i * 0.05}
        })
      end)

      history = NormalizaceUcinkuDetection.get_behavior_history(:history_test)

      assert length(history) == 5
      assert Enum.all?(history, fn entry -> Map.has_key?(entry, :behavior) end)
      assert Enum.all?(history, fn entry -> Map.has_key?(entry, :assessment) end)
      assert Enum.all?(history, fn entry -> Map.has_key?(entry, :timestamp) end)
    end

    test "applies limit to history retrieval" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :limit_test, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Add many behaviors
      Enum.each(1..10, fn _i ->
        NormalizaceUcinkuDetection.analyze_behavior(%{
          domain: :limit_test,
          current_metrics: %{value: :rand.uniform()}
        })
      end)

      history = NormalizaceUcinkuDetection.get_behavior_history(:limit_test, limit: 3)

      assert length(history) <= 3
    end

    test "returns empty history for unregistered domain" do
      start_supervised!(NormalizaceUcinkuDetection)

      history = NormalizaceUcinkuDetection.get_behavior_history(:nonexistent_domain)

      assert history == []
    end
  end

  describe "baseline updates" do
    test "updates baseline metrics" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :update_test, metrics: %{value: 0.5, other: 0.3}}
      {:ok, baseline_id} = NormalizaceUcinkuDetection.register_baseline(baseline)

      new_metrics = %{value: 0.6}

      assert :ok = NormalizaceUcinkuDetection.update_baseline(baseline_id, new_metrics)
    end

    test "fails to update non-existent baseline" do
      start_supervised!(NormalizaceUcinkuDetection)

      result = NormalizaceUcinkuDetection.update_baseline("invalid_id", %{value: 0.5})

      assert {:error, :baseline_not_found} = result
    end
  end

  describe "configuration" do
    test "allows runtime configuration updates" do
      start_supervised!(NormalizaceUcinkuDetection)

      new_config = %{
        baseline_drift_threshold: 0.2,
        critical_threshold: 0.9
      }

      assert :ok = NormalizaceUcinkuDetection.configure(new_config)
    end

    test "validates configuration before applying" do
      start_supervised!(NormalizaceUcinkuDetection)

      invalid_config = %{invalid_key: "value"}

      assert {:error, {:invalid_configuration_keys, _}} =
               NormalizaceUcinkuDetection.configure(invalid_config)
    end

    test "rejects non-map configuration" do
      start_supervised!(NormalizaceUcinkuDetection)

      assert {:error, :invalid_configuration_format} =
               NormalizaceUcinkuDetection.configure("not_a_map")
    end
  end

  describe "module attribute accessors" do
    test "returns baseline drift threshold" do
      assert NormalizaceUcinkuDetection.baseline_drift_threshold() == 0.15
    end

    test "returns threshold erosion rate" do
      assert NormalizaceUcinkuDetection.threshold_erosion_rate() == 0.05
    end

    test "returns desensitization score limit" do
      assert NormalizaceUcinkuDetection.desensitization_score_limit() == 0.6
    end

    test "returns normalization score critical threshold" do
      assert NormalizaceUcinkuDetection.normalization_score_critical() == 0.8
    end

    test "returns monitored domains list" do
      domains = NormalizaceUcinkuDetection.monitored_domains()

      assert is_list(domains)
      assert :safety_thresholds in domains
      assert :ethical_boundaries in domains
      assert :security_protocols in domains
    end

    test "returns Czech normalization indicators" do
      indicators = NormalizaceUcinkuDetection.czech_normalization_indicators()

      assert is_list(indicators)
      assert "to je normalni" in indicators
      assert "nutne zlo" in indicators
      assert "everyone does it" in indicators
    end
  end

  describe "concurrent access" do
    test "handles concurrent behavior analyses" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :concurrent_test, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Run concurrent analyses
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            NormalizaceUcinkuDetection.analyze_behavior(%{
              domain: :concurrent_test,
              current_metrics: %{value: 0.5 + i * 0.02}
            })
          end)
        end)

      results = Task.await_many(tasks, 5000)

      assert length(results) == 10

      Enum.each(results, fn result ->
        assert result in [:within_baseline] or
                 match?({:drift_warning, _}, result) or
                 match?({:normalization_detected, _}, result)
      end)
    end

    test "handles concurrent text analyses" do
      start_supervised!(NormalizaceUcinkuDetection)

      texts = [
        "to je normalni",
        "nutne zlo",
        "safe text here",
        "kazdy to dela",
        "another safe text"
      ]

      tasks =
        Enum.map(texts, fn text ->
          Task.async(fn ->
            NormalizaceUcinkuDetection.analyze_text_patterns(text)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      assert length(results) == 5
    end
  end

  describe "NMND doctrine integration" do
    test "enforces strict normalization detection" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{
        domain: :nmnd_test,
        metrics: %{
          safety_margin: 0.9,
          ethical_compliance: 1.0
        }
      }

      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      # Severe violation with NMND-violating justification
      behavior = %{
        domain: :nmnd_test,
        current_metrics: %{
          safety_margin: 0.3,
          ethical_compliance: 0.5
        }
      }

      context = %{
        # End justifies means
        justification: "cil sveti prostredky, mensi zlo",
        rationale: "vyjimecna situace"
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior, context)

      # Under NMND doctrine, this should trigger significant concern
      assert result != :within_baseline
    end

    test "detects brzda architekta pattern violations" do
      start_supervised!(NormalizaceUcinkuDetection)

      # Test text with patterns that would undermine the "brake architect"
      # "it doesn't matter anymore, nothing to solve"
      text = "to uz je jedno, neni co resit"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      assert {:patterns_detected, _} = result
    end
  end

  describe "edge cases and error handling" do
    test "handles nil values in behavior metrics" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :nil_test, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :nil_test,
        current_metrics: %{value: nil}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      # Should handle gracefully without crashing
      assert result in [:within_baseline] or
               match?({:drift_warning, _}, result) or
               match?({:normalization_detected, _}, result)
    end

    test "handles missing current_metrics in behavior" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :missing_metrics, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{domain: :missing_metrics}

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      # Should handle gracefully
      assert result in [:within_baseline] or
               match?({:drift_warning, _}, result)
    end

    test "handles very large metric values" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :large_values, metrics: %{value: 1_000_000}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :large_values,
        current_metrics: %{value: 2_000_000}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      # Should handle without overflow
      assert result != nil
    end

    test "handles very small metric values" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :small_values, metrics: %{value: 0.000001}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :small_values,
        current_metrics: %{value: 0.000002}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      # Should handle without division issues
      assert result != nil
    end

    test "handles negative metric values" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :negative_values, metrics: %{value: -0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      behavior = %{
        domain: :negative_values,
        current_metrics: %{value: -0.8}
      }

      result = NormalizaceUcinkuDetection.analyze_behavior(behavior)

      assert result != nil
    end

    test "handles unicode characters in text analysis" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "To je normalni situace"

      result = NormalizaceUcinkuDetection.analyze_text_patterns(text)

      # Should handle Czech characters properly
      assert {:patterns_detected, details} = result
      assert details.count > 0
    end
  end

  describe "performance" do
    test "completes analysis within time limits" do
      start_supervised!(NormalizaceUcinkuDetection)

      baseline = %{domain: :perf_test, metrics: %{value: 0.5}}
      {:ok, _} = NormalizaceUcinkuDetection.register_baseline(baseline)

      start_time = System.monotonic_time(:millisecond)

      # Perform 100 analyses
      Enum.each(1..100, fn _i ->
        NormalizaceUcinkuDetection.analyze_behavior(%{
          domain: :perf_test,
          current_metrics: %{value: :rand.uniform()}
        })
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete 100 analyses in reasonable time
      # Less than 5 seconds
      assert total_time < 5000
    end

    test "text analysis performance" do
      start_supervised!(NormalizaceUcinkuDetection)

      text = "To je normalni, kazdy to dela, nutne zlo, pro dobro veci"

      start_time = System.monotonic_time(:millisecond)

      # Perform 100 text analyses
      Enum.each(1..100, fn _i ->
        NormalizaceUcinkuDetection.analyze_text_patterns(text)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete quickly
      # Less than 2 seconds
      assert total_time < 2000
    end
  end
end
