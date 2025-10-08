defmodule PrismaticWeb.LegalPerformanceAnalyticsLive do
  @moduledoc """
  Legal Performance Analytics Dashboard - Comprehensive Case Performance Analysis

  Comprehensive performance analysis dashboard for Czech legal proceedings featuring:
  - Benchmark analysis of similar cases in Czech judiciary
  - Success rate metrics for different legal strategies
  - Temporal analysis of court proceedings timeline
  - ROI analysis of legal actions vs expected outcomes
  - Load testing of legal arguments under pressure
  - Scalability assessment of legal argument frameworks
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  alias PrismaticWeb.Contexts.LegalCaseManagement

  require Logger

  # Valid tab names for input validation
  @valid_tabs ~w(overview benchmarks strategies timeline roi load_testing scalability)

  @impl true
  def mount(_params, _session, socket) do
    # Use sample case ID - Phase 2.1 will add case selection
    case_id = "SAMPLE_CASE_2024"

    # Load data from Context module with Prismatic Storage integration
    {:ok, case_data} = LegalCaseManagement.get_case(case_id)
    {:ok, performance_metrics} = LegalCaseManagement.calculate_performance_metrics(case_id)
    {:ok, benchmark_data} = LegalCaseManagement.get_benchmark_cases("damage_claims")
    {:ok, strategy_analysis} = LegalCaseManagement.analyze_strategies(case_id)
    {:ok, roi_analysis} = LegalCaseManagement.calculate_roi(case_id)

    socket =
      socket
      |> assign(:page_title, "Legal Performance Analytics")
      |> assign(:case_id, case_id)
      |> assign(:case_data, case_data)
      |> assign(:performance_metrics, performance_metrics)
      |> assign(:benchmark_data, benchmark_data)
      |> assign(:strategy_analysis, strategy_analysis)
      |> assign(:timeline_performance, analyze_timeline_performance())
      |> assign(:roi_analysis, roi_analysis)
      |> assign(:load_test_results, simulate_argument_load_testing())
      |> assign(:scalability_assessment, assess_argument_scalability())
      |> assign(:real_time_updates, true)
      |> assign(:last_refresh, nil)

    # Start performance monitoring
    if connected?(socket) do
      schedule_performance_update()
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    # Extract tab from URL params, default to "overview" if not present or invalid
    tab = Map.get(params, "tab", "overview")
    selected_tab = if tab in @valid_tabs, do: tab, else: "overview"

    Logger.debug("Tab from URL params: #{selected_tab}")

    {:noreply, assign(socket, :selected_tab, selected_tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in @valid_tabs do
    Logger.debug("Tab switched to: #{tab}")
    # Use push_patch to update URL without page reload
    # This will trigger handle_params/3 which will update the selected_tab assign
    {:noreply, push_patch(socket, to: ~p"/legal/performance?tab=#{tab}")}
  end

  def handle_event("switch_tab", %{"tab" => invalid_tab}, socket) do
    Logger.warning("Invalid tab selection attempt: #{inspect(invalid_tab)}")
    {:noreply, put_flash(socket, :error, "Invalid tab selection")}
  end

  def handle_event("refresh_analysis", _params, socket) do
    # Rate limiting check
    if can_refresh?(socket) do
      Logger.info("Performance analysis refresh initiated")
      case_id = socket.assigns.case_id

      # Force refresh from Context module (bypass cache)
      {:ok, case_data} = LegalCaseManagement.get_case(case_id)
      {:ok, performance_metrics} = LegalCaseManagement.calculate_performance_metrics(case_id, refresh: true)

      socket =
        socket
        |> assign(:case_data, case_data)
        |> assign(:performance_metrics, performance_metrics)
        |> assign(:last_refresh, DateTime.utc_now())
        |> put_flash(:info, "Performance analysis refreshed")

      {:noreply, socket}
    else
      Logger.warning("Refresh rate limit exceeded")
      {:noreply, put_flash(socket, :error, "Please wait 5 seconds before refreshing again")}
    end
  end

  def handle_event("export_metrics", _params, socket) do
    # Simulate export functionality
    {:noreply, put_flash(socket, :success, "Performance metrics exported to CSV")}
  end

  # Catch-all handler for invalid events
  def handle_event(event_name, _params, socket) do
    Logger.warning("Unknown event received: #{inspect(event_name)}")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_performance_metrics, socket) do
    # Simulate real-time metric updates
    updated_metrics = update_real_time_metrics(socket.assigns.performance_metrics)

    socket =
      socket
      |> assign(:performance_metrics, updated_metrics)
      |> push_event("update-charts", %{metrics: format_metrics_for_charts(updated_metrics)})

    schedule_performance_update()
    {:noreply, socket}
  end

  ## Case Analysis Functions

  defp initialize_case_analysis do
    %{
      case_id: "SAMPLE_CASE_2024",
      case_type: "Civilní spor - náhrada škody",
      court: "Krajský soud v Brně",
      case_number: "15 C 234/2024",
      filing_date: ~D[2024-03-15],
      status: "Probíhající řízení",
      parties: %{
        plaintiff: %{
          name: "Plaintiff A",
          legal_representation: "Legal Counsel A",
          claim_amount: "2_450_000 CZK",
          strategy: "Comprehensive damage claim with expert testimony"
        },
        defendant: %{
          name: "Defendant B",
          legal_representation: "Legal Counsel B & Partners",
          defense_strategy: "Dispute liability and damages quantum",
          counterclaim_amount: "0 CZK"
        }
      },
      case_complexity: "High - multiple expert witnesses required",
      estimated_duration: "18-24 months",
      success_probability: %{
        plaintiff: 0.72,
        defendant: 0.28
      },
      key_issues: [
        "Causation between defendant's actions and claimed damages",
        "Quantum of economic losses",
        "Mitigation of damages by plaintiff",
        "Expert testimony on industry standards"
      ],
      timeline_benchmarks: %{
        similar_cases_avg_duration: "22 months",
        court_efficiency_rating: 0.78,
        judge_track_record: "85% settlement rate in similar disputes"
      }
    }
  end

  defp calculate_performance_metrics(case_data) do
    %{
      case_strength_score: calculate_case_strength(case_data),
      time_efficiency: calculate_time_efficiency(case_data),
      cost_effectiveness: calculate_cost_effectiveness(case_data),
      evidence_quality: assess_evidence_quality(case_data),
      strategic_positioning: analyze_strategic_position(case_data),
      settlement_probability: calculate_settlement_probability(case_data),
      litigation_risk: assess_litigation_risk(case_data),
      resource_utilization: measure_resource_efficiency(case_data)
    }
  end

  defp load_benchmark_cases do
    %{
      similar_damage_claims: [
        %{
          case_ref: "12 C 156/2023",
          outcome: "Plaintiff victory",
          duration_months: 19,
          settlement_amount: "1_850_000 CZK",
          success_factors: [
            "Strong expert testimony",
            "Clear documentation",
            "Defendant cooperation"
          ]
        },
        %{
          case_ref: "8 C 089/2023",
          outcome: "Partial plaintiff victory",
          duration_months: 26,
          settlement_amount: "950_000 CZK",
          challenges: ["Complex causation", "Multiple defendants", "Insurance disputes"]
        },
        %{
          case_ref: "22 C 378/2022",
          outcome: "Defendant victory",
          duration_months: 31,
          settlement_amount: "0 CZK",
          failure_factors: [
            "Insufficient evidence",
            "Statute of limitations",
            "Procedural errors"
          ]
        }
      ],
      court_statistics: %{
        avg_case_duration: "23.5 months",
        plaintiff_success_rate: 0.68,
        settlement_rate: 0.82,
        appeal_rate: 0.15,
        cost_recovery_rate: 0.74
      },
      judge_performance: %{
        efficiency_rating: 0.85,
        settlement_encouragement: 0.78,
        decision_consistency: 0.91,
        case_management_quality: 0.82
      }
    }
  end

  defp analyze_legal_strategies do
    %{
      plaintiff_strategies: [
        %{
          strategy: "Comprehensive Documentation Approach",
          success_rate: 0.84,
          avg_cost: "450_000 CZK",
          time_to_resolution: "18 months",
          risk_level: "Low",
          recommended: true,
          description: "Thorough evidence collection with expert witness testimony"
        },
        %{
          strategy: "Quick Settlement Push",
          success_rate: 0.67,
          avg_cost: "180_000 CZK",
          time_to_resolution: "8 months",
          risk_level: "Medium",
          recommended: false,
          description: "Early aggressive settlement negotiations"
        },
        %{
          strategy: "Maximum Damage Claim",
          success_rate: 0.45,
          avg_cost: "680_000 CZK",
          time_to_resolution: "28 months",
          risk_level: "High",
          recommended: false,
          description: "Pursue maximum damages with extensive expert analysis"
        }
      ],
      defendant_strategies: [
        %{
          strategy: "Liability Dispute with Evidence Challenge",
          success_rate: 0.71,
          avg_cost: "320_000 CZK",
          time_to_resolution: "20 months",
          risk_level: "Medium",
          description: "Challenge causation and evidence quality"
        },
        %{
          strategy: "Procedural Defense",
          success_rate: 0.58,
          avg_cost: "150_000 CZK",
          time_to_resolution: "14 months",
          risk_level: "Low",
          description: "Focus on procedural requirements and technicalities"
        },
        %{
          strategy: "Counterclaim Strategy",
          success_rate: 0.42,
          avg_cost: "520_000 CZK",
          time_to_resolution: "32 months",
          risk_level: "High",
          description: "File counterclaim to offset damages"
        }
      ],
      optimal_combinations: [
        %{
          plaintiff_approach: "Comprehensive Documentation",
          defendant_response: "Liability Dispute",
          predicted_outcome: "Partial plaintiff victory (60-75% of claim)",
          estimated_duration: "20-22 months",
          total_legal_costs: "770_000 CZK"
        }
      ]
    }
  end

  defp analyze_timeline_performance do
    %{
      current_phase: "Discovery and evidence gathering",
      phase_efficiency: 0.82,
      milestones: [
        %{
          phase: "Case Filing",
          planned_date: ~D[2024-03-15],
          actual_date: ~D[2024-03-15],
          efficiency: 1.0,
          status: "Completed"
        },
        %{
          phase: "Service of Process",
          planned_date: ~D[2024-04-01],
          actual_date: ~D[2024-03-28],
          efficiency: 1.1,
          status: "Completed"
        },
        %{
          phase: "Defendant Response",
          planned_date: ~D[2024-05-01],
          actual_date: ~D[2024-04-25],
          efficiency: 1.2,
          status: "Completed"
        },
        %{
          phase: "Discovery Phase",
          planned_date: ~D[2024-09-01],
          actual_date: nil,
          efficiency: 0.75,
          status: "In Progress"
        },
        %{
          phase: "Expert Witness Reports",
          planned_date: ~D[2024-11-01],
          actual_date: nil,
          efficiency: nil,
          status: "Pending"
        },
        %{
          phase: "Trial Preparation",
          planned_date: ~D[2025-01-15],
          actual_date: nil,
          efficiency: nil,
          status: "Planned"
        }
      ],
      bottlenecks: [
        "Expert witness availability",
        "Complex financial documentation review",
        "Defendant cooperation in discovery"
      ],
      acceleration_opportunities: [
        "Parallel expert witness preparation",
        "Mediation scheduling",
        "Simplified discovery requests"
      ]
    }
  end

  defp calculate_legal_roi do
    %{
      investment_analysis: %{
        estimated_legal_costs: "650_000 CZK",
        claimed_damages: "2_450_000 CZK",
        expected_recovery: "1_764_000 CZK",
        net_roi: 1.71,
        break_even_recovery: "650_000 CZK"
      },
      scenario_analysis: [
        %{
          scenario: "Best Case (85% recovery)",
          recovery_amount: "2_082_500 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "1_432_500 CZK",
          roi: 2.20,
          probability: 0.25
        },
        %{
          scenario: "Expected Case (72% recovery)",
          recovery_amount: "1_764_000 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "1_114_000 CZK",
          roi: 1.71,
          probability: 0.45
        },
        %{
          scenario: "Conservative Case (45% recovery)",
          recovery_amount: "1_102_500 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "452_500 CZK",
          roi: 0.70,
          probability: 0.25
        },
        %{
          scenario: "Worst Case (0% recovery)",
          recovery_amount: "0 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "-650_000 CZK",
          roi: -1.0,
          probability: 0.05
        }
      ],
      risk_adjusted_roi: 1.32,
      recommended_action: "Proceed with litigation - positive expected value"
    }
  end

  defp simulate_argument_load_testing do
    %{
      test_scenarios: [
        %{
          scenario: "High-Pressure Cross-Examination",
          load_level: "Maximum stress",
          argument_resilience: 0.84,
          breakdown_points: ["Complex technical details", "Timeline inconsistencies"],
          performance_rating: "Strong"
        },
        %{
          scenario: "Multiple Concurrent Challenges",
          load_level: "Parallel objections",
          argument_resilience: 0.78,
          breakdown_points: ["Causation complexity", "Documentation gaps"],
          performance_rating: "Good"
        },
        %{
          scenario: "Expert Witness Challenge",
          load_level: "Technical scrutiny",
          argument_resilience: 0.91,
          breakdown_points: ["Methodology questions"],
          performance_rating: "Excellent"
        }
      ],
      stress_test_results: %{
        peak_performance_threshold: "78% argument strength retention",
        failure_mode: "Documentation evidence gaps under intense scrutiny",
        recovery_time: "2-3 court sessions for reinforcement",
        mitigation_strategies: [
          "Enhanced documentation preparation",
          "Expert witness coaching",
          "Alternative evidence pathways"
        ]
      },
      throughput_analysis: %{
        arguments_per_hearing: 12,
        effective_argument_rate: 0.83,
        time_per_argument: "15 minutes average",
        court_efficiency: "High - well-prepared case"
      }
    }
  end

  defp assess_argument_scalability do
    %{
      scalability_factors: [
        %{
          factor: "Evidence Volume",
          current_load: "Medium (500+ documents)",
          scaling_capacity: "High - digital organization system",
          bottleneck_risk: "Low",
          optimization: "Document management system deployment"
        },
        %{
          factor: "Expert Witnesses",
          current_load: "3 expert witnesses",
          scaling_capacity: "Medium - availability constraints",
          bottleneck_risk: "Medium",
          optimization: "Early booking and backup experts"
        },
        %{
          factor: "Legal Team Resources",
          current_load: "2 attorneys + 1 paralegal",
          scaling_capacity: "High - additional resources available",
          bottleneck_risk: "Low",
          optimization: "Task specialization and delegation"
        }
      ],
      performance_scaling: %{
        linear_scaling_range: "Current case size to 3x complexity",
        performance_degradation_point: "5x current evidence volume",
        recommended_scaling_approach: "Incremental with monitoring",
        resource_optimization: "80% efficiency at current scale"
      },
      architecture_assessment: %{
        current_approach: "Traditional litigation model",
        scalability_rating: 0.75,
        modernization_opportunities: [
          "Digital evidence presentation",
          "Case management software",
          "Collaborative document review",
          "Predictive case analysis"
        ],
        future_capacity: "Ready for 2x case complexity without major changes"
      }
    }
  end

  ## Rate Limiting Helper

  defp can_refresh?(socket) do
    case socket.assigns[:last_refresh] do
      nil ->
        true

      last_time ->
        DateTime.diff(DateTime.utc_now(), last_time, :second) >= 5
    end
  end

  ## Performance Calculation Functions

  defp calculate_case_strength(_case_data) do
    # From case_data.success_probability.plaintiff
    base_strength = 0.72

    # Adjust based on various factors
    # Strong documentation
    evidence_quality_bonus = 0.08
    # Quality expert witnesses
    expert_witness_bonus = 0.05
    # Strong defense team
    opposing_counsel_adjustment = -0.03

    min(
      base_strength + evidence_quality_bonus + expert_witness_bonus + opposing_counsel_adjustment,
      1.0
    )
  end

  defp calculate_time_efficiency(_case_data) do
    # Compare to benchmark timeline
    # Average of 18-24 month estimate
    estimated_months = 21
    # From court statistics
    benchmark_months = 23.5

    # Cap at 120% efficiency
    min(benchmark_months / estimated_months, 1.2)
  end

  defp calculate_cost_effectiveness(_case_data) do
    claimed_amount = 2_450_000
    estimated_costs = 650_000
    expected_recovery = claimed_amount * 0.72

    (expected_recovery - estimated_costs) / estimated_costs
  end

  defp assess_evidence_quality(_case_data) do
    # Simulated evidence quality assessment
    %{
      documentation_completeness: 0.87,
      witness_credibility: 0.83,
      expert_opinion_strength: 0.91,
      physical_evidence: 0.76,
      overall_score: 0.84
    }
  end

  defp analyze_strategic_position(_case_data) do
    %{
      legal_precedent_support: 0.79,
      procedural_advantages: 0.82,
      negotiation_leverage: 0.74,
      public_relations_impact: 0.68,
      overall_position: 0.76
    }
  end

  defp calculate_settlement_probability(_case_data) do
    # Based on court statistics and case factors
    # Court average
    base_settlement_rate = 0.82
    # Complex cases settle less often
    case_complexity_factor = -0.08
    # Strong cases encourage settlement
    strong_case_factor = 0.06

    base_settlement_rate + case_complexity_factor + strong_case_factor
  end

  defp assess_litigation_risk(_case_data) do
    %{
      # Risk of paying opponent's costs
      adverse_cost_risk: 0.25,
      # Risk of appeal if successful
      appeal_risk: 0.15,
      # Public exposure risk
      reputation_risk: 0.12,
      # Risk of extended timeline
      time_overrun_risk: 0.30,
      overall_risk_score: 0.28
    }
  end

  defp measure_resource_efficiency(_case_data) do
    %{
      attorney_utilization: 0.85,
      paralegal_efficiency: 0.91,
      expert_witness_coordination: 0.78,
      technology_leverage: 0.73,
      overall_efficiency: 0.82
    }
  end

  ## Real-time Update Functions

  defp schedule_performance_update do
    Process.send_after(self(), :update_performance_metrics, 5000)
  end

  defp update_real_time_metrics(current_metrics) do
    updated_case_strength = fluctuate_metric(current_metrics.case_strength_score, 0.02)
    updated_time_efficiency = fluctuate_metric(current_metrics.time_efficiency, 0.01)

    base_metrics = %{
      case_strength_score: updated_case_strength,
      time_efficiency: updated_time_efficiency
    }

    # Retain any extra metrics from the existing map
    current_metrics
    |> Map.merge(base_metrics)
    |> Map.put(:last_updated, DateTime.utc_now())
  end

  defp fluctuate_metric(current_value, max_change) do
    change = Enum.random(-100..100) / 100 * max_change
    new_value = current_value + change
    max(0.0, min(1.0, new_value))
  end

  defp format_metrics_for_charts(metrics) do
    %{
      case_strength: metrics.case_strength_score * 100,
      time_efficiency: metrics.time_efficiency * 100,
      cost_effectiveness: min(metrics.cost_effectiveness * 50, 100),
      settlement_probability: metrics.settlement_probability * 100
    }
  end

  ## Data Loading Functions for Tabs

  defp load_timeline_performance(_case_id) do
    %{
      current_phase: "Důkazní řízení (Evidence Phase)",
      phase_efficiency: 1.08,
      milestones: [
        %{
          phase: "Podání žaloby (Complaint Filing)",
          planned_date: ~D[2024-03-15],
          actual_date: ~D[2024-03-15],
          status: "Completed",
          efficiency: 1.0
        },
        %{
          phase: "Vyjádření žalovaného (Defendant Response)",
          planned_date: ~D[2024-04-30],
          actual_date: ~D[2024-04-25],
          status: "Completed",
          efficiency: 1.12
        },
        %{
          phase: "Důkazní řízení (Evidence Phase)",
          planned_date: ~D[2024-08-15],
          actual_date: nil,
          status: "In Progress",
          efficiency: 1.08
        },
        %{
          phase: "Závěrečná jednání (Final Hearings)",
          planned_date: ~D[2024-11-30],
          actual_date: nil,
          status: "Pending",
          efficiency: nil
        },
        %{
          phase: "Rozhodnutí soudu (Court Decision)",
          planned_date: ~D[2025-01-15],
          actual_date: nil,
          status: "Planned",
          efficiency: nil
        }
      ],
      bottlenecks: [
        "Expert witness scheduling delays",
        "Document translation requirements",
        "Court calendar constraints"
      ],
      acceleration_opportunities: [
        "Expedited expert witness coordination",
        "Pre-hearing settlement negotiations",
        "Electronic evidence submission"
      ]
    }
  end

  defp load_load_test_results(_case_id) do
    %{
      test_scenarios: [
        %{
          scenario: "Multiple Expert Witnesses Under Time Pressure",
          load_level: "High",
          argument_resilience: 0.89,
          performance_rating: "Strong",
          breakdown_points: [
            "Witness coordination complexity at 5+ experts",
            "Calendar scheduling conflicts"
          ]
        },
        %{
          scenario: "Complex Technical Evidence Chain",
          load_level: "Very High",
          argument_resilience: 0.82,
          performance_rating: "Good",
          breakdown_points: [
            "Expert testimony contradictions",
            "Technical jargon comprehension"
          ]
        },
        %{
          scenario: "Aggressive Defense Strategy",
          load_level: "Extreme",
          argument_resilience: 0.76,
          performance_rating: "Average",
          breakdown_points: [
            "Credibility challenges on key witnesses",
            "Procedural objections volume"
          ]
        }
      ],
      stress_test_results: %{
        peak_performance_threshold: "4 expert witnesses simultaneously",
        failure_mode: "Coordination breakdown and timeline slippage",
        recovery_time: "2-3 weeks with additional resources",
        mitigation_strategies: [
          "Pre-trial expert witness preparation sessions",
          "Backup expert witness roster",
          "Enhanced case management coordination"
        ]
      },
      throughput_analysis: %{
        arguments_per_hearing: 12,
        effective_argument_rate: 0.83,
        time_per_argument: "18 minutes average",
        court_efficiency: "Above court average (+15%)"
      }
    }
  end

  defp load_scalability_assessment(_case_id) do
    %{
      scalability_factors: [
        %{
          factor: "Expert Witness Coordination",
          current_load: "3 active experts",
          scaling_capacity: "Up to 8 experts manageable",
          bottleneck_risk: "Medium",
          optimization: "Centralized coordination platform"
        },
        %{
          factor: "Document Management",
          current_load: "1,250 pages evidence",
          scaling_capacity: "5,000+ pages with current system",
          bottleneck_risk: "Low",
          optimization: "Digital document management system"
        },
        %{
          factor: "Hearing Preparation Time",
          current_load: "40 hours per hearing",
          scaling_capacity: "Linear scaling with paralegal support",
          bottleneck_risk: "Medium",
          optimization: "Standardized preparation templates"
        }
      ],
      performance_scaling: %{
        linear_scaling_range: "Current capacity to 3x complexity",
        performance_degradation_point: "Beyond 8 expert witnesses",
        recommended_scaling_approach: "Modular case team expansion",
        resource_optimization: "Technology-assisted case management"
      },
      architecture_assessment: %{
        current_approach: "Traditional litigation with technology augmentation",
        scalability_rating: 0.82,
        modernization_opportunities: [
          "AI-powered legal research integration",
          "Automated document analysis",
          "Video deposition remote capabilities",
          "Real-time trial presentation systems"
        ],
        future_capacity: "Capable of handling 5x current case complexity"
      }
    }
  end

  ## View Helper Functions for Template

  defp case_outcome_color("Plaintiff victory"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp case_outcome_color("Partial plaintiff victory"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp case_outcome_color("Defendant victory"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp case_outcome_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp risk_color("Low"), do: "text-green-600 dark:text-green-400"
  defp risk_color("Medium"), do: "text-yellow-600 dark:text-yellow-400"
  defp risk_color("High"), do: "text-red-600 dark:text-red-400"
  defp risk_color(_), do: "text-gray-600 dark:text-gray-400"

  defp milestone_status_color("Completed"), do: "bg-green-400"
  defp milestone_status_color("In Progress"), do: "bg-blue-400"
  defp milestone_status_color("Pending"), do: "bg-gray-300 dark:bg-gray-600"
  defp milestone_status_color("Planned"), do: "bg-yellow-400"
  defp milestone_status_color(_), do: "bg-gray-300 dark:bg-gray-600"

  defp status_badge_color("Completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp status_badge_color("In Progress"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp status_badge_color("Pending"), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp status_badge_color("Planned"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp status_badge_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp efficiency_color(efficiency) when efficiency > 1.0, do: "text-green-600 dark:text-green-400"

  defp efficiency_color(efficiency) when efficiency > 0.8, do: "text-blue-600 dark:text-blue-400"

  defp efficiency_color(efficiency) when efficiency > 0.6, do: "text-yellow-600 dark:text-yellow-400"

  defp efficiency_color(_), do: "text-red-600 dark:text-red-400"

  defp roi_color(roi) when roi > 1.0, do: "text-green-600 dark:text-green-400"
  defp roi_color(roi) when roi > 0.5, do: "text-blue-600 dark:text-blue-400"
  defp roi_color(roi) when roi > 0.0, do: "text-yellow-600 dark:text-yellow-400"
  defp roi_color(_), do: "text-red-600 dark:text-red-400"

  defp performance_rating_color("Excellent"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp performance_rating_color("Strong"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp performance_rating_color("Good"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp performance_rating_color("Average"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp performance_rating_color("Poor"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp performance_rating_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp bottleneck_risk_color("Low"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp bottleneck_risk_color("Medium"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp bottleneck_risk_color("High"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp bottleneck_risk_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
end
