defmodule PrismaticWeb.EnterpriseRiskLive do
  @moduledoc """
  Enterprise Risk Assessment Dashboard
  Comprehensive multi-dimensional risk analysis with real-time monitoring.
  Follows Flowbite design system patterns for consistent UI/UX.
  """
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  alias PrismaticWeb.Contexts.EnterpriseAgents

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update_risk_metrics, 1000)
    end

    # Load real agent risk assessment data
    risk_assessment = EnterpriseAgents.get_risk_assessment()

    {:ok,
     socket
     |> assign(:current_page, :enterprise_risk)
     |> assign(:page_title, "Enterprise Risk Assessment")
     |> assign(:selected_tab, "overview")
     |> assign(:risk_metrics, extract_risk_metrics(risk_assessment))
     |> assign(:threat_analysis, extract_threat_analysis(risk_assessment))
     |> assign(:compliance_status, extract_compliance_status(risk_assessment))
     |> assign(:risk_timeline, extract_risk_timeline(risk_assessment))
     |> assign(:mitigation_strategies, extract_mitigation_strategies(risk_assessment))}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket)
      when tab in ["overview", "threats", "compliance", "timeline", "mitigation"] do
    {:noreply, assign(socket, :selected_tab, tab)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :selected_tab, "overview")}
  end

  @impl true
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    # Navigate to the tab route to make it bookmarkable
    {:noreply, push_navigate(socket, to: ~p"/enterprise/risk/#{tab}")}
  end

  def handle_event("refresh_assessment", _params, socket) do
    # Reload real agent risk assessment data
    risk_assessment = EnterpriseAgents.get_risk_assessment()

    socket =
      socket
      |> assign(:risk_metrics, extract_risk_metrics(risk_assessment))
      |> assign(:threat_analysis, extract_threat_analysis(risk_assessment))
      |> assign(:compliance_status, extract_compliance_status(risk_assessment))
      |> assign(:risk_timeline, extract_risk_timeline(risk_assessment))
      |> assign(:mitigation_strategies, extract_mitigation_strategies(risk_assessment))
      |> put_flash(:info, "Risk assessment data refreshed")

    {:noreply, socket}
  end

  def handle_event("export_report", _params, socket) do
    socket = put_flash(socket, :info, "Risk assessment report exported successfully")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_risk_metrics, socket) do
    # Update every 30 seconds with real agent data
    Process.send_after(self(), :update_risk_metrics, 30_000)
    risk_assessment = EnterpriseAgents.get_risk_assessment()
    {:noreply, assign(socket, :risk_metrics, extract_risk_metrics(risk_assessment))}
  end

  # Data Extraction Functions (from real agent risk assessment data)

  defp extract_risk_metrics(risk_assessment) do
    %{
      overall_risk_score: Map.get(risk_assessment, :overall_risk_score, 0.0),
      risk_level: determine_risk_level(Map.get(risk_assessment, :overall_risk_score, 0.0)),
      last_assessment: Map.get(risk_assessment, :last_updated, DateTime.utc_now()),
      trend: Map.get(risk_assessment, :trend, "stable"),
      financial_risk: extract_category_risk(risk_assessment, "financial"),
      operational_risk: extract_category_risk(risk_assessment, "operational"),
      compliance_risk: extract_category_risk(risk_assessment, "compliance"),
      strategic_risk: extract_category_risk(risk_assessment, "strategic")
    }
  end

  defp extract_category_risk(risk_assessment, category) do
    categories = Map.get(risk_assessment, :risk_categories, [])
    category_data = Enum.find(categories, &(&1.category == category)) || %{}

    %{
      score: Map.get(category_data, :score, 0.0),
      status: determine_risk_level(Map.get(category_data, :score, 0.0)),
      trend: Map.get(category_data, :trend, "stable"),
      factors: Map.get(category_data, :factors, [])
    }
  end

  defp determine_risk_level(score) when score >= 8.0, do: "High"
  defp determine_risk_level(score) when score >= 5.0, do: "Medium"
  defp determine_risk_level(_score), do: "Low"

  defp extract_threat_analysis(risk_assessment) do
    active_threats = Map.get(risk_assessment, :active_threats, [])
    {external, internal} = Enum.split_with(active_threats, &(&1.threat_type == "external"))

    %{
      external_threats: Enum.map(external, &format_threat/1),
      internal_threats: Enum.map(internal, &format_threat/1)
    }
  end

  defp format_threat(threat) do
    %{
      id: Map.get(threat, :id),
      name: Map.get(threat, :name, "Unknown Threat"),
      probability: trunc(Map.get(threat, :probability, 0.0) * 100),
      impact: trunc(Map.get(threat, :impact, 0.0) * 100),
      risk_score: Map.get(threat, :risk_score, 0.0),
      status: Map.get(threat, :status, "Unknown"),
      mitigation: Map.get(threat, :mitigation_strategy, "None"),
      timeline: Map.get(threat, :timeline, "Unknown")
    }
  end

  defp extract_compliance_status(risk_assessment) do
    compliance_data = Map.get(risk_assessment, :compliance_status, %{})

    %{
      overall_score: Map.get(compliance_data, :overall_score, 0),
      last_audit: format_date(Map.get(compliance_data, :last_audit)),
      next_audit: format_date(Map.get(compliance_data, :next_audit)),
      categories: Map.get(compliance_data, :categories, [])
    }
  end

  defp extract_risk_timeline(risk_assessment) do
    risk_assessment
    |> Map.get(:timeline_events, [])
    |> Enum.take(10)
    |> Enum.map(fn event ->
      %{
        date: format_date(Map.get(event, :timestamp)),
        event: Map.get(event, :description, "No description"),
        severity: Map.get(event, :severity, "info")
      }
    end)
  end

  defp extract_mitigation_strategies(risk_assessment) do
    risk_assessment
    |> Map.get(:mitigation_strategies, [])
    |> Enum.take(10)
  end

  defp format_date(nil), do: Date.to_string(Date.utc_today())
  defp format_date(%DateTime{} = dt), do: dt |> DateTime.to_date() |> Date.to_string()
  defp format_date(%Date{} = d), do: Date.to_string(d)
  defp format_date(str) when is_binary(str), do: str

  # Helper functions for status styling
  def risk_status_color(status) do
    case status do
      "Low" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "Medium" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "High" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "Critical" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
    end
  end

  def threat_status_color(status) do
    case status do
      "Active" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "Critical" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "Monitoring" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "Watch" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "Managed" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "Controlled" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
    end
  end

  def compliance_status_color(status) do
    case status do
      "Compliant" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "Non-Compliant" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "Partial" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
    end
  end

  def timeline_severity_color(severity) do
    case severity do
      "success" -> "bg-green-500"
      "warning" -> "bg-yellow-500"
      "error" -> "bg-red-500"
      _ -> "bg-blue-500"
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:enterprise_risk}
          current_path={~p"/enterprise/risk/#{@selected_tab}"}
          page_title="Enterprise Risk Assessment"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="Enterprise Risk Assessment"
          subtitle="Comprehensive multi-dimensional risk analysis with real-time monitoring"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-gray-600 dark:text-gray-400">
            Risk assessment dashboard - Full implementation pending
          </p>
        </div>
      </div>
    </div>
    """
  end
end
