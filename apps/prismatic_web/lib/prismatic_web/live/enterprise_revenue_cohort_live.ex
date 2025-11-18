defmodule PrismaticWeb.EnterpriseRevenueCohortLive do
  @moduledoc """
  Enterprise Revenue Cohort Analysis Live View

  Detailed cohort analytics for revenue performance, customer lifetime value,
  retention analysis, and cohort-based optimization strategies.
  """
  use PrismaticWeb, :live_view

  def __live__, do: %{layout: {PrismaticWeb.Layouts, :app}}

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"cohort_id" => cohort_id}, _session, socket) do
    cohort_data = get_revenue_cohort_data(cohort_id)

    socket =
      socket
      |> assign(:page_title, "Revenue Cohort: #{cohort_data.name}")
      |> assign(:cohort_id, cohort_id)
      |> assign(:cohort_data, cohort_data)
      |> assign(:performance_metrics, get_cohort_performance_metrics(cohort_id))
      |> assign(:retention_analysis, get_cohort_retention_analysis(cohort_id))
      |> assign(:lifetime_value, get_cohort_lifetime_value(cohort_id))
      |> assign(:comparison_cohorts, get_comparison_cohorts(cohort_id))

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_cohort_data", _params, socket) do
    %{cohort_id: cohort_id} = socket.assigns

    socket =
      socket
      |> assign(:cohort_data, get_revenue_cohort_data(cohort_id))
      |> assign(:performance_metrics, get_cohort_performance_metrics(cohort_id))
      |> assign(:retention_analysis, get_cohort_retention_analysis(cohort_id))

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("analyze_cohort", %{"analysis_type" => analysis_type}, socket) do
    # Implement cohort analysis action
    {:noreply, put_flash(socket, :info, "Cohort analysis initiated: #{analysis_type}")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:enterprise_revenue_cohort}
          current_path={~p"/enterprise/revenue/cohorts/#{@cohort_id}"}
          page_title={@page_title}
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={@page_title}
          subtitle="Detailed cohort analytics for revenue performance and customer lifetime value analysis"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Cohort Overview -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
          <div class="flex items-center justify-between mb-6">
            <h2 class="text-2xl font-bold text-gray-900 dark:text-white">
              Cohort Analysis: {@cohort_data.name}
            </h2>
            <button
              phx-click="refresh_cohort_data"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700"
            >
              <svg class="w-4 h-4 mr-2 -ml-1" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                  clip-rule="evenodd"
                />
              </svg>
              Refresh Data
            </button>
          </div>
          
    <!-- Cohort Metrics Grid -->
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
            <div class="bg-blue-50 dark:bg-blue-900/20 rounded-lg p-6">
              <h3 class="text-sm font-medium text-blue-600 dark:text-blue-400">Total Revenue</h3>
              <p class="text-2xl font-bold text-blue-900 dark:text-blue-100">
                ${@cohort_data.total_revenue |> :erlang.float_to_binary(decimals: 0)}
              </p>
            </div>
            <div class="bg-green-50 dark:bg-green-900/20 rounded-lg p-6">
              <h3 class="text-sm font-medium text-green-600 dark:text-green-400">Avg LTV</h3>
              <p class="text-2xl font-bold text-green-900 dark:text-green-100">
                ${@lifetime_value.average_ltv |> :erlang.float_to_binary(decimals: 0)}
              </p>
            </div>
            <div class="bg-yellow-50 dark:bg-yellow-900/20 rounded-lg p-6">
              <h3 class="text-sm font-medium text-yellow-600 dark:text-yellow-400">Retention Rate</h3>
              <p class="text-2xl font-bold text-yellow-900 dark:text-yellow-100">
                {@retention_analysis.retention_rate}%
              </p>
            </div>
            <div class="bg-purple-50 dark:bg-purple-900/20 rounded-lg p-6">
              <h3 class="text-sm font-medium text-purple-600 dark:text-purple-400">Cohort Size</h3>
              <p class="text-2xl font-bold text-purple-900 dark:text-purple-100">
                {@cohort_data.size}
              </p>
            </div>
          </div>
          
    <!-- Retention Analysis Chart -->
          <div class="mb-8">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Retention Analysis
            </h3>
            <div class="bg-gray-100 dark:bg-gray-700 rounded-lg p-4 h-64 flex items-center justify-center">
              <p class="text-gray-500 dark:text-gray-400">Retention Chart Placeholder</p>
            </div>
          </div>
          
    <!-- Action Buttons -->
          <div class="flex space-x-4">
            <button
              phx-click="analyze_cohort"
              phx-value-analysis_type="retention"
              class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700"
            >
              Analyze Retention
            </button>
            <button
              phx-click="analyze_cohort"
              phx-value-analysis_type="ltv"
              class="px-4 py-2 bg-green-600 text-white rounded-md hover:bg-green-700"
            >
              Analyze LTV
            </button>
            <button
              phx-click="analyze_cohort"
              phx-value-analysis_type="comparison"
              class="px-4 py-2 bg-purple-600 text-white rounded-md hover:bg-purple-700"
            >
              Compare Cohorts
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions
  defp get_revenue_cohort_data(cohort_id) do
    %{
      id: cohort_id,
      name: "Cohort #{cohort_id}",
      total_revenue: 1_250_000.0,
      size: 1_500,
      created_at: ~D[2024-01-01]
    }
  end

  defp get_cohort_performance_metrics(_cohort_id) do
    %{
      revenue_growth: 15.3,
      churn_rate: 5.2,
      expansion_revenue: 245_000.0,
      contraction_revenue: 25_000.0
    }
  end

  defp get_cohort_retention_analysis(_cohort_id) do
    %{
      retention_rate: 89.5,
      month_1: 95.0,
      month_3: 89.5,
      month_6: 85.2,
      month_12: 78.9
    }
  end

  defp get_cohort_lifetime_value(_cohort_id) do
    %{
      average_ltv: 2_450.0,
      median_ltv: 1_890.0,
      ltv_cac_ratio: 3.2,
      payback_period: 8.5
    }
  end

  defp get_comparison_cohorts(_cohort_id) do
    [
      %{id: "Q1-2024", name: "Q1 2024", performance: "above_average"},
      %{id: "Q2-2024", name: "Q2 2024", performance: "average"},
      %{id: "Q3-2024", name: "Q3 2024", performance: "below_average"}
    ]
  end
end
