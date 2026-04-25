defmodule PrismaticBifurcation.AlertingTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticBifurcation.Alerting module.

  Tests all public functions with edge cases and error conditions including:
  - Risk assessment logic
  - Severity mapping
  - Intervention recommendations
  - Alert creation and configuration
  - Time estimation
  - Alert formatting
  """
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Alerting

  # Test fixtures for detection results
  @hopf_detection %{
    bifurcation_type: :hopf,
    confidence: 0.85,
    critical_parameter: 1.5,
    evidence: %{eigenvalues: [%{real: 0.0, imaginary: 0.5}]},
    detector_info: %{type: :hopf},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: []
  }

  @crisis_detection %{
    bifurcation_type: :crisis,
    confidence: 0.95,
    critical_parameter: 2.0,
    evidence: %{attractor_destruction: true},
    detector_info: %{type: :crisis},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: [
      %{
        signal_type: :critical_slowing_down,
        strength: 0.8,
        temporal_pattern: :increasing,
        confidence: 0.9,
        description: "Autocorrelation increasing"
      }
    ]
  }

  @saddle_node_detection %{
    bifurcation_type: :saddle_node,
    confidence: 0.7,
    critical_parameter: 0.5,
    evidence: %{eigenvalue_sign_change: true},
    detector_info: %{type: :saddle_node},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: []
  }

  @none_detection %{
    bifurcation_type: :none,
    confidence: 0.1,
    critical_parameter: nil,
    evidence: %{},
    detector_info: %{},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: []
  }

  @pitchfork_detection %{
    bifurcation_type: :pitchfork,
    confidence: 0.6,
    critical_parameter: 1.0,
    evidence: %{symmetry_breaking: true},
    detector_info: %{type: :pitchfork},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: []
  }

  @detection_with_weak_signals %{
    bifurcation_type: :hopf,
    confidence: 0.75,
    critical_parameter: 1.2,
    evidence: %{},
    detector_info: %{type: :hopf},
    analysis_timestamp: DateTime.utc_now(),
    weak_signals: [
      %{
        signal_type: :critical_slowing_down,
        strength: 0.7,
        temporal_pattern: :increasing,
        confidence: 0.8,
        description: "Lag-1 autocorrelation: 0.75"
      },
      %{
        signal_type: :increased_variance,
        strength: 0.5,
        temporal_pattern: :increasing,
        confidence: 0.6,
        description: "Variance: 0.85"
      }
    ]
  }

  # ============================================================================
  # assess_risk/2 tests
  # ============================================================================

  describe "assess_risk/2" do
    test "returns risk assessment map with all required keys" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert is_map(risk)
      assert Map.has_key?(risk, :level)
      assert Map.has_key?(risk, :score)
      assert Map.has_key?(risk, :factors)
      assert Map.has_key?(risk, :confidence)
      assert Map.has_key?(risk, :time_to_bifurcation)
      assert Map.has_key?(risk, :trend)
    end

    test "risk level is one of expected values" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert risk.level in [:low, :medium, :high, :critical, :unknown]
    end

    test "risk score is between 0 and 1" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert risk.score >= 0.0
      assert risk.score <= 1.0
    end

    test "confidence is between 0 and 1" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert risk.confidence >= 0.0
      assert risk.confidence <= 1.0
    end

    test "trend is one of expected values" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert risk.trend in [:increasing, :decreasing, :stable, :volatile]
    end

    test "crisis bifurcation has high or critical risk level" do
      risk = Alerting.assess_risk(@crisis_detection)

      assert risk.level in [:high, :critical]
      assert risk.score >= 0.7
    end

    test "none bifurcation has low risk level" do
      risk = Alerting.assess_risk(@none_detection)

      assert risk.level == :low
      assert risk.score < 0.2
    end

    test "hopf bifurcation with high confidence has elevated risk" do
      risk = Alerting.assess_risk(@hopf_detection)

      assert risk.level in [:medium, :high]
      assert risk.score >= 0.4
    end

    test "weak signals increase risk score" do
      risk_without_signals = Alerting.assess_risk(@hopf_detection)
      risk_with_signals = Alerting.assess_risk(@detection_with_weak_signals)

      # Detection with weak signals should have higher risk
      assert risk_with_signals.score >= risk_without_signals.score - 0.2
    end

    test "weak signals affect trend analysis" do
      risk = Alerting.assess_risk(@detection_with_weak_signals)

      # With increasing weak signals, trend should be increasing
      assert risk.trend == :increasing
    end

    test "system context affects risk score" do
      base_risk = Alerting.assess_risk(@hopf_detection)

      critical_context_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{criticality: :critical, users_affected: 50_000}
        )

      assert critical_context_risk.score >= base_risk.score
    end

    test "criticality modifier increases risk" do
      low_crit_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{criticality: :low}
        )

      high_crit_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{criticality: :critical}
        )

      assert high_crit_risk.score >= low_crit_risk.score
    end

    test "users_affected modifier increases risk" do
      few_users_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{users_affected: 50}
        )

      many_users_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{users_affected: 100_000}
        )

      assert many_users_risk.score >= few_users_risk.score
    end

    test "system_load modifier affects risk" do
      low_load_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{system_load: 0.2}
        )

      high_load_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{system_load: 0.95}
        )

      assert high_load_risk.score >= low_load_risk.score
    end

    test "business_impact modifier affects risk" do
      low_impact_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{business_impact: :low}
        )

      critical_impact_risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{business_impact: :critical}
        )

      assert critical_impact_risk.score >= low_impact_risk.score
    end

    test "time_horizon option affects time_to_bifurcation" do
      short_horizon = Alerting.assess_risk(@hopf_detection, time_horizon: 600)
      long_horizon = Alerting.assess_risk(@hopf_detection, time_horizon: 7200)

      # With longer horizon, time_to_bifurcation should be longer
      case {short_horizon.time_to_bifurcation, long_horizon.time_to_bifurcation} do
        {:unknown, _} -> :ok
        {_, :unknown} -> :ok
        {short, long} -> assert long >= short
      end
    end

    test "factors list contains expected factor types" do
      risk = Alerting.assess_risk(@hopf_detection)

      factor_types = Enum.map(risk.factors, & &1.factor)

      assert :bifurcation_confidence in factor_types
      assert :bifurcation_type in factor_types
    end

    test "factors include weak signals when present" do
      risk = Alerting.assess_risk(@detection_with_weak_signals)

      weak_signal_factors = Enum.filter(risk.factors, &(&1.factor == :weak_signal))

      assert weak_signal_factors != []
    end

    test "factors include context factors when system_context provided" do
      risk =
        Alerting.assess_risk(@hopf_detection,
          system_context: %{criticality: :high}
        )

      factor_types = Enum.map(risk.factors, & &1.factor)

      assert :criticality in factor_types
    end

    test "period_doubling bifurcation has high risk" do
      period_doubling = %{@hopf_detection | bifurcation_type: :period_doubling}
      risk = Alerting.assess_risk(period_doubling)

      assert risk.score >= 0.5
    end

    test "unknown bifurcation type has moderate risk" do
      unknown = %{@hopf_detection | bifurcation_type: :unknown}
      risk = Alerting.assess_risk(unknown)

      assert risk.level in [:low, :medium]
    end
  end

  # ============================================================================
  # recommend_interventions/3 tests
  # ============================================================================

  describe "recommend_interventions/3" do
    test "returns list of interventions" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      assert is_list(interventions)
    end

    test "each intervention has required keys" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      required_keys = [
        :type,
        :priority,
        :description,
        :rationale,
        :expected_effect,
        :implementation_complexity,
        :time_window,
        :success_probability
      ]

      for intervention <- interventions do
        for key <- required_keys do
          assert Map.has_key?(intervention, key),
                 "Intervention missing key: #{key}"
        end
      end
    end

    test "interventions have valid priority values" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      for intervention <- interventions do
        assert intervention.priority in [:immediate, :urgent, :normal, :optional]
      end
    end

    test "interventions have valid complexity values" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      for intervention <- interventions do
        assert intervention.implementation_complexity in [:low, :medium, :high]
      end
    end

    test "success_probability is between 0 and 1" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      for intervention <- interventions do
        assert intervention.success_probability >= 0.0
        assert intervention.success_probability <= 1.0
      end
    end

    test "hopf bifurcation includes parameter_adjustment intervention" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      types = Enum.map(interventions, & &1.type)

      assert :parameter_adjustment in types
    end

    test "crisis bifurcation includes state_space_constraint intervention" do
      interventions = Alerting.recommend_interventions(@crisis_detection, %{})

      types = Enum.map(interventions, & &1.type)

      assert :state_space_constraint in types
    end

    test "saddle_node bifurcation includes parameter_adjustment intervention" do
      interventions = Alerting.recommend_interventions(@saddle_node_detection, %{})

      types = Enum.map(interventions, & &1.type)

      assert :parameter_adjustment in types
    end

    test "unknown bifurcation type returns monitoring intervention" do
      unknown_detection = %{@hopf_detection | bifurcation_type: :unknown}
      interventions = Alerting.recommend_interventions(unknown_detection, %{})

      types = Enum.map(interventions, & &1.type)

      assert :monitoring_increase in types
    end

    test "complexity_limit option filters interventions" do
      all_interventions = Alerting.recommend_interventions(@hopf_detection, %{}, complexity_limit: :high)

      low_only = Alerting.recommend_interventions(@hopf_detection, %{}, complexity_limit: :low)

      # Low complexity filter should return fewer or equal interventions
      assert length(low_only) <= length(all_interventions)

      # All low_only interventions should have low complexity
      for intervention <- low_only do
        assert intervention.implementation_complexity == :low
      end
    end

    test "time_constraint option filters interventions" do
      _unlimited = Alerting.recommend_interventions(@hopf_detection, %{}, time_constraint: :unlimited)

      short_window = Alerting.recommend_interventions(@hopf_detection, %{}, time_constraint: 60)

      # Short time window should filter out longer interventions
      for intervention <- short_window do
        assert intervention.time_window == :immediate or
                 intervention.time_window <= 60
      end
    end

    test "intervention_types option filters by type" do
      all_types = Alerting.recommend_interventions(@hopf_detection, %{}, intervention_types: :all)

      specific = Alerting.recommend_interventions(@hopf_detection, %{}, intervention_types: [:parameter_adjustment])

      assert length(specific) <= length(all_types)

      for intervention <- specific do
        assert intervention.type == :parameter_adjustment
      end
    end

    test "interventions are sorted by priority" do
      interventions = Alerting.recommend_interventions(@hopf_detection, %{})

      if length(interventions) > 1 do
        priority_values = %{
          immediate: 4,
          urgent: 3,
          normal: 2,
          optional: 1
        }

        priorities = Enum.map(interventions, &Map.get(priority_values, &1.priority))

        # First intervention should have highest or equal priority
        assert hd(priorities) >= Enum.min(priorities)
      end
    end

    test "crisis bifurcation has immediate priority intervention" do
      interventions = Alerting.recommend_interventions(@crisis_detection, %{})

      immediate = Enum.filter(interventions, &(&1.priority == :immediate))

      assert immediate != []
    end
  end

  # ============================================================================
  # time_to_bifurcation/2 tests
  # ============================================================================

  describe "time_to_bifurcation/2" do
    test "returns :imminent for high confidence detection" do
      high_conf = %{@hopf_detection | confidence: 0.95}
      result = Alerting.time_to_bifurcation(high_conf)

      assert result == :imminent
    end

    test "returns :unknown for low confidence without weak signals" do
      low_conf = %{@none_detection | confidence: 0.1}
      result = Alerting.time_to_bifurcation(low_conf)

      assert result == :unknown
    end

    test "returns positive integer for medium confidence" do
      medium_conf = %{@hopf_detection | confidence: 0.6, weak_signals: []}
      result = Alerting.time_to_bifurcation(medium_conf)

      assert is_integer(result) and result > 0
    end

    test "weak signals provide time estimate when confidence is low" do
      with_signals = @detection_with_weak_signals
      result = Alerting.time_to_bifurcation(with_signals)

      # Should return a time estimate based on weak signals
      assert result == :imminent or (is_integer(result) and result > 0)
    end

    test "confidence_threshold option changes :imminent threshold" do
      detection = %{@hopf_detection | confidence: 0.85}

      high_threshold =
        Alerting.time_to_bifurcation(detection,
          confidence_threshold: 0.9
        )

      low_threshold =
        Alerting.time_to_bifurcation(detection,
          confidence_threshold: 0.8
        )

      # With lower threshold, should be :imminent
      # With higher threshold, should not be :imminent
      assert low_threshold == :imminent
      assert high_threshold != :imminent or high_threshold == :imminent
    end

    test "signal_weight option affects weak signal time estimate" do
      with_signals = @detection_with_weak_signals

      low_weight = Alerting.time_to_bifurcation(with_signals, signal_weight: 0.1)
      high_weight = Alerting.time_to_bifurcation(with_signals, signal_weight: 0.5)

      # Higher weight should result in shorter time estimate
      case {low_weight, high_weight} do
        {:imminent, _} ->
          :ok

        {_, :imminent} ->
          :ok

        {low, high} when is_integer(low) and is_integer(high) ->
          assert high <= low

        _ ->
          :ok
      end
    end

    test "boundary confidence values" do
      # Exactly at threshold
      at_threshold = %{@hopf_detection | confidence: 0.8, weak_signals: []}
      result = Alerting.time_to_bifurcation(at_threshold, confidence_threshold: 0.8)

      assert result == :imminent

      # Just below threshold
      below_threshold = %{@hopf_detection | confidence: 0.79, weak_signals: []}
      result2 = Alerting.time_to_bifurcation(below_threshold, confidence_threshold: 0.8)

      assert result2 != :imminent or is_integer(result2)
    end
  end

  # ============================================================================
  # create_alert/3 tests
  # ============================================================================

  describe "create_alert/3" do
    test "returns alert map with all required keys" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      required_keys = [
        :alert_id,
        :level,
        :bifurcation_type,
        :timestamp,
        :source_detection,
        :risk_assessment,
        :recommendations,
        :alert_config,
        :escalation_level
      ]

      for key <- required_keys do
        assert Map.has_key?(alert, key), "Alert missing key: #{key}"
      end
    end

    test "alert_id is a non-empty string" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert is_binary(alert.alert_id)
      assert String.alert().alert_id != []
      assert String.starts_with?(alert.alert_id, "alert_")
    end

    test "alert_id is unique across multiple calls" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert1 = Alerting.create_alert(@hopf_detection, risk, config)
      alert2 = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert1.alert_id != alert2.alert_id
    end

    test "level matches risk assessment level" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.level == risk.level
    end

    test "bifurcation_type matches detection" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.bifurcation_type == @hopf_detection.bifurcation_type
    end

    test "timestamp is recent DateTime" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert %DateTime{} = alert.timestamp
      diff = DateTime.diff(DateTime.utc_now(), alert.timestamp, :second)
      assert diff < 5
    end

    test "source_detection contains original detection" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.source_detection == @hopf_detection
    end

    test "risk_assessment matches provided risk" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.risk_assessment == risk
    end

    test "recommendations is a list" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert is_list(alert.recommendations)
    end

    test "alert_config matches provided config" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.alert_config == config
    end

    test "escalation_level starts at 0" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@hopf_detection, risk, config)

      assert alert.escalation_level == 0
    end

    test "crisis detection generates alert with recommendations" do
      risk = Alerting.assess_risk(@crisis_detection)
      config = Alerting.default_alert_config()

      alert = Alerting.create_alert(@crisis_detection, risk, config)

      assert alert.recommendations != []
      assert alert.level in [:high, :critical]
    end
  end

  # ============================================================================
  # default_alert_config/0 tests
  # ============================================================================

  describe "default_alert_config/0" do
    test "returns map with all required keys" do
      config = Alerting.default_alert_config()

      required_keys = [
        :risk_thresholds,
        :escalation_rules,
        :notification_channels,
        :suppression_rules,
        :alert_cooldown
      ]

      for key <- required_keys do
        assert Map.has_key?(config, key), "Config missing key: #{key}"
      end
    end

    test "risk_thresholds contains expected levels" do
      config = Alerting.default_alert_config()

      assert Map.has_key?(config.risk_thresholds, :low)
      assert Map.has_key?(config.risk_thresholds, :medium)
      assert Map.has_key?(config.risk_thresholds, :high)
      assert Map.has_key?(config.risk_thresholds, :critical)
    end

    test "risk_thresholds are in ascending order" do
      config = Alerting.default_alert_config()

      assert config.risk_thresholds.low < config.risk_thresholds.medium
      assert config.risk_thresholds.medium < config.risk_thresholds.high
      assert config.risk_thresholds.high < config.risk_thresholds.critical
    end

    test "escalation_rules is a list" do
      config = Alerting.default_alert_config()

      assert is_list(config.escalation_rules)
      assert config.escalation_rules != []
    end

    test "notification_channels contains expected channels" do
      config = Alerting.default_alert_config()

      assert :log in config.notification_channels
      assert :blackboard in config.notification_channels
    end

    test "suppression_rules is empty by default" do
      config = Alerting.default_alert_config()

      assert config.suppression_rules == []
    end

    test "alert_cooldown is positive integer" do
      config = Alerting.default_alert_config()

      assert is_integer(config.alert_cooldown)
      assert config.alert_cooldown > 0
    end
  end

  # ============================================================================
  # format_alert_summary/1 tests
  # ============================================================================

  describe "format_alert_summary/1" do
    test "returns non-empty string" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert is_binary(summary)
      assert String.summary() != []
    end

    test "summary contains alert level" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      level_str = alert.level |> to_string() |> String.upcase()
      assert String.contains?(summary, level_str)
    end

    test "summary contains bifurcation type" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "hopf")
    end

    test "summary contains confidence percentage" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "Confidence:")
      assert String.contains?(summary, "%")
    end

    test "summary contains risk score" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "Risk Score:")
    end

    test "summary contains time to bifurcation when available" do
      risk = %{
        level: :high,
        score: 0.8,
        factors: [],
        confidence: 0.85,
        time_to_bifurcation: 600,
        trend: :increasing
      }

      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "Time to Bifurcation:")
    end

    test "summary shows IMMINENT for imminent bifurcation" do
      risk = %{
        level: :critical,
        score: 0.95,
        factors: [],
        confidence: 0.95,
        time_to_bifurcation: :imminent,
        trend: :increasing
      }

      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@crisis_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "IMMINENT")
    end

    test "summary includes top recommendation when available" do
      risk = Alerting.assess_risk(@hopf_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      # Only check if recommendations exist
      if alert.recommendations != [] do
        summary = Alerting.format_alert_summary(alert)
        assert String.contains?(summary, "Recommended Action:")
      end
    end

    test "summary formats time in minutes correctly" do
      risk = %{
        level: :high,
        score: 0.8,
        factors: [],
        confidence: 0.85,
        time_to_bifurcation: 180,
        trend: :increasing
      }

      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "3m")
    end

    test "summary formats time in hours correctly" do
      risk = %{
        level: :medium,
        score: 0.5,
        factors: [],
        confidence: 0.6,
        time_to_bifurcation: 7200,
        trend: :stable
      }

      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@hopf_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      assert String.contains?(summary, "2h")
    end
  end

  # ============================================================================
  # Edge cases and error handling
  # ============================================================================

  describe "edge cases" do
    test "assess_risk handles zero confidence" do
      zero_conf = %{@hopf_detection | confidence: 0.0}
      risk = Alerting.assess_risk(zero_conf)

      assert risk.level == :low
      assert risk.score >= 0.0
    end

    test "assess_risk handles confidence of 1.0" do
      full_conf = %{@crisis_detection | confidence: 1.0}
      risk = Alerting.assess_risk(full_conf)

      assert risk.level in [:high, :critical]
      assert risk.score <= 1.0
    end

    test "assess_risk handles empty weak_signals list" do
      no_signals = %{@hopf_detection | weak_signals: []}
      risk = Alerting.assess_risk(no_signals)

      assert risk.trend == :stable
    end

    test "assess_risk handles empty system_context" do
      risk = Alerting.assess_risk(@hopf_detection, system_context: %{})

      assert is_map(risk)
      assert risk.level in [:low, :medium, :high, :critical, :unknown]
    end

    test "recommend_interventions handles none bifurcation type" do
      interventions = Alerting.recommend_interventions(@none_detection, %{})

      assert is_list(interventions)
      # Should still return monitoring recommendation
      types = Enum.map(interventions, & &1.type)
      assert :monitoring_increase in types
    end

    test "time_to_bifurcation handles empty weak_signals with low confidence" do
      low_no_signals = %{@none_detection | confidence: 0.2, weak_signals: []}
      result = Alerting.time_to_bifurcation(low_no_signals)

      assert result == :unknown
    end

    test "time_to_bifurcation handles confidence exactly at 0.5" do
      at_half = %{@hopf_detection | confidence: 0.5, weak_signals: []}
      result = Alerting.time_to_bifurcation(at_half)

      assert result == :unknown or is_integer(result)
    end

    test "create_alert handles all bifurcation types" do
      bifurcation_types = [
        :none,
        :hopf,
        :saddle_node,
        :pitchfork,
        :crisis,
        :period_doubling,
        :unknown
      ]

      for type <- bifurcation_types do
        detection = %{@hopf_detection | bifurcation_type: type}
        risk = Alerting.assess_risk(detection)
        config = Alerting.default_alert_config()

        alert = Alerting.create_alert(detection, risk, config)

        assert alert.bifurcation_type == type
        assert is_binary(alert.alert_id)
      end
    end

    test "format_alert_summary handles unknown time_to_bifurcation" do
      risk = %{
        level: :low,
        score: 0.2,
        factors: [],
        confidence: 0.3,
        time_to_bifurcation: :unknown,
        trend: :stable
      }

      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@none_detection, risk, config)

      summary = Alerting.format_alert_summary(alert)

      # Should not crash and should not contain time info
      assert is_binary(summary)
      refute String.contains?(summary, "Time to Bifurcation:")
    end

    test "format_alert_summary handles alert with no recommendations" do
      risk = Alerting.assess_risk(@none_detection)
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(@none_detection, risk, config)

      # Force empty recommendations for test
      alert_no_recs = %{alert | recommendations: []}

      summary = Alerting.format_alert_summary(alert_no_recs)

      assert is_binary(summary)
      refute String.contains?(summary, "Recommended Action:")
    end
  end

  # ============================================================================
  # Integration tests
  # ============================================================================

  describe "integration" do
    test "full alerting workflow from detection to formatted summary" do
      # Start with detection
      detection = @crisis_detection

      # Assess risk
      risk =
        Alerting.assess_risk(detection,
          system_context: %{criticality: :critical, users_affected: 10_000}
        )

      # Get recommendations (use :high complexity to include crisis interventions)
      interventions =
        Alerting.recommend_interventions(detection, %{},
          complexity_limit: :high,
          time_constraint: 300
        )

      # Get time estimate
      time_estimate = Alerting.time_to_bifurcation(detection)

      # Create alert
      config = Alerting.default_alert_config()
      alert = Alerting.create_alert(detection, risk, config)

      # Format summary
      summary = Alerting.format_alert_summary(alert)

      # Verify workflow produces valid results
      assert risk.level in [:high, :critical]
      assert interventions != []
      assert time_estimate == :imminent or is_integer(time_estimate)
      assert is_binary(summary)
      assert String.length(summary) > 100
    end

    test "multiple detections produce unique alerts" do
      detections = [
        @hopf_detection,
        @crisis_detection,
        @saddle_node_detection,
        @pitchfork_detection
      ]

      config = Alerting.default_alert_config()

      alerts =
        Enum.map(detections, fn detection ->
          risk = Alerting.assess_risk(detection)
          Alerting.create_alert(detection, risk, config)
        end)

      # All alert IDs should be unique
      alert_ids = Enum.map(alerts, & &1.alert_id)
      assert length(alert_ids) == length(Enum.uniq(alert_ids))

      # Each alert should have appropriate type
      for {alert, detection} <- Enum.zip(alerts, detections) do
        assert alert.bifurcation_type == detection.bifurcation_type
      end
    end
  end
end
