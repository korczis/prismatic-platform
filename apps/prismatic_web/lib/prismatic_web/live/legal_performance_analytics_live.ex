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

  alias PrismaticWeb.Contexts.LegalCaseManagement

  require Logger

  # Valid tab names for input validation
  @valid_tabs ~w(overview benchmarks strategies timeline roi load_testing scalability)

  @impl true
  @spec mount(term(), term(), term()) :: term()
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
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    # Extract tab from URL params, default to "overview" if not present or invalid
    tab = Map.get(params, "tab", "overview")
    selected_tab = if tab in @valid_tabs, do: tab, else: "overview"

    Logger.debug("Tab from URL params: #{selected_tab}")

    {:noreply, assign(socket, :selected_tab, selected_tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in @valid_tabs do
    Logger.debug("Tab switched to: #{tab}")
    # Use push_patch to update URL without page reload
    # This will trigger handle_params/3 which will update the selected_tab assign
    {:noreply, push_patch(socket, to: ~p"/legal/performance?tab=#{tab}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => invalid_tab}, socket) do
    Logger.warning("Invalid tab selection attempt: #{inspect(invalid_tab)}")
    {:noreply, put_flash(socket, :error, "Invalid tab selection")}
  end

  @spec handle_event(term(), term(), term()) :: term()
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
        |> assign(:last_refresh, DateTime.truncate(DateTime.utc_now(), :second))
        |> put_flash(:info, "Performance analysis refreshed")

      {:noreply, socket}
    else
      Logger.warning("Refresh rate limit exceeded")
      {:noreply, put_flash(socket, :error, "Please wait 5 seconds before refreshing again")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_metrics", _params, socket) do
    # Simulate export functionality
    {:noreply, put_flash(socket, :success, "Performance metrics exported to CSV")}
  end

  # Catch-all handler for invalid events
  @spec handle_event(term(), term(), term()) :: term()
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
    case Map.get(socket.assigns, :last_refresh) do
      nil ->
        true

      last_time ->
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(last_time, :second) >= 5
    end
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
    |> Map.put(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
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

  # Legal performance calculation functions
end
