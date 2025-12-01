defmodule PrismaticWeb.EnterpriseDependenciesLive do
  @moduledoc """
  Enterprise Dependencies Management Dashboard

  Comprehensive dependency mapping, risk assessment, and relationship
  analysis for enterprise systems and business processes.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.EnterpriseAgents

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Load real agent dependencies mapping data
    dependencies_mapping = EnterpriseAgents.get_dependencies_mapping()

    socket =
      socket
      |> assign(:page_title, "Enterprise Dependencies")
      |> assign(:active_tab, "overview")
      |> assign(:dependency_data, extract_dependency_data(dependencies_mapping))
      |> assign(:risk_analysis, extract_risk_analysis(dependencies_mapping))
      |> assign(:critical_paths, extract_critical_paths(dependencies_mapping))
      |> assign(:analysis_running, false)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_dependencies", _params, socket) do
    # Reload real agent dependencies mapping data
    dependencies_mapping = EnterpriseAgents.get_dependencies_mapping()

    socket =
      socket
      |> assign(:dependency_data, extract_dependency_data(dependencies_mapping))
      |> assign(:risk_analysis, extract_risk_analysis(dependencies_mapping))
      |> assign(:critical_paths, extract_critical_paths(dependencies_mapping))

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_dependency_report", _params, socket) do
    # Implement export functionality
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("analyze_dependency", %{"id" => dependency_id}, socket) do
    socket = assign(socket, :analysis_running, true)

    # Simulate dependency analysis
    Process.send_after(self(), {:analysis_complete, dependency_id}, 3000)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:analysis_complete, _dependency_id}, socket) do
    # Reload analysis with fresh agent data
    dependencies_mapping = EnterpriseAgents.get_dependencies_mapping()

    socket =
      socket
      |> assign(:analysis_running, false)
      |> assign(:risk_analysis, extract_risk_analysis(dependencies_mapping))

    {:noreply, socket}
  end

  # Data Extraction Functions (from real agent dependencies mapping)

  defp extract_dependency_data(dependencies_mapping) do
    dependencies = Map.get(dependencies_mapping, :dependencies, [])
    categories = Map.get(dependencies_mapping, :categories, [])

    %{
      total_dependencies: length(dependencies),
      critical_dependencies: count_critical_dependencies(dependencies),
      high_risk_dependencies: count_high_risk_dependencies(dependencies),
      outdated_dependencies: count_outdated_dependencies(dependencies),
      categories: Enum.map(categories, &format_category/1),
      recent_changes: extract_recent_changes(dependencies)
    }
  end

  defp count_critical_dependencies(dependencies) do
    Enum.count(dependencies, &(&1.criticality == "critical"))
  end

  defp count_high_risk_dependencies(dependencies) do
    Enum.count(dependencies, &(&1.risk_level == "high"))
  end

  defp count_outdated_dependencies(dependencies) do
    Enum.count(dependencies, &Map.get(&1, :is_outdated, false))
  end

  defp format_category(category) do
    %{
      name: Map.get(category, :name, "Unknown"),
      count: Map.get(category, :count, 0),
      risk_level: Map.get(category, :risk_level, "medium")
    }
  end

  defp extract_recent_changes(dependencies) do
    dependencies
    |> Enum.filter(&Map.has_key?(&1, :last_change))
    |> Enum.sort_by(& &1.last_change, {:desc, DateTime})
    |> Enum.take(10)
    |> Enum.map(fn dep ->
      %{
        name: Map.get(dep, :name, "Unknown"),
        change: Map.get(dep, :change_type, "Updated"),
        timestamp: format_timestamp(Map.get(dep, :last_change)),
        impact: Map.get(dep, :impact_level, "medium")
      }
    end)
  end

  defp format_timestamp(nil), do: "Unknown"

  defp format_timestamp(%DateTime{} = dt) do
    seconds_ago = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(dt)

    cond do
      seconds_ago < 3600 -> "#{div(seconds_ago, 60)} minutes ago"
      seconds_ago < 86_400 -> "#{div(seconds_ago, 3600)} hours ago"
      true -> "#{div(seconds_ago, 86_400)} days ago"
    end
  end

  defp format_timestamp(_), do: "Unknown"

  defp extract_risk_analysis(dependencies_mapping) do
    dependencies_mapping
    |> Map.get(:risk_analysis, [])
    |> Enum.take(10)
    |> Enum.map(fn risk ->
      %{
        name: Map.get(risk, :dependency_name, "Unknown"),
        type: Map.get(risk, :dependency_type, "Unknown"),
        risk_level: Map.get(risk, :risk_level, "medium"),
        business_impact: Map.get(risk, :business_impact, "medium"),
        failure_probability: trunc(Map.get(risk, :failure_probability, 0.0) * 100),
        last_incident: format_timestamp(Map.get(risk, :last_incident)),
        sla: "#{Map.get(risk, :sla_percentage, 99.0)}%",
        mitigation_status: Map.get(risk, :mitigation_status, "monitored"),
        dependencies: Map.get(risk, :affected_systems, [])
      }
    end)
  end

  defp extract_critical_paths(dependencies_mapping) do
    dependencies_mapping
    |> Map.get(:critical_paths, [])
    |> Enum.take(10)
    |> Enum.map(fn path ->
      %{
        name: Map.get(path, :name, "Unknown Path"),
        dependencies: Map.get(path, :dependency_chain, []),
        risk_score: trunc(Map.get(path, :risk_score, 0.0) * 100),
        estimated_impact: format_impact(Map.get(path, :estimated_impact)),
        last_test: format_timestamp(Map.get(path, :last_tested)),
        status: Map.get(path, :health_status, "unknown")
      }
    end)
  end

  defp format_impact(nil), do: "Unknown"

  defp format_impact(impact) when is_number(impact) do
    cond do
      impact >= 1_000_000 -> "$#{Float.round(impact / 1_000_000, 1)}M/hour"
      impact >= 1_000 -> "$#{Float.round(impact / 1_000, 1)}K/hour"
      true -> "$#{impact}/hour"
    end
  end

  defp format_impact(impact) when is_binary(impact), do: impact

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:enterprise_dependencies}
          current_path="/enterprise/dependencies"
          page_title="Enterprise Dependencies"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="Enterprise Dependencies Management"
          subtitle="Comprehensive dependency mapping, risk assessment, and relationship analysis"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-gray-600 dark:text-gray-400">
            Dependencies management dashboard - Full implementation pending
          </p>
        </div>
      </div>
    </div>
    """
  end
end
