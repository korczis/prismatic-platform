defmodule PrismaticWeb.OperationsLive do
  @moduledoc """
  LiveView for Operations management and monitoring.

  This module provides operations-focused dashboards for DevOps, performance monitoring,
  and health checks across the Prismatic Platform infrastructure.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :current_page, :operations)}
  end

  @impl true
  def handle_params(%{"action" => action}, _url, socket) do
    action_atom = String.to_existing_atom(action)
    {:noreply, assign(socket, :action, action_atom)}
  rescue
    ArgumentError ->
      {:noreply, assign(socket, :action, :devops)}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, assign(socket, :action, :devops)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <.auto_breadcrumb
        current_page={@current_page}
        current_path={@socket.request_path}
        page_title={get_page_title(@action)}
      />

      <div class="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:px-8">
        <!-- Operations Header -->
        <div class="mb-8">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Operations Center
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-400">
                {get_page_description(@action)}
              </p>
            </div>
            <div class="flex items-center space-x-3">
              <.status_indicator status="operational" />
            </div>
          </div>
        </div>
        
    <!-- Operations Navigation Tabs -->
        <div class="mb-6">
          <nav class="flex space-x-8" aria-label="Operations tabs">
            <.operations_tab action={@action} target_action={:devops} label="DevOps Console" />
            <.operations_tab
              action={@action}
              target_action={:performance}
              label="Performance Monitoring"
            />
            <.operations_tab action={@action} target_action={:health} label="Health Checks" />
          </nav>
        </div>
        
    <!-- Operations Content -->
        <div class="space-y-6">
          <%= case @action do %>
            <% :devops -> %>
              <.devops_console />
            <% :performance -> %>
              <.performance_monitoring />
            <% :health -> %>
              <.health_checks />
            <% _ -> %>
              <.devops_console />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Tab component for operations navigation
  attr :action, :atom, required: true
  attr :target_action, :atom, required: true
  attr :label, :string, required: true

  defp operations_tab(assigns) do
    ~H"""
    <.link
      patch={"/operations/#{@target_action}"}
      class={[
        "whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
        if(@action == @target_action,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      {@label}
    </.link>
    """
  end

  # Status indicator component
  attr :status, :string, required: true

  defp status_indicator(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <div class={[
        "h-3 w-3 rounded-full",
        case @status do
          "operational" -> "bg-green-500"
          "warning" -> "bg-yellow-500"
          "critical" -> "bg-red-500"
          _ -> "bg-gray-500"
        end
      ]}>
      </div>
      <span class="text-sm font-medium text-gray-700 dark:text-gray-300 capitalize">
        {@status}
      </span>
    </div>
    """
  end

  # DevOps Console Section
  defp devops_console(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Development Operations -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Development Operations
        </h3>
        <div class="space-y-4">
          <.devops_metric label="Active Deployments" value="3" trend="stable" />
          <.devops_metric label="Pipeline Success Rate" value="98.5%" trend="up" />
          <.devops_metric label="Mean Time to Deploy" value="4.2 min" trend="down" />
          <.devops_metric label="Failed Builds (24h)" value="2" trend="stable" />
        </div>
      </div>
      
    <!-- Infrastructure Status -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Infrastructure Status
        </h3>
        <div class="space-y-4">
          <.infrastructure_item name="Kubernetes Cluster" status="healthy" nodes="5" />
          <.infrastructure_item name="Load Balancer" status="healthy" connections="1,247" />
          <.infrastructure_item name="Database Cluster" status="healthy" queries="15.2K/min" />
          <.infrastructure_item name="Redis Cache" status="healthy" memory="2.1GB" />
        </div>
      </div>
      
    <!-- Recent Activities -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 lg:col-span-2">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Recent Activities
        </h3>
        <div class="space-y-3">
          <.activity_item
            action="Deployment"
            description="prismatic-web v1.2.3 deployed to production"
            timestamp="2 minutes ago"
            status="success"
          />
          <.activity_item
            action="Scaling"
            description="Auto-scaled web servers from 3 to 5 instances"
            timestamp="15 minutes ago"
            status="info"
          />
          <.activity_item
            action="Alert"
            description="High memory usage detected on worker-02"
            timestamp="1 hour ago"
            status="warning"
          />
        </div>
      </div>
    </div>
    """
  end

  # Performance Monitoring Section
  defp performance_monitoring(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Performance Metrics -->
      <div class="lg:col-span-2 space-y-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Real-time Performance Metrics
          </h3>
          <div class="grid grid-cols-2 gap-4">
            <.perf_metric label="Response Time" value="145ms" change="-5ms" trend="good" />
            <.perf_metric label="Throughput" value="1,247 req/s" change="+12%" trend="good" />
            <.perf_metric label="Error Rate" value="0.12%" change="-0.03%" trend="good" />
            <.perf_metric label="CPU Usage" value="34%" change="+2%" trend="neutral" />
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Performance Trends
          </h3>
          <div class="h-64 flex items-center justify-center text-gray-500 dark:text-gray-400">
            [Performance charts would be integrated here with Chart.js]
          </div>
        </div>
      </div>
      
    <!-- Performance Alerts -->
      <div class="space-y-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Performance Alerts
          </h3>
          <div class="space-y-3">
            <.perf_alert
              level="warning"
              metric="Memory Usage"
              value="87%"
              threshold="85%"
              timestamp="5 minutes ago"
            />
            <.perf_alert
              level="info"
              metric="Disk I/O"
              value="High activity"
              threshold="Normal"
              timestamp="12 minutes ago"
            />
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Top Bottlenecks
          </h3>
          <div class="space-y-3">
            <.bottleneck_item component="Database Query" impact="High" action="Optimize" />
            <.bottleneck_item component="Asset Loading" impact="Medium" action="Cache" />
            <.bottleneck_item component="API Calls" impact="Low" action="Monitor" />
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Health Checks Section
  defp health_checks(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- System Health Overview -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          System Health Overview
        </h3>
        <div class="space-y-4">
          <.health_check_item service="Web Application" status="healthy" response_time="45ms" />
          <.health_check_item service="Database" status="healthy" response_time="12ms" />
          <.health_check_item service="Cache Layer" status="healthy" response_time="3ms" />
          <.health_check_item service="Search Engine" status="warning" response_time="156ms" />
          <.health_check_item service="File Storage" status="healthy" response_time="23ms" />
        </div>
      </div>
      
    <!-- Detailed Health Metrics -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Detailed Health Metrics
        </h3>
        <div class="space-y-4">
          <.health_metric category="Availability" value="99.97%" target="99.9%" status="good" />
          <.health_metric category="Performance" value="95.2%" target="95%" status="good" />
          <.health_metric category="Error Rate" value="0.03%" target="< 0.1%" status="good" />
          <.health_metric category="Resource Usage" value="67%" target="< 80%" status="good" />
        </div>
      </div>
      
    <!-- Historical Health Data -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 lg:col-span-2">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Health Trends (Last 24 Hours)
        </h3>
        <div class="h-64 flex items-center justify-center text-gray-500 dark:text-gray-400">
          [Health trend charts would be integrated here with Chart.js]
        </div>
      </div>
    </div>
    """
  end

  # Helper components for various metrics and indicators
  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :trend, :string, required: true

  defp devops_metric(assigns) do
    ~H"""
    <div class="flex items-center justify-between">
      <span class="text-sm text-gray-600 dark:text-gray-400">{@label}</span>
      <div class="flex items-center space-x-2">
        <span class="text-sm font-semibold text-gray-900 dark:text-white">{@value}</span>
        <.trend_indicator trend={@trend} />
      </div>
    </div>
    """
  end

  attr :trend, :string, required: true

  defp trend_indicator(assigns) do
    {icon, color} =
      case assigns.trend do
        "up" -> {"↗", "text-green-500"}
        "down" -> {"↘", "text-red-500"}
        "stable" -> {"→", "text-gray-500"}
        _ -> {"→", "text-gray-500"}
      end

    assigns = assign(assigns, icon: icon, color: color)

    ~H"""
    <span class={[@color, "text-xs font-medium"]}>{@icon}</span>
    """
  end

  # Additional helper functions for page metadata
  defp get_page_title(:devops), do: "DevOps Console"
  defp get_page_title(:performance), do: "Performance Monitoring"
  defp get_page_title(:health), do: "Health Checks"
  defp get_page_title(_), do: "Operations"

  defp get_page_description(:devops), do: "Monitor development operations and infrastructure status"

  defp get_page_description(:performance), do: "Real-time performance metrics and bottleneck analysis"

  defp get_page_description(:health), do: "Comprehensive system health monitoring and checks"
  defp get_page_description(_), do: "Operations management and monitoring"

  # Infrastructure item component
  attr :name, :string, required: true
  attr :status, :string, required: true
  attr :nodes, :string, default: nil
  attr :connections, :string, default: nil
  attr :queries, :string, default: nil
  attr :memory, :string, default: nil

  defp infrastructure_item(assigns) do
    detail =
      assigns.nodes || assigns.connections || assigns.queries || assigns.memory || "Running"

    assigns = assign(assigns, :detail, detail)

    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center space-x-3">
        <div class={[
          "h-2 w-2 rounded-full",
          if(@status == "healthy", do: "bg-green-500", else: "bg-red-500")
        ]}>
        </div>
        <span class="text-sm font-medium text-gray-900 dark:text-white">{@name}</span>
      </div>
      <span class="text-sm text-gray-600 dark:text-gray-400">{@detail}</span>
    </div>
    """
  end

  # Activity item component
  attr :action, :string, required: true
  attr :description, :string, required: true
  attr :timestamp, :string, required: true
  attr :status, :string, required: true

  defp activity_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class={[
        "h-2 w-2 rounded-full mt-2",
        case @status do
          "success" -> "bg-green-500"
          "warning" -> "bg-yellow-500"
          "error" -> "bg-red-500"
          _ -> "bg-blue-500"
        end
      ]}>
      </div>
      <div class="flex-1 min-w-0">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-900 dark:text-white">{@action}</span>
          <span class="text-xs text-gray-500 dark:text-gray-400">{@timestamp}</span>
        </div>
        <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">{@description}</p>
      </div>
    </div>
    """
  end

  # Performance metric component
  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :change, :string, required: true
  attr :trend, :string, required: true

  defp perf_metric(assigns) do
    ~H"""
    <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
      <div class="flex items-center justify-between">
        <span class="text-sm text-gray-600 dark:text-gray-400">{@label}</span>
        <.trend_indicator trend={@trend} />
      </div>
      <div class="mt-2">
        <span class="text-lg font-semibold text-gray-900 dark:text-white">{@value}</span>
        <span class={[
          "text-sm ml-2",
          case @trend do
            "good" -> "text-green-600 dark:text-green-400"
            "neutral" -> "text-gray-600 dark:text-gray-400"
            _ -> "text-red-600 dark:text-red-400"
          end
        ]}>
          {@change}
        </span>
      </div>
    </div>
    """
  end

  # Performance alert component
  attr :level, :string, required: true
  attr :metric, :string, required: true
  attr :value, :string, required: true
  attr :threshold, :string, required: true
  attr :timestamp, :string, required: true

  defp perf_alert(assigns) do
    ~H"""
    <div class="flex items-start space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class={[
        "h-2 w-2 rounded-full mt-2",
        case @level do
          "warning" -> "bg-yellow-500"
          "critical" -> "bg-red-500"
          _ -> "bg-blue-500"
        end
      ]}>
      </div>
      <div class="flex-1">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-900 dark:text-white">{@metric}</span>
          <span class="text-xs text-gray-500 dark:text-gray-400">{@timestamp}</span>
        </div>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          Current: {@value} | Threshold: {@threshold}
        </p>
      </div>
    </div>
    """
  end

  # Bottleneck item component
  attr :component, :string, required: true
  attr :impact, :string, required: true
  attr :action, :string, required: true

  defp bottleneck_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div>
        <span class="text-sm font-medium text-gray-900 dark:text-white">{@component}</span>
        <span class={[
          "text-xs ml-2 px-2 py-1 rounded-full",
          case @impact do
            "High" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
            "Medium" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
            _ -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
          end
        ]}>
          {@impact}
        </span>
      </div>
      <button class="text-sm text-indigo-600 dark:text-indigo-400 hover:text-indigo-800 dark:hover:text-indigo-300">
        {@action}
      </button>
    </div>
    """
  end

  # Health check item component
  attr :service, :string, required: true
  attr :status, :string, required: true
  attr :response_time, :string, required: true

  defp health_check_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center space-x-3">
        <div class={[
          "h-3 w-3 rounded-full",
          case @status do
            "healthy" -> "bg-green-500"
            "warning" -> "bg-yellow-500"
            _ -> "bg-red-500"
          end
        ]}>
        </div>
        <span class="text-sm font-medium text-gray-900 dark:text-white">{@service}</span>
      </div>
      <div class="text-right">
        <div class="text-sm text-gray-600 dark:text-gray-400">{@response_time}</div>
        <div class={[
          "text-xs capitalize",
          case @status do
            "healthy" -> "text-green-600 dark:text-green-400"
            "warning" -> "text-yellow-600 dark:text-yellow-400"
            _ -> "text-red-600 dark:text-red-400"
          end
        ]}>
          {@status}
        </div>
      </div>
    </div>
    """
  end

  # Health metric component
  attr :category, :string, required: true
  attr :value, :string, required: true
  attr :target, :string, required: true
  attr :status, :string, required: true

  defp health_metric(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div>
        <span class="text-sm font-medium text-gray-900 dark:text-white">{@category}</span>
        <div class="text-xs text-gray-500 dark:text-gray-400">Target: {@target}</div>
      </div>
      <div class="text-right">
        <span class="text-sm font-semibold text-gray-900 dark:text-white">{@value}</span>
        <div class={[
          "text-xs",
          if(@status == "good",
            do: "text-green-600 dark:text-green-400",
            else: "text-red-600 dark:text-red-400"
          )
        ]}>
          {if @status == "good", do: "✓ Good", else: "⚠ Needs attention"}
        </div>
      </div>
    </div>
    """
  end
end
