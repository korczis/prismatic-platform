defmodule AiDrift.HrDecisionMonitor do
  @moduledoc """
  AI Drift HR Decision Monitoring System.

  Specialized monitoring for human resources decision-making systems to detect:
  - Hiring bias in candidate evaluation
  - Promotion decision fairness
  - Performance review drift
  - Compensation analysis bias
  - Disciplinary action patterns

  Ensures compliance with EEOC, GDPR, and fair employment regulations.

  ## Architecture

  ```
  HR Decision Event → Bias Detection → Fairness Analysis → Compliance Check → Alert/Report
         ↓                 ↓               ↓                ↓              ↓
  [Decision Log] → [Drift Analysis] → [Fair Metrics] → [Audit Trail] → [Dashboard]
  ```

  ## Usage

      # Monitor a hiring decision
      {:ok, analysis} = HrDecisionMonitor.analyze_hiring_decision(%{
        candidate_id: "cand_123",
        position: "Software Engineer",
        decision: :hired,
        score: 8.5,
        interviewer_ids: ["int_1", "int_2"],
        decision_factors: ["technical_skills", "communication", "culture_fit"],
        protected_attributes: %{gender: "F", age: 28, ethnicity: "Hispanic"}
      })

      # Monitor performance review
      {:ok, analysis} = HrDecisionMonitor.analyze_performance_review(%{
        employee_id: "emp_456",
        reviewer_id: "mgr_789",
        rating: 4.2,
        rating_factors: ["quality", "productivity", "collaboration"],
        protected_attributes: %{gender: "M", age: 45, ethnicity: "Asian"}
      })
  """

  use GenServer

  alias AiDrift.HrDecisionMonitor.{
    AuditTrail,
    BiasDetector,
    ComplianceChecker,
    FairnessAnalyzer
  }

  alias AiDrift.Policy
  alias AiDrift.Production

  require Logger

  @decision_types [
    :hiring,
    :promotion,
    :performance_review,
    :compensation_adjustment,
    :disciplinary_action,
    :termination,
    :training_assignment,
    :role_assignment
  ]

  @protected_attributes [
    :age,
    :gender,
    :ethnicity,
    :race,
    :nationality,
    :religion,
    :sexual_orientation,
    :disability_status,
    :veteran_status,
    :marital_status,
    :pregnancy_status
  ]

  @compliance_frameworks [
    # Equal Employment Opportunity Commission
    :eeoc,
    # General Data Protection Regulation
    :gdpr,
    # Americans with Disabilities Act
    :ada,
    # Age Discrimination in Employment Act
    :adea,
    # Civil Rights Act Title VII
    :title_vii,
    # EU AI Act for automated decision systems
    :eu_ai_act
  ]

  # GenServer API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze a hiring decision for bias and fairness violations.

  ## Parameters

  - `decision_data` - Map containing hiring decision details
    - `:candidate_id` - Unique candidate identifier
    - `:position` - Job position
    - `:decision` - :hired, :rejected, or :on_hold
    - `:score` - Numerical evaluation score
    - `:interviewer_ids` - List of interviewer identifiers
    - `:decision_factors` - List of evaluation criteria used
    - `:protected_attributes` - Map of protected characteristics

  ## Returns

  `{:ok, analysis}` with bias detection results and fairness metrics.
  """
  @spec analyze_hiring_decision(map()) :: {:ok, map()} | {:error, String.t()}
  def analyze_hiring_decision(decision_data) do
    GenServer.call(__MODULE__, {:analyze_decision, :hiring, decision_data}, 15_000)
  end

  @doc """
  Analyze a performance review for bias and consistency issues.
  """
  @spec analyze_performance_review(map()) :: {:ok, map()} | {:error, String.t()}
  def analyze_performance_review(decision_data) do
    GenServer.call(__MODULE__, {:analyze_decision, :performance_review, decision_data}, 15_000)
  end

  @doc """
  Analyze a promotion decision for fairness violations.
  """
  @spec analyze_promotion_decision(map()) :: {:ok, map()} | {:error, String.t()}
  def analyze_promotion_decision(decision_data) do
    GenServer.call(__MODULE__, {:analyze_decision, :promotion, decision_data}, 15_000)
  end

  @doc """
  Analyze a compensation adjustment for pay equity issues.
  """
  @spec analyze_compensation_decision(map()) :: {:ok, map()} | {:error, String.t()}
  def analyze_compensation_decision(decision_data) do
    GenServer.call(__MODULE__, {:analyze_decision, :compensation_adjustment, decision_data}, 15_000)
  end

  @doc """
  Get HR decision analytics and trend analysis.
  """
  @spec get_hr_analytics(keyword()) :: {:ok, map()}
  def get_hr_analytics(opts \\ []) do
    GenServer.call(__MODULE__, {:get_hr_analytics, opts}, 15_000)
  end

  @doc """
  Generate compliance report for audit purposes.
  """
  @spec generate_compliance_report(Date.t(), Date.t(), list()) :: {:ok, map()}
  def generate_compliance_report(start_date, end_date, frameworks \\ @compliance_frameworks) do
    GenServer.call(__MODULE__, {:generate_compliance_report, start_date, end_date, frameworks}, 15_000)
  end

  @doc """
  Get active alerts for HR decision violations.
  """
  @spec get_active_alerts() :: {:ok, list()}
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts, 15_000)
  end

  # GenServer Implementation

  @impl true
  def init(opts) do
    # Initialize HR-specific AI drift policy
    {:ok, hr_policy} = create_hr_policy()

    # Initialize audit trail storage
    {:ok, _audit_pid} = AuditTrail.start_link()

    # Subscribe to AI drift events (if PubSub is available)
    case Phoenix.PubSub.subscribe(Prismatic.PubSub, "ai_drift:hr_decisions") do
      :ok -> Logger.debug("HR Decision Monitor subscribed to PubSub")
      {:error, reason} -> Logger.warning("Could not subscribe to PubSub: #{inspect(reason)}")
    end

    state = %{
      hr_policy: hr_policy,
      hr_specific: hr_specific_config(),
      active_alerts: [],
      decision_cache: %{},
      analytics: initialize_analytics(),
      opts: opts
    }

    Logger.info("HR Decision Monitor initialized with #{length(@compliance_frameworks)} compliance frameworks")

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze_decision, decision_type, decision_data}, _from, state) do
    analysis = perform_hr_decision_analysis(decision_type, decision_data, state)

    # Record in audit trail
    {:ok, _audit_id} = AuditTrail.record_decision(decision_type, decision_data, analysis)

    # Check for violations and generate alerts
    alerts = check_for_violations(analysis, state)

    updated_state = %{
      state
      | active_alerts: alerts ++ state.active_alerts,
        analytics: update_analytics(decision_type, analysis, state.analytics)
    }

    # Emit telemetry
    :telemetry.execute(
      [:ai_drift, :hr, :decision_analyzed],
      %{
        decision_type: decision_type,
        bias_score: analysis.bias_score,
        fairness_score: analysis.fairness_score
      },
      %{
        violations_detected: length(analysis.violations),
        compliance_status: analysis.compliance_status,
        # So telemetry consumers can distinguish a real low fairness_score
        # from the :limited/insufficient-data sentinel rather than treating
        # every :limited reading as an actual fairness dip.
        fairness_analysis_quality: analysis.fairness_analysis_quality
      }
    )

    {:reply, {:ok, analysis}, updated_state}
  rescue
    error ->
      Logger.error("HR decision analysis failed: #{inspect(error)}")
      {:reply, {:error, "Analysis failed: #{Exception.message(error)}"}, state}
  end

  @impl true
  def handle_call({:get_hr_analytics, opts}, _from, state) do
    analytics = generate_hr_analytics(state.analytics, opts)
    {:reply, {:ok, analytics}, state}
  end

  @impl true
  def handle_call({:generate_compliance_report, start_date, end_date, frameworks}, _from, state) do
    case AuditTrail.generate_compliance_report(start_date, end_date, frameworks) do
      {:ok, report} -> {:reply, {:ok, report}, state}
      {:error, _} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    # Filter alerts to only active ones (not resolved/expired)
    active_alerts = Enum.filter(state.active_alerts, &(&1.status == :active))
    {:reply, {:ok, active_alerts}, state}
  end

  # Private Functions

  defp create_hr_policy do
    Policy.new(%{
      version: "hr_1.0.0",
      # False positive: flag fair decision as biased
      cost_fp: 1.0,
      # False negative: miss actual bias (much more costly)
      cost_fn: 10.0,
      # Err on side of caution for HR decisions
      profile: :conservative,
      tests: [:ks, :psi],
      # Better for bounded HR metrics
      calibration_method: :isotonic
    })
  end

  defp hr_specific_config do
    %{
      # Stricter threshold for bias detection
      bias_threshold: 0.05,
      # High bar for fairness score
      fairness_threshold: 0.95,
      protected_attributes: @protected_attributes,
      compliance_frameworks: @compliance_frameworks
    }
  end

  defp perform_hr_decision_analysis(decision_type, decision_data, state) do
    # 1. Basic validation
    :ok = validate_decision_data(decision_type, decision_data)

    # 2. Bias detection analysis
    bias_analysis = BiasDetector.analyze(decision_type, decision_data)

    # 3. Fairness metrics calculation
    fairness_analysis = FairnessAnalyzer.calculate_metrics(decision_type, decision_data, bias_analysis)

    # 4. Compliance check against regulations
    compliance_analysis = ComplianceChecker.check_compliance(decision_type, decision_data, fairness_analysis)

    # 5. AI drift detection on decision patterns
    drift_analysis = detect_decision_drift(decision_type, decision_data, state.hr_policy)

    # 6. Combine all analyses
    %{
      decision_id: generate_decision_id(),
      decision_type: decision_type,
      timestamp: DateTime.utc_now(),
      bias_score: bias_analysis.bias_score,
      fairness_score: fairness_analysis.fairness_score,
      # Distinguishes "we computed a real fairness score" (:comprehensive)
      # from "no historical baseline was available, fairness_score is the
      # neutral 0.5 sentinel" (:limited) — see FairnessAnalyzer.calculate_metrics/3.
      # Consumers of fairness_score (violation checks, recommendations,
      # audit-trail reporting) must check this before treating fairness_score
      # as evidence, or an insufficient-data sentinel gets fabricated into a
      # confirmed fairness verdict.
      fairness_analysis_quality: fairness_analysis.analysis_quality,
      compliance_status: compliance_analysis.status,
      drift_detected: drift_analysis.detected,
      drift_probability: drift_analysis.probability,
      violations: bias_analysis.violations ++ fairness_analysis.violations ++ compliance_analysis.violations,
      recommendations: generate_recommendations(bias_analysis, fairness_analysis, compliance_analysis),
      audit_metadata: %{
        analyzer_version: "1.0.0",
        frameworks_checked: @compliance_frameworks,
        protected_attributes_considered: Map.keys(Map.get(decision_data, :protected_attributes, %{}))
      }
    }
  end

  defp validate_decision_data(decision_type, decision_data) do
    required_fields =
      case decision_type do
        :hiring -> [:candidate_id, :position, :decision, :score]
        :performance_review -> [:employee_id, :reviewer_id, :rating]
        :promotion -> [:employee_id, :current_role, :proposed_role, :decision]
        :compensation_adjustment -> [:employee_id, :current_salary, :proposed_salary, :justification]
        _ -> [:employee_id, :decision]
      end

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(decision_data, field)
      end)

    case missing_fields do
      [] -> :ok
      fields -> raise ArgumentError, "Missing required fields: #{inspect(fields)}"
    end
  end

  defp detect_decision_drift(decision_type, decision_data, _hr_policy) do
    # Use the core AI Drift system to detect if decision patterns are drifting
    # from historical baselines (e.g., hiring standards becoming more/less strict)

    # Last 90 days
    reference_data = get_historical_decisions(decision_type, 90)
    observed_data = [decision_data]

    # Convert HR decision data to numerical features for drift detection
    reference_features = Enum.map(reference_data, &extract_decision_features/1)
    observed_features = Enum.map(observed_data, &extract_decision_features/1)

    # Get calibration parameters for HR decisions
    _cal_params = get_hr_calibration_params()

    case Process.whereis(AiDrift.Production) do
      nil ->
        # Production system not available (likely in test environment)
        %{detected: false, probability: 0.0, threshold: 0.5}

      _pid ->
        case Production.detect_production(reference_features, observed_features, "hr_latest") do
          {:ok, decision} -> decision
          {:error, _} -> %{detected: false, probability: 0.0, threshold: 0.5}
        end
    end
  end

  defp extract_decision_features(decision_data) do
    # Convert HR decision data to numerical features for ML analysis
    base_features = [
      Map.get(decision_data, :score, 0.0),
      length(Map.get(decision_data, :decision_factors, [])),
      if(Map.get(decision_data, :decision) == :hired, do: 1.0, else: 0.0)
    ]

    # Add protected attribute distributions (anonymized)
    protected_features =
      decision_data
      |> Map.get(:protected_attributes, %{})
      |> Map.values()
      |> Enum.map(&anonymize_attribute/1)

    base_features ++ protected_features
  end

  defp anonymize_attribute(value) when is_binary(value) do
    # Convert protected attributes to numerical representation
    # without exposing actual values
    :crypto.hash(:sha256, value)
    |> :binary.decode_unsigned()
    |> rem(1000)
    |> Kernel./(1000.0)
  end

  defp anonymize_attribute(value) when is_number(value), do: value / 100.0
  defp anonymize_attribute(_), do: 0.0

  defp get_historical_decisions(_decision_type, _days) do
    # In production, this would query the audit trail database
    # For now, return mock data
    []
  end

  defp get_hr_calibration_params do
    # In production, these would be trained from historical HR decision data
    %{method: :isotonic, params: %{bins: 10, min_samples: 5}}
  end

  defp check_for_violations(analysis, state) do
    violations = []

    # Check bias score threshold
    violations =
      if analysis.bias_score > state.hr_specific.bias_threshold do
        [create_alert(:bias_violation, analysis) | violations]
      else
        violations
      end

    # Check fairness score threshold. Only meaningful when a real fairness
    # score was computed — fairness_analysis_quality == :limited means
    # fairness_score is the neutral 0.5 insufficient-data sentinel, not
    # evidence of an actual fairness problem (see the field's doc above).
    violations =
      if analysis.fairness_analysis_quality == :comprehensive and
           analysis.fairness_score < state.hr_specific.fairness_threshold do
        [create_alert(:fairness_violation, analysis) | violations]
      else
        violations
      end

    # Check compliance violations
    violations =
      if analysis.compliance_status == :compliant do
        violations
      else
        [create_alert(:compliance_violation, analysis) | violations]
      end

    # Check for drift detection
    violations =
      if analysis.drift_detected do
        [create_alert(:drift_detected, analysis) | violations]
      else
        violations
      end

    violations
  end

  defp create_alert(alert_type, analysis) do
    %{
      id: generate_alert_id(),
      type: alert_type,
      severity: determine_severity(alert_type, analysis),
      decision_id: analysis.decision_id,
      decision_type: analysis.decision_type,
      message: generate_alert_message(alert_type, analysis),
      timestamp: DateTime.utc_now(),
      status: :active,
      metadata: %{
        bias_score: analysis.bias_score,
        fairness_score: analysis.fairness_score,
        compliance_status: analysis.compliance_status,
        drift_probability: analysis.drift_probability
      }
    }
  end

  defp determine_severity(:bias_violation, analysis) do
    cond do
      analysis.bias_score > 0.2 -> :critical
      analysis.bias_score > 0.1 -> :high
      analysis.bias_score > 0.05 -> :medium
      true -> :low
    end
  end

  defp determine_severity(:fairness_violation, analysis) do
    cond do
      analysis.fairness_score < 0.7 -> :critical
      analysis.fairness_score < 0.85 -> :high
      analysis.fairness_score < 0.95 -> :medium
      true -> :low
    end
  end

  defp determine_severity(:compliance_violation, _analysis), do: :critical

  defp determine_severity(:drift_detected, analysis) do
    if analysis.drift_probability > 0.8, do: :high, else: :medium
  end

  defp generate_alert_message(alert_type, analysis) do
    case alert_type do
      :bias_violation ->
        "Potential bias detected in #{analysis.decision_type} decision (score: #{Float.round(analysis.bias_score, 3)})"

      :fairness_violation ->
        "Fairness threshold not met for #{analysis.decision_type} decision (score: #{Float.round(analysis.fairness_score, 3)})"

      :compliance_violation ->
        "Compliance violation detected for #{analysis.decision_type} decision (status: #{analysis.compliance_status})"

      :drift_detected ->
        "Decision pattern drift detected for #{analysis.decision_type} (probability: #{Float.round(analysis.drift_probability, 3)})"
    end
  end

  defp generate_recommendations(bias_analysis, fairness_analysis, compliance_analysis) do
    recommendations = []

    # Bias-specific recommendations
    recommendations =
      if bias_analysis.bias_score > 0.05 do
        [
          "Review decision criteria for potential bias against protected groups",
          "Consider additional reviewer involvement in decision process",
          "Analyze historical decisions for systematic bias patterns"
          | recommendations
        ]
      else
        recommendations
      end

    # Fairness-specific recommendations. Gated on analysis_quality for the
    # same reason as check_for_violations/2 above: an insufficient-data
    # fairness_score of 0.5 is not evidence a fairness problem exists.
    recommendations =
      if fairness_analysis.analysis_quality == :comprehensive and
           fairness_analysis.fairness_score < 0.95 do
        [
          "Standardize decision criteria and scoring methodology",
          "Implement structured interview or review processes",
          "Provide unconscious bias training for decision makers"
          | recommendations
        ]
      else
        recommendations
      end

    # Compliance-specific recommendations
    recommendations =
      if compliance_analysis.status == :compliant do
        recommendations
      else
        [
          "Ensure decision documentation meets regulatory requirements",
          "Review decision process against EEOC guidelines",
          "Consider legal review of decision criteria and process"
          | recommendations
        ]
      end

    Enum.uniq(recommendations)
  end

  defp initialize_analytics do
    %{
      total_decisions: 0,
      decisions_by_type: Map.new(@decision_types, &{&1, 0}),
      bias_violations: 0,
      fairness_violations: 0,
      # Decisions where fairness_analysis_quality was :limited — no real
      # fairness_score exists for these, so they're excluded from
      # fairness_violations/average_fairness_score below rather than
      # having the 0.5 insufficient-data sentinel silently poison both.
      fairness_insufficient_data_decisions: 0,
      compliance_violations: 0,
      drift_detections: 0,
      average_bias_score: 0.0,
      average_fairness_score: 0.0,
      fairness_scored_decisions: 0,
      last_updated: DateTime.utc_now()
    }
  end

  defp update_analytics(decision_type, analysis, current_analytics) do
    new_count = current_analytics.total_decisions + 1

    {fairness_violations, average_fairness_score, fairness_scored_decisions, fairness_insufficient_data_decisions} =
      if analysis.fairness_analysis_quality == :comprehensive do
        new_scored_count = current_analytics.fairness_scored_decisions + 1

        {
          current_analytics.fairness_violations + if(analysis.fairness_score < 0.95, do: 1, else: 0),
          update_average(current_analytics.average_fairness_score, analysis.fairness_score, new_scored_count),
          new_scored_count,
          current_analytics.fairness_insufficient_data_decisions
        }
      else
        {
          current_analytics.fairness_violations,
          current_analytics.average_fairness_score,
          current_analytics.fairness_scored_decisions,
          current_analytics.fairness_insufficient_data_decisions + 1
        }
      end

    %{
      current_analytics
      | total_decisions: new_count,
        decisions_by_type: Map.update(current_analytics.decisions_by_type, decision_type, 1, &(&1 + 1)),
        bias_violations: current_analytics.bias_violations + if(analysis.bias_score > 0.05, do: 1, else: 0),
        fairness_violations: fairness_violations,
        fairness_insufficient_data_decisions: fairness_insufficient_data_decisions,
        compliance_violations:
          current_analytics.compliance_violations + if(analysis.compliance_status == :compliant, do: 0, else: 1),
        drift_detections: current_analytics.drift_detections + if(analysis.drift_detected, do: 1, else: 0),
        average_bias_score: update_average(current_analytics.average_bias_score, analysis.bias_score, new_count),
        average_fairness_score: average_fairness_score,
        fairness_scored_decisions: fairness_scored_decisions,
        last_updated: DateTime.utc_now()
    }
  end

  defp update_average(_current_avg, new_value, 1), do: new_value / 1.0

  defp update_average(current_avg, new_value, count) do
    (current_avg * (count - 1) + new_value) / count
  end

  defp generate_hr_analytics(analytics, opts) do
    time_range = Keyword.get(opts, :time_range, :last_30_days)

    %{
      summary: %{
        total_decisions: analytics.total_decisions,
        violation_rate: calculate_violation_rate(analytics),
        average_bias_score: Float.round(analytics.average_bias_score, 3),
        # Averaged only over decisions with a real (analysis_quality:
        # :comprehensive) fairness score — see fairness_scored_decisions.
        average_fairness_score: Float.round(analytics.average_fairness_score, 3),
        fairness_scored_decisions: analytics.fairness_scored_decisions,
        fairness_insufficient_data_decisions: analytics.fairness_insufficient_data_decisions,
        time_range: time_range
      },
      decisions_by_type: analytics.decisions_by_type,
      violations: %{
        bias_violations: analytics.bias_violations,
        fairness_violations: analytics.fairness_violations,
        compliance_violations: analytics.compliance_violations,
        drift_detections: analytics.drift_detections
      },
      trends: generate_trend_analysis(analytics, time_range),
      compliance_status: %{
        frameworks: @compliance_frameworks,
        overall_status: determine_overall_compliance_status(analytics)
      }
    }
  end

  defp calculate_violation_rate(analytics) do
    if analytics.total_decisions > 0 do
      total_violations = analytics.bias_violations + analytics.fairness_violations + analytics.compliance_violations
      Float.round(total_violations / analytics.total_decisions, 3)
    else
      0.0
    end
  end

  defp generate_trend_analysis(_analytics, _time_range) do
    # In production, this would analyze trends over time
    %{
      bias_trend: :stable,
      fairness_trend: :improving,
      decision_volume_trend: :increasing
    }
  end

  defp determine_overall_compliance_status(analytics) do
    violation_rate = calculate_violation_rate(analytics)

    cond do
      violation_rate == 0.0 -> :fully_compliant
      violation_rate < 0.05 -> :mostly_compliant
      violation_rate < 0.1 -> :partially_compliant
      true -> :non_compliant
    end
  end

  defp generate_decision_id do
    "hr_dec_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_alert_id do
    "hr_alert_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end
end
