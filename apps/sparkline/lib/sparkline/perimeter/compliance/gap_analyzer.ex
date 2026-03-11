defmodule Sparkline.Perimeter.Compliance.GapAnalyzer do
  @moduledoc """
  Analyzes compliance gaps against Czech ZKB requirements and generates remediation roadmaps.
  Provides automated gap detection, prioritization, and remediation planning.
  """

  # Finding schema module for structured security findings
  # alias Sparkline.Perimeter.Finding
  alias Sparkline.Perimeter.Compliance.ZKBMapper

  @doc """
  Performs comprehensive gap analysis for an organization's security posture.
  """
  def analyze_gaps(findings, organization_context \\ %{}) do
    # Get ZKB mapping for all findings
    zkb_analysis = ZKBMapper.perform_gap_analysis(findings)

    # Enhance with organizational context
    enhanced_analysis = enhance_with_context(zkb_analysis, organization_context)

    # Generate remediation priorities
    priorities = generate_remediation_priorities(enhanced_analysis)

    # Calculate compliance scores
    scores = calculate_compliance_scores(enhanced_analysis)

    # Generate automated recommendations
    recommendations = generate_automated_recommendations(enhanced_analysis, organization_context)

    %{
      timestamp: DateTime.utc_now(),
      organization: organization_context[:name] || "Unknown",
      summary: build_gap_summary(enhanced_analysis, scores),
      detailed_gaps: enhanced_analysis.paragraph_gaps,
      compliance_scores: scores,
      remediation_priorities: priorities,
      recommendations: recommendations,
      estimated_remediation: estimate_remediation_effort(enhanced_analysis),
      risk_assessment: perform_risk_assessment(enhanced_analysis, findings),
      maturity_level: determine_maturity_level(scores),
      certification_readiness: assess_certification_readiness(scores, enhanced_analysis)
    }
  end

  @doc """
  Generates a remediation roadmap with timeline and resource allocation.
  """
  def generate_remediation_roadmap(gap_analysis, constraints \\ %{}) do
    budget = Map.get(constraints, :budget, :unlimited)
    # days
    timeline = Map.get(constraints, :timeline, 365)
    resources = Map.get(constraints, :resources, %{})

    phases = build_remediation_phases(gap_analysis, timeline)
    resource_plan = allocate_resources(phases, resources)
    cost_estimate = calculate_costs(phases, budget)

    %{
      roadmap_id: Ecto.UUID.generate(),
      created_at: DateTime.utc_now(),
      phases: phases,
      resource_allocation: resource_plan,
      cost_estimate: cost_estimate,
      timeline: %{
        total_days: timeline,
        phases: Enum.map(phases, & &1.duration),
        milestones: generate_milestones(phases)
      },
      success_metrics: define_success_metrics(phases),
      risk_mitigation: plan_risk_mitigation(gap_analysis),
      dependencies: identify_dependencies(phases),
      quick_wins: identify_quick_wins(gap_analysis)
    }
  end

  @doc """
  Performs comparative analysis against industry benchmarks.
  """
  def benchmark_analysis(gap_analysis, industry \\ :general) do
    benchmarks = get_industry_benchmarks(industry)

    comparison =
      Enum.map(gap_analysis.compliance_scores, fn {category, score} ->
        benchmark = Map.get(benchmarks, category, 70.0)

        %{
          category: category,
          current_score: score,
          benchmark: benchmark,
          delta: score - benchmark,
          status: determine_benchmark_status(score, benchmark),
          percentile: calculate_percentile(score, industry)
        }
      end)

    %{
      industry: industry,
      comparison: comparison,
      overall_position: calculate_overall_position(comparison),
      strengths: identify_strengths(comparison),
      weaknesses: identify_weaknesses(comparison),
      peer_comparison: generate_peer_comparison(gap_analysis, industry)
    }
  end

  @doc """
  Generates executive dashboard data for compliance status.
  """
  def generate_executive_dashboard(gap_analysis, historical_data \\ []) do
    current_score = gap_analysis.compliance_scores.overall
    trend = calculate_trend(current_score, historical_data)

    %{
      headline_metrics: %{
        overall_compliance: current_score,
        critical_gaps: count_critical_gaps(gap_analysis),
        high_risk_items: count_high_risk_items(gap_analysis),
        estimated_completion: estimate_completion_date(gap_analysis)
      },
      trend_analysis: trend,
      paragraph_summary: summarize_paragraph_compliance(gap_analysis),
      top_risks: identify_top_risks(gap_analysis),
      recommended_actions: get_top_recommendations(gap_analysis, 5),
      compliance_trajectory: project_compliance_trajectory(gap_analysis, historical_data),
      investment_required: calculate_investment_requirement(gap_analysis),
      roi_projection: project_roi(gap_analysis)
    }
  end

  @doc """
  Generates detailed technical gap report for implementation teams.
  """
  def generate_technical_report(gap_analysis, findings) do
    technical_gaps = identify_technical_gaps(gap_analysis, findings)

    %{
      technical_controls: analyze_technical_controls(technical_gaps),
      missing_capabilities: identify_missing_capabilities(technical_gaps),
      architecture_gaps: analyze_architecture_gaps(technical_gaps),
      tooling_requirements: determine_tooling_needs(technical_gaps),
      integration_points: identify_integration_requirements(technical_gaps),
      implementation_guide: generate_implementation_guide(technical_gaps),
      testing_requirements: define_testing_requirements(technical_gaps),
      monitoring_gaps: analyze_monitoring_gaps(technical_gaps)
    }
  end

  # Private functions

  defp enhance_with_context(zkb_analysis, organization_context) do
    Map.update(zkb_analysis, :paragraph_gaps, [], fn gaps ->
      Enum.map(gaps, fn gap ->
        Map.merge(gap, %{
          business_impact: assess_business_impact(gap, organization_context),
          regulatory_risk: assess_regulatory_risk(gap, organization_context),
          implementation_complexity: assess_implementation_complexity(gap, organization_context)
        })
      end)
    end)
  end

  defp generate_remediation_priorities(analysis) do
    analysis.paragraph_gaps
    |> Enum.map(fn gap ->
      %{
        paragraph: gap.paragraph,
        priority_score: calculate_priority_score(gap),
        effort_estimate: estimate_effort(gap),
        quick_win: is_quick_win?(gap),
        dependencies: identify_gap_dependencies(gap)
      }
    end)
    |> Enum.sort_by(& &1.priority_score, :desc)
  end

  defp identify_gap_dependencies(_gap) do
    # Gap dependency identification: returns empty until compliance dependency graph is built
    []
  end

  defp calculate_compliance_scores(analysis) do
    paragraph_scores =
      Enum.map(analysis.paragraph_gaps, fn gap ->
        {gap.paragraph, gap.coverage_percentage}
      end)
      |> Map.new()

    overall_score = analysis.overall_compliance

    category_scores = %{
      incident_management: calculate_category_score(["85", "92"], paragraph_scores),
      security_controls: calculate_category_score(["86", "89", "90"], paragraph_scores),
      risk_management: calculate_category_score(["87"], paragraph_scores),
      supply_chain: calculate_category_score(["88"], paragraph_scores),
      business_continuity: calculate_category_score(["91"], paragraph_scores)
    }

    Map.merge(category_scores, %{
      overall: overall_score,
      paragraph_scores: paragraph_scores
    })
  end

  defp calculate_category_score(paragraphs, paragraph_scores) do
    scores = Enum.map(paragraphs, &Map.get(paragraph_scores, &1, 0))

    if scores != [] do
      Enum.sum(scores) / length(scores)
    else
      0.0
    end
  end

  defp generate_automated_recommendations(analysis, context) do
    base_recommendations = generate_base_recommendations(analysis)
    contextual_recommendations = generate_contextual_recommendations(analysis, context)
    strategic_recommendations = generate_strategic_recommendations(analysis)

    (base_recommendations ++ contextual_recommendations ++ strategic_recommendations)
    |> Enum.uniq()
    |> Enum.sort_by(&recommendation_priority/1, :desc)
    |> Enum.take(10)
  end

  defp generate_base_recommendations(analysis) do
    critical_gaps =
      Enum.filter(analysis.paragraph_gaps, &(&1.compliance_status == :non_compliant))

    Enum.flat_map(critical_gaps, fn gap ->
      [
        %{
          type: :critical,
          paragraph: gap.paragraph,
          title: "Address critical gap in #{gap.title_en}",
          description:
            "Immediate action required for paragraph #{gap.paragraph} with only #{gap.coverage_percentage}% compliance",
          effort: :high,
          impact: :critical,
          timeline: "Immediate"
        }
      ]
    end)
  end

  defp generate_contextual_recommendations(_analysis, context) do
    industry_specific =
      case Map.get(context, :industry) do
        :financial ->
          [
            %{
              type: :industry,
              title: "Enhance transaction monitoring",
              description: "Financial sector requires enhanced monitoring per ZKB §90",
              effort: :medium,
              impact: :high,
              timeline: "30 days"
            }
          ]

        :healthcare ->
          [
            %{
              type: :industry,
              title: "Strengthen patient data protection",
              description: "Healthcare compliance requires additional data protection measures",
              effort: :high,
              impact: :critical,
              timeline: "60 days"
            }
          ]

        _ ->
          []
      end

    industry_specific
  end

  defp generate_strategic_recommendations(analysis) do
    if analysis.overall_compliance < 50 do
      [
        %{
          type: :strategic,
          title: "Implement comprehensive security program",
          description:
            "Low overall compliance requires systematic security program implementation",
          effort: :very_high,
          impact: :critical,
          timeline: "6 months"
        },
        %{
          type: :strategic,
          title: "Consider external security assessment",
          description: "Engage third-party security firm for comprehensive assessment",
          effort: :medium,
          impact: :high,
          timeline: "2 weeks"
        }
      ]
    else
      []
    end
  end

  defp build_gap_summary(analysis, scores) do
    %{
      total_gaps: length(Enum.filter(analysis.paragraph_gaps, &(&1.coverage_percentage < 100))),
      critical_gaps: length(analysis.critical_gaps),
      overall_compliance: scores.overall,
      paragraphs_analyzed: length(analysis.paragraph_gaps),
      fully_compliant_paragraphs:
        length(Enum.filter(analysis.paragraph_gaps, &(&1.coverage_percentage == 100))),
      risk_level: determine_overall_risk_level(scores.overall)
    }
  end

  defp estimate_remediation_effort(analysis) do
    total_hours =
      Enum.reduce(analysis.paragraph_gaps, 0, fn gap, acc ->
        missing_count = length(gap.missing_requirements)
        hours_per_requirement = estimate_hours_per_requirement(gap)
        acc + missing_count * hours_per_requirement
      end)

    %{
      total_hours: total_hours,
      team_months: Float.round(total_hours / 160, 1),
      estimated_cost_eur: total_hours * 150,
      complexity: determine_complexity(total_hours),
      recommended_team_size: recommend_team_size(total_hours)
    }
  end

  defp estimate_hours_per_requirement(gap) do
    base_hours =
      case gap.compliance_status do
        :non_compliant -> 80
        :significant_gaps -> 40
        :partial_compliance -> 20
        _ -> 10
      end

    # Adjust based on complexity
    if Map.get(gap, :implementation_complexity) == :high do
      base_hours * 1.5
    else
      base_hours
    end
  end

  defp perform_risk_assessment(analysis, findings) do
    risk_factors = [
      assess_data_breach_risk(findings),
      assess_operational_risk(analysis),
      assess_regulatory_risk(analysis),
      assess_reputational_risk(analysis)
    ]

    %{
      overall_risk: calculate_overall_risk(risk_factors),
      risk_factors: risk_factors,
      risk_matrix: build_risk_matrix(risk_factors),
      mitigation_priority: prioritize_risk_mitigation(risk_factors)
    }
  end

  defp assess_data_breach_risk(findings) do
    critical_findings = Enum.filter(findings, &(&1.severity in [:critical, :high]))

    %{
      category: :data_breach,
      level: if(length(critical_findings) > 10, do: :critical, else: :high),
      score: min(100, length(critical_findings) * 10),
      contributing_factors: Enum.take(critical_findings, 5)
    }
  end

  defp assess_operational_risk(analysis) do
    continuity_gap = Enum.find(analysis.paragraph_gaps, &(&1.paragraph == "91"))

    %{
      category: :operational,
      level:
        if(continuity_gap && continuity_gap.coverage_percentage < 50, do: :high, else: :medium),
      score: if(continuity_gap, do: 100 - continuity_gap.coverage_percentage, else: 30)
    }
  end

  defp assess_regulatory_risk(analysis) do
    reporting_gap = Enum.find(analysis.paragraph_gaps, &(&1.paragraph == "92"))

    %{
      category: :regulatory,
      level: if(reporting_gap && reporting_gap.coverage_percentage < 70, do: :high, else: :low),
      score: if(reporting_gap, do: 100 - reporting_gap.coverage_percentage, else: 20)
    }
  end

  defp assess_reputational_risk(analysis) do
    %{
      category: :reputational,
      level: if(analysis.overall_compliance < 60, do: :high, else: :medium),
      score: max(0, 100 - analysis.overall_compliance)
    }
  end

  defp determine_maturity_level(scores) do
    overall = scores.overall

    cond do
      overall >= 95 -> :optimized
      overall >= 80 -> :managed
      overall >= 60 -> :defined
      overall >= 40 -> :developing
      true -> :initial
    end
  end

  defp assess_certification_readiness(scores, analysis) do
    readiness_score = calculate_readiness_score(scores, analysis)

    %{
      ready_for_certification: readiness_score >= 85,
      readiness_score: readiness_score,
      blocking_issues: identify_blocking_issues(analysis),
      estimated_time_to_ready: estimate_time_to_certification(readiness_score, analysis),
      pre_audit_recommendations: generate_pre_audit_recommendations(analysis)
    }
  end

  defp calculate_readiness_score(scores, analysis) do
    # No critical gaps
    critical_penalty = length(analysis.critical_gaps) * 10

    # Overall compliance
    base_score = scores.overall

    # Adjust for critical gaps
    max(0, base_score - critical_penalty)
  end

  defp build_remediation_phases(gap_analysis, timeline) do
    gaps =
      gap_analysis.detailed_gaps
      |> Enum.sort_by(fn gap ->
        priority =
          case gap.compliance_status do
            :non_compliant -> 1
            :significant_gaps -> 2
            :partial_compliance -> 3
            _ -> 4
          end

        {priority, -gap.coverage_percentage}
      end)

    # Distribute gaps across phases
    phase_count = min(4, max(1, div(timeline, 90)))
    gaps_per_phase = div(length(gaps) + phase_count - 1, phase_count)

    gaps
    |> Enum.chunk_every(gaps_per_phase)
    |> Enum.with_index(1)
    |> Enum.map(fn {phase_gaps, index} ->
      %{
        phase_number: index,
        name: "Phase #{index}: #{phase_name(index)}",
        duration: div(timeline, phase_count),
        gaps: phase_gaps,
        objectives: define_phase_objectives(phase_gaps),
        deliverables: define_phase_deliverables(phase_gaps),
        success_criteria: define_success_criteria(phase_gaps)
      }
    end)
  end

  defp phase_name(1), do: "Critical Gap Remediation"
  defp phase_name(2), do: "Core Compliance Implementation"
  defp phase_name(3), do: "Enhancement and Optimization"
  defp phase_name(_), do: "Continuous Improvement"

  defp allocate_resources(phases, available_resources) do
    Enum.map(phases, fn phase ->
      required = calculate_required_resources(phase)
      allocated = allocate_available_resources(required, available_resources)

      %{
        phase: phase.phase_number,
        required_resources: required,
        allocated_resources: allocated,
        resource_gap: calculate_resource_gap(required, allocated)
      }
    end)
  end

  defp calculate_costs(phases, budget_constraint) do
    phase_costs =
      Enum.map(phases, fn phase ->
        base_cost = estimate_phase_cost(phase)

        %{
          phase: phase.phase_number,
          estimated_cost: base_cost,
          cost_breakdown: break_down_costs(phase)
        }
      end)

    total_cost = Enum.reduce(phase_costs, 0, &(&1.estimated_cost + &2))

    %{
      total_estimated_cost: total_cost,
      phase_costs: phase_costs,
      budget_status:
        if(budget_constraint == :unlimited or total_cost <= budget_constraint,
          do: :within_budget,
          else: :over_budget
        ),
      cost_optimization_opportunities: identify_cost_optimizations(phases)
    }
  end

  defp estimate_phase_cost(phase) do
    base_hours = length(phase.gaps) * 40
    hourly_rate = 150
    base_hours * hourly_rate
  end

  defp generate_milestones(phases) do
    Enum.flat_map(phases, fn phase ->
      [
        %{
          phase: phase.phase_number,
          milestone: "Phase #{phase.phase_number} Kickoff",
          day: (phase.phase_number - 1) * phase.duration
        },
        %{
          phase: phase.phase_number,
          milestone: "Phase #{phase.phase_number} Completion",
          day: phase.phase_number * phase.duration
        }
      ]
    end)
  end

  defp define_success_metrics(phases) do
    %{
      compliance_improvement: calculate_expected_improvement(phases),
      risk_reduction: calculate_expected_risk_reduction(phases),
      kpis: define_kpis(phases),
      measurement_frequency: "Monthly",
      reporting_cadence: "Quarterly"
    }
  end

  defp plan_risk_mitigation(gap_analysis) do
    risks = identify_implementation_risks(gap_analysis)

    Enum.map(risks, fn risk ->
      %{
        risk: risk,
        mitigation_strategy: determine_mitigation_strategy(risk),
        contingency_plan: develop_contingency_plan(risk),
        monitoring_approach: define_risk_monitoring(risk)
      }
    end)
  end

  defp identify_dependencies(phases) do
    Enum.flat_map(phases, fn phase ->
      Enum.map(phase.gaps, fn gap ->
        %{
          gap: gap.paragraph,
          dependencies: determine_gap_dependencies(gap),
          phase: phase.phase_number
        }
      end)
    end)
  end

  defp identify_quick_wins(gap_analysis) do
    gap_analysis.detailed_gaps
    |> Enum.filter(&is_quick_win?/1)
    |> Enum.take(10)
    |> Enum.map(fn gap ->
      %{
        paragraph: gap.paragraph,
        title: gap.title_en,
        current_coverage: gap.coverage_percentage,
        effort: "Low (< 1 week)",
        impact: "Immediate compliance improvement"
      }
    end)
  end

  defp is_quick_win?(gap) do
    gap.coverage_percentage >= 80 and
      length(gap.missing_requirements) <= 2
  end

  defp get_industry_benchmarks(industry) do
    case industry do
      :financial ->
        %{
          incident_management: 85,
          security_controls: 90,
          risk_management: 88,
          supply_chain: 75,
          business_continuity: 92
        }

      :healthcare ->
        %{
          incident_management: 80,
          security_controls: 85,
          risk_management: 82,
          supply_chain: 70,
          business_continuity: 88
        }

      _ ->
        %{
          incident_management: 70,
          security_controls: 75,
          risk_management: 72,
          supply_chain: 65,
          business_continuity: 78
        }
    end
  end

  defp calculate_priority_score(gap) do
    base_score = 100 - gap.coverage_percentage

    multiplier =
      case gap.compliance_status do
        :non_compliant -> 2.0
        :significant_gaps -> 1.5
        :partial_compliance -> 1.2
        _ -> 1.0
      end

    base_score * multiplier
  end

  defp estimate_effort(gap) do
    missing_count = length(gap.missing_requirements)

    cond do
      missing_count == 0 -> :none
      missing_count <= 2 -> :low
      missing_count <= 5 -> :medium
      missing_count <= 10 -> :high
      true -> :very_high
    end
  end

  defp determine_gap_dependencies(gap) do
    # Determine which other paragraphs need to be addressed first
    case gap.paragraph do
      # Incident reporting depends on detection and monitoring
      "92" -> ["85", "90"]
      # Business continuity depends on controls and risk management
      "91" -> ["86", "87"]
      # Monitoring depends on security controls
      "90" -> ["86"]
      _ -> []
    end
  end

  defp assess_business_impact(gap, context) do
    if Map.get(context, :critical_systems) && gap.paragraph in ["91", "85"] do
      :critical
    else
      :standard
    end
  end

  defp assess_regulatory_risk(gap, _context) do
    if gap.paragraph in ["92", "85"] and gap.compliance_status == :non_compliant do
      :high
    else
      :medium
    end
  end

  defp assess_implementation_complexity(gap, context) do
    if Map.get(context, :legacy_systems) && gap.paragraph in ["86", "89", "90"] do
      :high
    else
      :medium
    end
  end

  defp recommendation_priority(recommendation) do
    impact_score =
      case recommendation.impact do
        :critical -> 4
        :high -> 3
        :medium -> 2
        :low -> 1
      end

    effort_score =
      case recommendation.effort do
        :very_high -> 1
        :high -> 2
        :medium -> 3
        :low -> 4
      end

    impact_score * effort_score
  end

  defp determine_overall_risk_level(compliance_score) do
    cond do
      compliance_score >= 90 -> :low
      compliance_score >= 70 -> :medium
      compliance_score >= 50 -> :high
      true -> :critical
    end
  end

  defp determine_complexity(total_hours) do
    cond do
      total_hours < 200 -> :low
      total_hours < 1000 -> :medium
      total_hours < 5000 -> :high
      true -> :very_high
    end
  end

  defp recommend_team_size(total_hours) do
    cond do
      total_hours < 500 -> 2
      total_hours < 2000 -> 4
      total_hours < 5000 -> 8
      true -> 12
    end
  end

  defp calculate_overall_risk(risk_factors) do
    max_risk = Enum.max_by(risk_factors, & &1.score)
    avg_score = Enum.sum(Enum.map(risk_factors, & &1.score)) / length(risk_factors)

    %{
      level: max_risk.level,
      score: Float.round(avg_score, 2),
      primary_risk: max_risk.category
    }
  end

  defp build_risk_matrix(risk_factors) do
    Enum.map(risk_factors, fn factor ->
      %{
        category: factor.category,
        likelihood: estimate_likelihood(factor),
        impact: factor.level,
        risk_score: factor.score
      }
    end)
  end

  defp estimate_likelihood(risk_factor) do
    cond do
      risk_factor.score >= 80 -> :very_likely
      risk_factor.score >= 60 -> :likely
      risk_factor.score >= 40 -> :possible
      risk_factor.score >= 20 -> :unlikely
      true -> :rare
    end
  end

  defp prioritize_risk_mitigation(risk_factors) do
    risk_factors
    |> Enum.sort_by(& &1.score, :desc)
    |> Enum.take(3)
    |> Enum.map(& &1.category)
  end

  defp identify_blocking_issues(analysis) do
    analysis.critical_gaps
    |> Enum.map(fn gap ->
      %{
        paragraph: gap.paragraph,
        issue: "Critical non-compliance in #{gap.title_en}",
        severity: :blocking
      }
    end)
  end

  defp estimate_time_to_certification(readiness_score, analysis) do
    gap_factor = length(analysis.critical_gaps) * 30
    base_days = (100 - readiness_score) / 100 * 365

    round(base_days + gap_factor)
  end

  defp generate_pre_audit_recommendations(analysis) do
    recommendations = []

    recommendations =
      if analysis.critical_gaps != [] do
        recommendations ++ ["Address all critical compliance gaps before audit"]
      else
        recommendations
      end

    recommendations =
      if analysis.overall_compliance < 85 do
        recommendations ++ ["Improve overall compliance to at least 85%"]
      else
        recommendations
      end

    recommendations ++
      [
        "Document all security controls and procedures",
        "Conduct internal pre-audit assessment",
        "Prepare evidence packages for all requirements"
      ]
  end

  defp count_critical_gaps(gap_analysis) do
    length(
      gap_analysis.detailed_gaps
      |> Enum.filter(&(&1.compliance_status == :non_compliant))
    )
  end

  defp count_high_risk_items(gap_analysis) do
    if Map.get(gap_analysis, :risk_assessment) do
      Enum.count(gap_analysis.risk_assessment.risk_factors, &(&1.level in [:critical, :high]))
    else
      0
    end
  end

  defp estimate_completion_date(gap_analysis) do
    if Map.get(gap_analysis, :estimated_remediation) do
      months = gap_analysis.estimated_remediation.team_months
      DateTime.utc_now() |> DateTime.add(round(months * 30), :day)
    else
      nil
    end
  end

  defp calculate_trend(current_score, historical_data) do
    if historical_data != [] do
      previous_score = List.last(historical_data)[:score] || 0
      trend = current_score - previous_score

      %{
        direction: if(trend > 0, do: :improving, else: :declining),
        change: Float.round(trend, 2),
        velocity: calculate_velocity(historical_data)
      }
    else
      %{direction: :unknown, change: 0, velocity: 0}
    end
  end

  defp calculate_velocity(historical_data) do
    if length(historical_data) >= 2 do
      recent = Enum.take(historical_data, -2)
      [prev, current] = recent
      # Change per month
      (Map.get(current, :score) - Map.get(prev, :score)) / 30
    else
      0
    end
  end

  defp summarize_paragraph_compliance(gap_analysis) do
    gap_analysis.detailed_gaps
    |> Enum.map(fn gap ->
      %{
        paragraph: gap.paragraph,
        status: gap.compliance_status,
        coverage: gap.coverage_percentage
      }
    end)
  end

  defp identify_top_risks(gap_analysis) do
    if Map.get(gap_analysis, :risk_assessment) do
      gap_analysis.risk_assessment.risk_factors
      |> Enum.sort_by(& &1.score, :desc)
      |> Enum.take(5)
    else
      []
    end
  end

  defp get_top_recommendations(gap_analysis, count) do
    if Map.get(gap_analysis, :recommendations) do
      Enum.take(gap_analysis.recommendations, count)
    else
      []
    end
  end

  defp project_compliance_trajectory(gap_analysis, _historical_data) do
    current = gap_analysis.compliance_scores.overall
    # 5% per month assumed
    improvement_rate = 5

    Enum.map(1..12, fn month ->
      %{
        month: month,
        projected_score: min(100, current + month * improvement_rate)
      }
    end)
  end

  defp calculate_investment_requirement(gap_analysis) do
    if Map.get(gap_analysis, :estimated_remediation) do
      gap_analysis.estimated_remediation.estimated_cost_eur
    else
      0
    end
  end

  defp project_roi(gap_analysis) do
    investment = calculate_investment_requirement(gap_analysis)

    # Estimate savings from avoided incidents and fines
    annual_risk_cost = estimate_annual_risk_cost(gap_analysis)
    # 70% risk reduction assumed
    risk_reduction = 0.7

    annual_savings = annual_risk_cost * risk_reduction

    roi_percentage =
      if investment > 0 do
        annual_savings / investment * 100
      else
        0
      end

    %{
      investment: investment,
      annual_savings: round(annual_savings),
      roi_percentage: Float.round(roi_percentage, 2),
      payback_months:
        if(annual_savings > 0, do: round(investment / (annual_savings / 12)), else: nil)
    }
  end

  defp estimate_annual_risk_cost(gap_analysis) do
    # Base estimates for annual risk costs
    base_costs = %{
      data_breach: 500_000,
      regulatory_fine: 200_000,
      operational_disruption: 300_000,
      reputational_damage: 150_000
    }

    # Adjust based on compliance level
    compliance_multiplier = (100 - gap_analysis.compliance_scores.overall) / 100

    Enum.reduce(base_costs, 0, fn {_risk, cost}, acc ->
      acc + cost * compliance_multiplier
    end)
  end

  defp identify_technical_gaps(_gap_analysis, findings) do
    findings
    |> Enum.filter(&(&1.type in [:vulnerability, :misconfiguration, :missing_security_control]))
    |> Enum.group_by(& &1.type)
  end

  defp analyze_technical_controls(technical_gaps) do
    %{
      missing_controls: Map.get(technical_gaps, :missing_security_control, []),
      misconfigured_controls: Map.get(technical_gaps, :misconfiguration, []),
      vulnerable_components: Map.get(technical_gaps, :vulnerability, [])
    }
  end

  defp identify_missing_capabilities(technical_gaps) do
    all_findings = Map.values(technical_gaps) |> List.flatten()

    capabilities = [
      %{
        name: "Vulnerability Scanning",
        required: Enum.any?(all_findings, &(&1.type == :vulnerability))
      },
      %{
        name: "Configuration Management",
        required: Enum.any?(all_findings, &(&1.type == :misconfiguration))
      },
      %{name: "Security Monitoring", required: true},
      %{name: "Incident Response", required: true}
    ]

    Enum.filter(capabilities, & &1.required)
  end

  defp analyze_architecture_gaps(technical_gaps) do
    %{
      network_segmentation: assess_network_gaps(technical_gaps),
      access_control: assess_access_gaps(technical_gaps),
      encryption: assess_encryption_gaps(technical_gaps),
      logging: assess_logging_gaps(technical_gaps)
    }
  end

  defp assess_network_gaps(_technical_gaps) do
    %{status: :review_required, priority: :high}
  end

  defp assess_access_gaps(_technical_gaps) do
    %{status: :gaps_identified, priority: :critical}
  end

  defp assess_encryption_gaps(_technical_gaps) do
    %{status: :partial, priority: :high}
  end

  defp assess_logging_gaps(_technical_gaps) do
    %{status: :insufficient, priority: :medium}
  end

  defp determine_tooling_needs(technical_gaps) do
    tools = []

    tools =
      if Map.has_key?(technical_gaps, :vulnerability) do
        tools ++ ["Vulnerability Scanner", "Patch Management System"]
      else
        tools
      end

    tools =
      if Map.has_key?(technical_gaps, :misconfiguration) do
        tools ++ ["Configuration Management Database", "Compliance Scanner"]
      else
        tools
      end

    tools ++ ["SIEM Platform", "Incident Response Platform"]
  end

  defp identify_integration_requirements(_technical_gaps) do
    [
      %{system: "Active Directory", purpose: "Identity Management", priority: :high},
      %{system: "Network Infrastructure", purpose: "Monitoring", priority: :critical},
      %{system: "Cloud Platforms", purpose: "Security Controls", priority: :high},
      %{system: "Ticketing System", purpose: "Incident Management", priority: :medium}
    ]
  end

  defp generate_implementation_guide(technical_gaps) do
    %{
      phase_1: "Foundation - Basic Controls",
      phase_2: "Detection - Monitoring and Alerting",
      phase_3: "Response - Incident Management",
      phase_4: "Optimization - Continuous Improvement",
      detailed_steps: generate_detailed_steps(technical_gaps)
    }
  end

  defp generate_detailed_steps(_technical_gaps) do
    [
      "1. Conduct baseline security assessment",
      "2. Implement critical security controls",
      "3. Deploy monitoring solutions",
      "4. Establish incident response procedures",
      "5. Implement vulnerability management",
      "6. Deploy configuration management",
      "7. Establish security metrics and KPIs",
      "8. Implement continuous improvement process"
    ]
  end

  defp define_testing_requirements(_technical_gaps) do
    %{
      penetration_testing: "Annual",
      vulnerability_assessments: "Quarterly",
      configuration_reviews: "Monthly",
      incident_response_drills: "Bi-annual",
      business_continuity_tests: "Annual"
    }
  end

  defp analyze_monitoring_gaps(_technical_gaps) do
    %{
      coverage_gaps: ["Cloud infrastructure", "Mobile endpoints", "IoT devices"],
      capability_gaps: ["User behavior analytics", "Threat intelligence", "Automated response"],
      integration_gaps: ["Log aggregation", "Alert correlation", "Incident ticketing"]
    }
  end

  defp define_phase_objectives(gaps) do
    gaps
    |> Enum.take(3)
    |> Enum.map(fn gap ->
      "Achieve #{gap.paragraph} compliance (target: 90%+)"
    end)
  end

  defp define_phase_deliverables(gaps) do
    Enum.flat_map(gaps, fn gap ->
      [
        "#{gap.paragraph} compliance documentation",
        "#{gap.paragraph} control implementation evidence",
        "#{gap.paragraph} testing results"
      ]
    end)
    |> Enum.take(5)
  end

  defp define_success_criteria(gaps) do
    avg_target = 85

    %{
      compliance_target: avg_target,
      gaps_closed: length(gaps),
      testing_complete: true,
      documentation_complete: true
    }
  end

  defp calculate_required_resources(phase) do
    gap_count = length(phase.gaps)

    %{
      security_engineers: ceil(gap_count / 3),
      compliance_analysts: ceil(gap_count / 5),
      project_manager: 1,
      external_consultants: if(gap_count > 10, do: 2, else: 0)
    }
  end

  defp allocate_available_resources(required, available) do
    %{
      security_engineers:
        min(required.security_engineers, Map.get(available, :security_engineers, 0)),
      compliance_analysts:
        min(required.compliance_analysts, Map.get(available, :compliance_analysts, 0)),
      project_manager: min(required.project_manager, Map.get(available, :project_manager, 0)),
      external_consultants:
        min(required.external_consultants, Map.get(available, :external_consultants, 0))
    }
  end

  defp calculate_resource_gap(required, allocated) do
    %{
      security_engineers: max(0, required.security_engineers - allocated.security_engineers),
      compliance_analysts: max(0, required.compliance_analysts - allocated.compliance_analysts),
      project_manager: max(0, required.project_manager - allocated.project_manager),
      external_consultants: max(0, required.external_consultants - allocated.external_consultants)
    }
  end

  defp break_down_costs(phase) do
    %{
      labor: estimate_labor_cost(phase),
      tools: estimate_tooling_cost(phase),
      consulting: estimate_consulting_cost(phase),
      training: estimate_training_cost(phase)
    }
  end

  defp estimate_labor_cost(phase) do
    hours = length(phase.gaps) * 30
    hours * 150
  end

  defp estimate_tooling_cost(phase) do
    if phase.phase_number == 1 do
      # Initial tooling investment
      50_000
    else
      # Ongoing tooling costs
      10_000
    end
  end

  defp estimate_consulting_cost(phase) do
    if Enum.any?(phase.gaps, &(&1.compliance_status == :non_compliant)) do
      30_000
    else
      10_000
    end
  end

  defp estimate_training_cost(phase) do
    # Increasing training needs
    5_000 * phase.phase_number
  end

  defp identify_cost_optimizations(_phases) do
    [
      %{
        opportunity: "Bundle tool procurement",
        potential_savings: 20_000,
        implementation: "Negotiate enterprise licensing"
      },
      %{
        opportunity: "Leverage internal resources",
        potential_savings: 50_000,
        implementation: "Train internal team instead of consultants"
      },
      %{
        opportunity: "Prioritize quick wins",
        potential_savings: 30_000,
        implementation: "Focus on high-impact, low-effort items first"
      }
    ]
  end

  defp calculate_expected_improvement(phases) do
    # Estimate 20% improvement per phase
    base_improvement = length(phases) * 20
    min(100, base_improvement)
  end

  defp calculate_expected_risk_reduction(phases) do
    # Estimate 25% risk reduction per phase
    base_reduction = length(phases) * 25
    min(90, base_reduction)
  end

  defp define_kpis(_phases) do
    [
      %{name: "Compliance Score", target: 85, measurement: "Monthly"},
      %{name: "Critical Findings", target: 0, measurement: "Weekly"},
      %{name: "Mean Time to Remediate", target: "< 30 days", measurement: "Monthly"},
      %{name: "Security Incidents", target: "< 2/month", measurement: "Monthly"}
    ]
  end

  defp identify_implementation_risks(_gap_analysis) do
    [
      %{
        risk: "Resource constraints",
        likelihood: :high,
        impact: :medium
      },
      %{
        risk: "Technical complexity",
        likelihood: :medium,
        impact: :high
      },
      %{
        risk: "Organizational resistance",
        likelihood: :medium,
        impact: :medium
      }
    ]
  end

  defp determine_mitigation_strategy(risk) do
    case risk.risk do
      "Resource constraints" -> "Phased implementation with priority focus"
      "Technical complexity" -> "Engage external expertise for complex areas"
      "Organizational resistance" -> "Executive sponsorship and change management"
      _ -> "Standard risk management procedures"
    end
  end

  defp develop_contingency_plan(risk) do
    case risk.risk do
      "Resource constraints" -> "Extend timeline or reduce scope"
      "Technical complexity" -> "Simplify requirements or seek alternatives"
      "Organizational resistance" -> "Incremental rollout with pilot groups"
      _ -> "Escalate to steering committee"
    end
  end

  defp define_risk_monitoring(risk) do
    %{
      frequency: if(risk.likelihood == :high, do: "Weekly", else: "Monthly"),
      metrics: ["Progress against plan", "Resource utilization", "Issue count"],
      escalation: "Report to steering committee if threshold exceeded"
    }
  end

  defp determine_benchmark_status(score, benchmark) do
    delta = score - benchmark

    cond do
      delta >= 10 -> :exceeds
      delta >= 0 -> :meets
      delta >= -10 -> :approaching
      true -> :below
    end
  end

  defp calculate_percentile(score, _industry) do
    # Simplified percentile calculation
    cond do
      score >= 90 -> 95
      score >= 80 -> 75
      score >= 70 -> 50
      score >= 60 -> 25
      true -> 10
    end
  end

  defp calculate_overall_position(comparison) do
    exceeds_count = Enum.count(comparison, &(&1.status == :exceeds))
    meets_count = Enum.count(comparison, &(&1.status == :meets))

    total = length(comparison)
    positive = exceeds_count + meets_count

    percentage =
      if total > 0 do
        Float.round(positive / total * 100, 2)
      else
        0
      end

    %{
      status: if(percentage >= 70, do: :strong, else: :needs_improvement),
      percentage: percentage
    }
  end

  defp identify_strengths(comparison) do
    comparison
    |> Enum.filter(&(&1.status in [:exceeds, :meets]))
    |> Enum.map(& &1.category)
  end

  defp identify_weaknesses(comparison) do
    comparison
    |> Enum.filter(&(&1.status == :below))
    |> Enum.map(& &1.category)
  end

  defp generate_peer_comparison(gap_analysis, industry) do
    %{
      industry: industry,
      # Simulated
      peer_group_size: 50,
      rank: calculate_peer_rank(gap_analysis.compliance_scores.overall),
      quartile: calculate_quartile(gap_analysis.compliance_scores.overall)
    }
  end

  defp calculate_peer_rank(score) do
    # Simplified ranking
    round((100 - score) / 2)
  end

  defp calculate_quartile(score) do
    cond do
      score >= 75 -> 1
      score >= 50 -> 2
      score >= 25 -> 3
      true -> 4
    end
  end
end
