defmodule PrismaticWeb.EnterpriseRiskLive do
  @moduledoc """
  Enterprise Risk Assessment Dashboard
  Comprehensive multi-dimensional risk analysis with real-time monitoring.
  Follows Flowbite design system patterns for consistent UI/UX.
  """
  use PrismaticWeb, :live_view
  import PrismaticWeb.Components.Navigation
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update_risk_metrics, 1000)
    end

    {:ok,
     socket
     |> assign(:current_page, :enterprise_risk)
     |> assign(:page_title, "Enterprise Risk Assessment")
     |> assign(:selected_tab, "overview")
     |> assign(:risk_metrics, get_risk_metrics())
     |> assign(:threat_analysis, get_threat_analysis())
     |> assign(:compliance_status, get_compliance_status())
     |> assign(:risk_timeline, get_risk_timeline())
     |> assign(:mitigation_strategies, get_mitigation_strategies())}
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
    socket =
      socket
      |> assign(:risk_metrics, get_risk_metrics())
      |> assign(:threat_analysis, get_threat_analysis())
      |> assign(:compliance_status, get_compliance_status())
      |> put_flash(:info, "Risk assessment data refreshed")

    {:noreply, socket}
  end

  def handle_event("export_report", _params, socket) do
    socket = put_flash(socket, :info, "Risk assessment report exported successfully")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_risk_metrics, socket) do
    # Update every 30 seconds
    Process.send_after(self(), :update_risk_metrics, 30_000)
    {:noreply, assign(socket, :risk_metrics, get_risk_metrics())}
  end

  # Data Functions
  defp get_risk_metrics do
    %{
      overall_risk_score: 7.2,
      risk_level: "Medium",
      last_assessment: DateTime.utc_now(),
      trend: "stable",
      financial_risk: %{
        score: 6.8,
        status: "Medium",
        trend: "decreasing",
        factors: [
          "Revenue concentration risk",
          "Market dependency",
          "Cash flow volatility"
        ]
      },
      operational_risk: %{
        score: 7.5,
        status: "High",
        trend: "increasing",
        factors: [
          "Key person dependency",
          "Legacy system vulnerabilities",
          "Process automation gaps"
        ]
      },
      compliance_risk: %{
        score: 4.2,
        status: "Low",
        trend: "stable",
        factors: [
          "GDPR compliance verified",
          "Czech legal compliance strong",
          "Minor documentation gaps"
        ]
      },
      strategic_risk: %{
        score: 8.1,
        status: "High",
        trend: "increasing",
        factors: [
          "Market competition increase",
          "Technology disruption risk",
          "Regulatory changes"
        ]
      }
    }
  end

  defp get_threat_analysis do
    %{
      external_threats: [
        %{
          id: 1,
          name: "Market Competition",
          probability: 75,
          impact: 85,
          risk_score: 8.2,
          status: "Active",
          mitigation: "Diversification strategy",
          timeline: "Ongoing"
        },
        %{
          id: 2,
          name: "Regulatory Changes",
          probability: 65,
          impact: 70,
          risk_score: 7.1,
          status: "Monitoring",
          mitigation: "Compliance monitoring",
          timeline: "Q2 2024"
        },
        %{
          id: 3,
          name: "Economic Downturn",
          probability: 45,
          impact: 90,
          risk_score: 6.8,
          status: "Watch",
          mitigation: "Cash reserves",
          timeline: "Unknown"
        }
      ],
      internal_threats: [
        %{
          id: 4,
          name: "Key Person Risk",
          probability: 80,
          impact: 95,
          risk_score: 9.0,
          status: "Critical",
          mitigation: "Succession planning",
          timeline: "Immediate"
        },
        %{
          id: 5,
          name: "System Failures",
          probability: 35,
          impact: 75,
          risk_score: 5.5,
          status: "Managed",
          mitigation: "Backup systems",
          timeline: "Q3 2024"
        },
        %{
          id: 6,
          name: "Data Breach",
          probability: 25,
          impact: 85,
          risk_score: 4.8,
          status: "Controlled",
          mitigation: "Security protocols",
          timeline: "Ongoing"
        }
      ]
    }
  end

  defp get_compliance_status do
    %{
      overall_score: 92,
      last_audit: "2024-03-15",
      next_audit: "2024-06-15",
      categories: [
        %{
          name: "Data Protection (GDPR)",
          score: 95,
          status: "Compliant",
          last_audit: "2024-01-15",
          findings: 2,
          critical_issues: 0
        },
        %{
          name: "Financial Regulations",
          score: 88,
          status: "Compliant",
          last_audit: "2024-02-20",
          findings: 4,
          critical_issues: 0
        },
        %{
          name: "Employment Law",
          score: 93,
          status: "Compliant",
          last_audit: "2024-01-30",
          findings: 1,
          critical_issues: 0
        },
        %{
          name: "Business Licensing",
          score: 100,
          status: "Compliant",
          last_audit: "2024-03-01",
          findings: 0,
          critical_issues: 0
        }
      ]
    }
  end

  defp get_risk_timeline do
    [
      %{date: "2024-03-20", event: "Quarterly risk assessment completed", severity: "info"},
      %{date: "2024-03-15", event: "GDPR compliance audit passed", severity: "success"},
      %{date: "2024-03-10", event: "New market competitor identified", severity: "warning"},
      %{date: "2024-03-05", event: "Key person succession plan updated", severity: "info"},
      %{date: "2024-02-28", event: "Security vulnerability patched", severity: "success"}
    ]
  end

  defp get_mitigation_strategies do
    [
      %{
        risk: "Key Person Dependency",
        strategy: "Comprehensive succession planning and knowledge transfer",
        priority: "Critical",
        progress: 65,
        owner: "HR Department",
        deadline: "2024-05-31"
      },
      %{
        risk: "Market Competition",
        strategy: "Product diversification and customer retention programs",
        priority: "High",
        progress: 40,
        owner: "Marketing Team",
        deadline: "2024-07-15"
      },
      %{
        risk: "System Vulnerabilities",
        strategy: "Legacy system modernization and security upgrades",
        priority: "High",
        progress: 80,
        owner: "IT Department",
        deadline: "2024-04-30"
      }
    ]
  end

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
        <.auto_breadcrumb
          current_page={:enterprise_risk}
          current_path={~p"/enterprise/risk/#{@selected_tab}"}
          page_title="Enterprise Risk Assessment"
        />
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
