defmodule AiComplianceAudit.RemediationRoadmap do
  @moduledoc """
  Enterprise Remediation Roadmap Generator for AI Compliance.

  Transforms gap analysis findings into actionable remediation roadmaps
  with 90/180/365-day implementation timelines.

  ## Architecture

  - Priority-ordered remediation actions derived from gap severity and penalty exposure
  - Three planning horizons: Immediate (90d), Medium-term (180d), Long-term (365d)
  - Cost-benefit analysis with ROI estimation per remediation action
  - Dependency-aware sequencing (some actions depend on others completing first)
  - Resource allocation guidance (personnel, tooling, external services)
  - Milestone tracking with measurable compliance improvement targets

  ## Planning Horizons

  | Horizon | Timeline | Focus |
  |---------|----------|-------|
  | Immediate | 0-90 days | Critical/major gaps, quick wins, regulatory deadlines |
  | Medium-term | 91-180 days | Systematic improvements, process changes |
  | Long-term | 181-365 days | Optimization, continuous monitoring, maturity |
  """

  alias AiComplianceAudit.GapAnalysis

  require Logger

  @type remediation_action :: %{
          id: String.t(),
          gap_id: String.t(),
          title: String.t(),
          description: String.t(),
          priority: :p0_immediate | :p1_high | :p2_medium | :p3_low,
          horizon: :immediate | :medium_term | :long_term,
          estimated_cost_eur: non_neg_integer(),
          estimated_effort_days: pos_integer(),
          responsible_role: String.t(),
          dependencies: [String.t()],
          expected_score_improvement: float(),
          penalty_risk_reduction_eur: non_neg_integer(),
          roi_score: float(),
          milestones: [map()],
          resources_required: [map()],
          verification_criteria: [String.t()]
        }

  @type roadmap :: %{
          client: String.t(),
          generated_at: DateTime.t(),
          immediate_actions: [remediation_action()],
          medium_term_actions: [remediation_action()],
          long_term_actions: [remediation_action()],
          total_estimated_cost_eur: non_neg_integer(),
          total_estimated_effort_days: non_neg_integer(),
          expected_compliance_improvement: float(),
          total_penalty_risk_reduction_eur: non_neg_integer(),
          implementation_phases: [map()],
          resource_summary: map(),
          success_criteria: [String.t()]
        }

  # Cost model per remediation category - based on market rates for EU compliance consulting
  @category_cost_model %{
    risk_management: %{
      base_cost: 8_000,
      per_day: 1_200,
      role: "Risk Manager / Compliance Officer"
    },
    quality_management: %{base_cost: 6_000, per_day: 1_000, role: "Quality Assurance Lead"},
    data_governance: %{base_cost: 10_000, per_day: 1_400, role: "Data Protection Officer"},
    transparency: %{base_cost: 5_000, per_day: 800, role: "AI Ethics Officer"},
    human_oversight: %{base_cost: 4_000, per_day: 900, role: "Operations Manager"},
    technical_robustness: %{
      base_cost: 12_000,
      per_day: 1_500,
      role: "ML Engineer / Security Engineer"
    },
    security_measures: %{base_cost: 15_000, per_day: 1_600, role: "CISO / Security Architect"},
    incident_management: %{base_cost: 7_000, per_day: 1_100, role: "Incident Response Lead"},
    supply_chain: %{base_cost: 6_000, per_day: 1_000, role: "Vendor Risk Manager"},
    business_continuity: %{base_cost: 8_000, per_day: 1_200, role: "BCM Manager"},
    vulnerability_management: %{base_cost: 9_000, per_day: 1_300, role: "Vulnerability Manager"},
    training: %{base_cost: 3_000, per_day: 600, role: "Training Coordinator"},
    monitoring: %{base_cost: 7_000, per_day: 1_100, role: "SOC Analyst / Monitoring Lead"},
    general: %{base_cost: 5_000, per_day: 900, role: "Compliance Consultant"}
  }

  @doc """
  Generate comprehensive remediation roadmap from gap analysis results.

  ## Parameters

  - `gap_analysis` - Results from `GapAnalysis.analyze_gaps/3`
  - `audit_config` - Original audit configuration
  - `opts` - Roadmap generation options

  ## Returns

  `{:ok, roadmap()}` with prioritized remediation actions across three horizons
  """
  @spec generate_roadmap(GapAnalysis.gap_analysis_result(), map(), keyword()) ::
          {:ok, roadmap()} | {:error, term()}
  def generate_roadmap(gap_analysis, audit_config, opts \\ []) do
    gaps = gap_analysis.gaps

    actions =
      gaps
      |> Enum.map(&build_remediation_action/1)
      |> resolve_dependencies()
      |> sort_by_priority_and_roi()

    {immediate, medium_term, long_term} = partition_by_horizon(actions)

    phases = build_implementation_phases(immediate, medium_term, long_term)
    resource_summary = compute_resource_summary(actions)

    roadmap = %{
      client: Map.get(audit_config, :client, "Enterprise Client"),
      generated_at: DateTime.utc_now(),
      immediate_actions: immediate,
      medium_term_actions: medium_term,
      long_term_actions: long_term,
      total_estimated_cost_eur: Enum.reduce(actions, 0, &(&1.estimated_cost_eur + &2)),
      total_estimated_effort_days: Enum.reduce(actions, 0, &(&1.estimated_effort_days + &2)),
      expected_compliance_improvement: estimate_total_improvement(actions),
      total_penalty_risk_reduction_eur:
        Enum.reduce(actions, 0, &(&1.penalty_risk_reduction_eur + &2)),
      implementation_phases: phases,
      resource_summary: resource_summary,
      success_criteria: generate_success_criteria(actions, opts)
    }

    {:ok, roadmap}
  end

  @doc """
  Calculate cost-benefit analysis for a set of remediation actions.

  Returns ROI metrics and prioritized investment recommendations.
  """
  @spec cost_benefit_analysis([remediation_action()]) :: {:ok, map()}
  def cost_benefit_analysis(actions) do
    total_cost = Enum.reduce(actions, 0, &(&1.estimated_cost_eur + &2))
    total_risk_reduction = Enum.reduce(actions, 0, &(&1.penalty_risk_reduction_eur + &2))
    roi = if total_cost > 0, do: Float.round(total_risk_reduction / total_cost, 2), else: 0.0

    analysis = %{
      total_investment_eur: total_cost,
      total_risk_reduction_eur: total_risk_reduction,
      roi_ratio: roi,
      breakeven_months: estimate_breakeven(total_cost, total_risk_reduction),
      top_roi_actions: actions |> Enum.sort_by(& &1.roi_score, :desc) |> Enum.take(5),
      investment_by_horizon: %{
        immediate: sum_cost(actions, :immediate),
        medium_term: sum_cost(actions, :medium_term),
        long_term: sum_cost(actions, :long_term)
      }
    }

    {:ok, analysis}
  end

  # --- Private Implementation ---

  defp build_remediation_action(gap) do
    cost_model =
      Map.get(@category_cost_model, gap.remediation_category, @category_cost_model.general)

    estimated_cost = cost_model.base_cost + cost_model.per_day * gap.estimated_effort_days
    penalty_reduction = round(gap.penalty_exposure_eur * 0.7)
    roi = if estimated_cost > 0, do: Float.round(penalty_reduction / estimated_cost, 2), else: 0.0
    horizon = determine_horizon(gap.severity)
    priority = determine_priority(gap.severity, roi)

    %{
      id: "REM-#{gap.framework}-#{gap.requirement}-#{:erlang.unique_integer([:positive])}",
      gap_id: gap.id,
      title: build_action_title(gap),
      description: build_action_description(gap, cost_model),
      priority: priority,
      horizon: horizon,
      estimated_cost_eur: estimated_cost,
      estimated_effort_days: gap.estimated_effort_days,
      responsible_role: cost_model.role,
      dependencies: derive_dependencies(gap),
      expected_score_improvement: estimate_score_improvement(gap),
      penalty_risk_reduction_eur: penalty_reduction,
      roi_score: roi,
      milestones: generate_milestones(gap, horizon),
      resources_required: determine_resources(gap, cost_model),
      verification_criteria: generate_verification_criteria(gap)
    }
  end

  defp determine_horizon(:critical), do: :immediate
  defp determine_horizon(:major), do: :immediate
  defp determine_horizon(:minor), do: :medium_term
  defp determine_horizon(:observation), do: :long_term

  defp determine_priority(:critical, _roi), do: :p0_immediate
  defp determine_priority(:major, roi) when roi > 2.0, do: :p0_immediate
  defp determine_priority(:major, _roi), do: :p1_high
  defp determine_priority(:minor, _roi), do: :p2_medium
  defp determine_priority(:observation, _roi), do: :p3_low

  defp build_action_title(gap) do
    "Remediate #{gap.requirement_label} (#{framework_short_name(gap.framework)})"
  end

  defp build_action_description(gap, cost_model) do
    "Address #{severity_text(gap.severity)} gap in #{gap.requirement_label} " <>
      "(current: #{Float.round(gap.current_score * 100, 1)}%, target: #{Float.round(gap.target_score * 100, 1)}%). " <>
      "Regulatory reference: #{gap.regulatory_reference}. " <>
      "Assign to #{cost_model.role}."
  end

  defp estimate_score_improvement(gap) do
    # Conservative improvement estimate: close 60% of gap
    Float.round(gap.gap_magnitude * 0.6, 4)
  end

  defp derive_dependencies(gap) do
    # Critical gaps in risk management should be resolved before other categories
    case gap.remediation_category do
      :risk_management -> []
      :quality_management -> ["risk_management"]
      :data_governance -> ["risk_management"]
      :transparency -> ["data_governance"]
      :human_oversight -> ["risk_management"]
      :technical_robustness -> ["risk_management", "quality_management"]
      _ -> []
    end
  end

  defp generate_milestones(gap, horizon) do
    base_milestones = [
      %{
        name: "Gap assessment validated",
        target_day: 7,
        description: "Confirm gap details and remediation approach with stakeholders"
      },
      %{
        name: "Remediation plan approved",
        target_day: 14,
        description: "Management sign-off on remediation approach and resource allocation"
      }
    ]

    horizon_milestones =
      case horizon do
        :immediate ->
          [
            %{
              name: "Initial remediation complete",
              target_day: 45,
              description: "Core remediation actions implemented"
            },
            %{
              name: "Verification & evidence collection",
              target_day: 75,
              description: "Verify compliance improvement and collect audit evidence"
            },
            %{
              name: "Compliance target achieved",
              target_day: 90,
              description:
                "#{gap.requirement_label} meets #{Float.round(gap.target_score * 100, 1)}% threshold"
            }
          ]

        :medium_term ->
          [
            %{
              name: "Process changes designed",
              target_day: 60,
              description: "Updated processes and controls documented"
            },
            %{
              name: "Implementation complete",
              target_day: 120,
              description: "All process changes deployed and operational"
            },
            %{
              name: "Compliance validated",
              target_day: 180,
              description: "#{gap.requirement_label} verified at target level"
            }
          ]

        :long_term ->
          [
            %{
              name: "Maturity assessment",
              target_day: 120,
              description: "Evaluate current maturity and optimization opportunities"
            },
            %{
              name: "Continuous monitoring deployed",
              target_day: 240,
              description: "Automated compliance monitoring operational"
            },
            %{
              name: "Target maturity achieved",
              target_day: 365,
              description: "#{gap.requirement_label} at optimized maturity level"
            }
          ]
      end

    base_milestones ++ horizon_milestones
  end

  defp determine_resources(gap, cost_model) do
    base_resources = [
      %{
        type: :personnel,
        role: cost_model.role,
        allocation_pct: 50,
        duration_days: gap.estimated_effort_days
      }
    ]

    category_resources =
      case gap.remediation_category do
        :technical_robustness ->
          [
            %{
              type: :tooling,
              description: "Security testing tools and infrastructure",
              estimated_cost_eur: 5_000
            }
          ]

        :security_measures ->
          [
            %{
              type: :tooling,
              description: "Security monitoring and SIEM integration",
              estimated_cost_eur: 8_000
            }
          ]

        :training ->
          [
            %{
              type: :external_service,
              description: "Training materials and delivery",
              estimated_cost_eur: 2_000
            }
          ]

        _ ->
          []
      end

    base_resources ++ category_resources
  end

  defp generate_verification_criteria(gap) do
    [
      "#{gap.requirement_label} compliance score >= #{Float.round(gap.target_score * 100, 1)}%",
      "Evidence of implementation documented and signed off",
      "Independent verification by compliance officer",
      "Regulatory reference #{gap.regulatory_reference} requirements satisfied"
    ]
  end

  defp resolve_dependencies(actions) do
    # Tag actions with resolved dependency IDs
    Enum.map(actions, fn action ->
      resolved_deps =
        action.dependencies
        |> Enum.flat_map(fn dep_category ->
          actions
          |> Enum.filter(fn a ->
            a.gap_id != action.gap_id and
              String.contains?(a.gap_id, to_string(dep_category))
          end)
          |> Enum.map(& &1.id)
        end)

      %{action | dependencies: resolved_deps}
    end)
  end

  defp sort_by_priority_and_roi(actions) do
    priority_order = %{p0_immediate: 0, p1_high: 1, p2_medium: 2, p3_low: 3}

    Enum.sort_by(actions, fn a ->
      {Map.get(priority_order, a.priority, 99), -a.roi_score}
    end)
  end

  defp partition_by_horizon(actions) do
    immediate = Enum.filter(actions, &(&1.horizon == :immediate))
    medium_term = Enum.filter(actions, &(&1.horizon == :medium_term))
    long_term = Enum.filter(actions, &(&1.horizon == :long_term))
    {immediate, medium_term, long_term}
  end

  defp build_implementation_phases(immediate, medium_term, long_term) do
    [
      %{
        phase: 1,
        name: "Immediate Remediation (0-90 days)",
        description: "Address critical and major compliance gaps with highest regulatory risk",
        actions_count: length(immediate),
        estimated_cost_eur: Enum.reduce(immediate, 0, &(&1.estimated_cost_eur + &2)),
        key_deliverables: immediate |> Enum.take(3) |> Enum.map(& &1.title),
        success_metric: "All critical gaps closed, major gaps at 60%+ progress"
      },
      %{
        phase: 2,
        name: "Systematic Improvement (91-180 days)",
        description: "Implement process changes and system improvements for minor gaps",
        actions_count: length(medium_term),
        estimated_cost_eur: Enum.reduce(medium_term, 0, &(&1.estimated_cost_eur + &2)),
        key_deliverables: medium_term |> Enum.take(3) |> Enum.map(& &1.title),
        success_metric: "All frameworks above 70% compliance, processes documented"
      },
      %{
        phase: 3,
        name: "Optimization & Maturity (181-365 days)",
        description: "Continuous improvement, monitoring deployment, maturity optimization",
        actions_count: length(long_term),
        estimated_cost_eur: Enum.reduce(long_term, 0, &(&1.estimated_cost_eur + &2)),
        key_deliverables: long_term |> Enum.take(3) |> Enum.map(& &1.title),
        success_metric: "All frameworks above target thresholds, continuous monitoring active"
      }
    ]
  end

  defp compute_resource_summary(actions) do
    roles = actions |> Enum.map(& &1.responsible_role) |> Enum.frequencies()
    total_person_days = Enum.reduce(actions, 0, &(&1.estimated_effort_days + &2))

    %{
      unique_roles_required: map_size(roles),
      role_allocation: roles,
      total_person_days: total_person_days,
      estimated_fte_equivalent: Float.round(total_person_days / 220, 1)
    }
  end

  defp estimate_total_improvement(actions) do
    if Enum.empty?(actions) do
      0.0
    else
      total = Enum.reduce(actions, 0.0, &(&1.expected_score_improvement + &2))
      Float.round(total / length(actions), 4)
    end
  end

  defp generate_success_criteria(actions, _opts) do
    base = [
      "All critical compliance gaps closed within 90 days",
      "Overall compliance score improvement of at least 15 percentage points",
      "Regulatory penalty exposure reduced by at least 50%"
    ]

    if Enum.any?(actions, &(&1.horizon == :long_term)) do
      base ++ ["Continuous compliance monitoring system operational within 12 months"]
    else
      base
    end
  end

  defp estimate_breakeven(cost, risk_reduction) when cost > 0 do
    # 30% probability of penalty realization
    annual_savings = risk_reduction * 0.3

    if annual_savings > 0 do
      round(cost / (annual_savings / 12))
    else
      0
    end
  end

  defp estimate_breakeven(_, _), do: 0

  defp sum_cost(actions, horizon) do
    actions
    |> Enum.filter(&(&1.horizon == horizon))
    |> Enum.reduce(0, &(&1.estimated_cost_eur + &2))
  end

  defp framework_short_name(:ai_act), do: "AI Act"
  defp framework_short_name(:nis2), do: "NIS2"
  defp framework_short_name(:zkb), do: "ZKB"
  defp framework_short_name(:gdpr), do: "GDPR"
  defp framework_short_name(f), do: to_string(f)

  defp severity_text(:critical), do: "critical"
  defp severity_text(:major), do: "major"
  defp severity_text(:minor), do: "minor"
  defp severity_text(:observation), do: "observation-level"
end
