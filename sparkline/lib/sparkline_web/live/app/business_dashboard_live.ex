defmodule SparklineWeb.App.BusinessDashboardLive do
  @moduledoc """
  Phase 1 Business Dashboard LiveView.

  Displays exactly 9 metrics as specified in Phase 1 Lock v1.1:
  - Registrations: Today's, Yesterday's, 7-Day Count
  - Packages: Distribution, Workspaces with First Paid Purchase Today
  - Usage: Daily Active, Weekly Active, Zero-Usage Workspaces
  - Risk Signal: Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)

  NO interpretation, NO percentages, NO trends - raw counts only.
  """

  use SparklineWeb, :live_view
  alias Sparkline.BusinessMetrics

  # Refresh every 30 seconds
  @refresh_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Schedule periodic refresh
      Process.send_after(self(), :refresh, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Business Dashboard")
      |> assign(:loading, true)
      |> assign(:metrics, nil)
      |> assign(:last_updated, nil)
      |> load_metrics()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    # Schedule next refresh
    Process.send_after(self(), :refresh, @refresh_interval)

    {:noreply, load_metrics(socket)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_metrics(socket)}
  end

  defp load_metrics(socket) do
    metrics = BusinessMetrics.get_dashboard_metrics()

    socket
    |> assign(:loading, false)
    |> assign(:metrics, metrics)
    |> assign(:last_updated, DateTime.utc_now())
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 py-8">
      <div class="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Header with branding -->
        <header class="mb-6 flex items-center justify-between flex-shrink-0">
          <div class="flex items-center gap-3">
            <a href="https://viral.expert" class="flex items-center gap-2 group flex-shrink-0">
              <svg
                class="h-10 w-10 text-red-600 flex-shrink-0"
                width="40"
                height="40"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 10V3L4 14h7v7l9-11h-7z"
                />
              </svg>
              <span class="text-base font-semibold text-gray-900 group-hover:text-red-600 transition-colors whitespace-nowrap">
                viral.expert
              </span>
            </a>
          </div>
          <form method="post" action="/auth/session" class="m-0 flex-shrink-0">
            <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
            <input type="hidden" name="_method" value="delete" />
            <button
              type="submit"
              class="text-sm text-gray-600 hover:text-gray-900 font-medium transition-colors"
            >
              Logout
            </button>
          </form>
        </header>
        
    <!-- Warning: Shared Database -->
        <div class="mb-6 rounded-lg border border-amber-200 bg-amber-50 p-4 text-sm text-amber-900">
          <div class="flex">
            <div class="flex-shrink-0">
              <svg
                class="h-5 w-5 text-amber-600"
                viewBox="0 0 20 20"
                fill="currentColor"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path
                  fill-rule="evenodd"
                  d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
            <div class="ml-3">
              <p class="text-sm">
                <strong>Shared Database:</strong>
                Staging and Production share the same database. Metrics show combined data from both environments.
              </p>
            </div>
          </div>
        </div>
        
    <!-- Main content card -->
        <main class="rounded-2xl border border-gray-200 bg-white p-6 shadow-sm">
          <!-- Header -->
          <div class="sm:flex sm:items-center sm:justify-between mb-8 pb-6 border-b border-gray-200">
            <div>
              <h1 class="text-2xl font-bold text-gray-900">Business Dashboard</h1>
              <p class="mt-2 text-sm text-gray-600">Phase 1 Metrics - Raw Counts Only</p>
            </div>
            <div class="mt-4 sm:mt-0 flex items-center space-x-4">
              <button
                phx-click="refresh"
                disabled={@loading}
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 transition-colors"
              >
                ↻ Refresh
              </button>
              <div :if={@last_updated} class="text-sm text-gray-500">
                Last updated: {format_time(@last_updated)}
              </div>
            </div>
          </div>
          <!-- Loading State -->
          <div :if={@loading} class="flex justify-center items-center h-64">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
          </div>
          
    <!-- Metrics Grid -->
          <div :if={!@loading && @metrics} class="space-y-8">
            <!-- Registration Metrics -->
            <div>
              <h2 class="text-lg font-semibold text-gray-900 mb-4">Registrations</h2>
              <div class="grid grid-cols-1 gap-5 sm:grid-cols-3">
                <.metric_card
                  title="Today's Registrations"
                  value={@metrics.registration_metrics.todays_registrations}
                />
                <.metric_card
                  title="Yesterday's Registrations"
                  value={@metrics.registration_metrics.yesterdays_registrations}
                />
                <.metric_card
                  title="7-Day Registration Count"
                  value={@metrics.registration_metrics.seven_day_registration_count}
                />
              </div>
            </div>
            
    <!-- Package Metrics -->
            <div>
              <h2 class="text-lg font-semibold text-gray-900 mb-4">Packages</h2>
              <div class="grid grid-cols-1 gap-5 sm:grid-cols-2">
                <.package_distribution_card distribution={
                  @metrics.package_metrics.package_distribution
                } />
                <.metric_card
                  title="Workspaces with First Paid Purchase Today"
                  value={@metrics.package_metrics.workspaces_with_first_paid_purchase_today}
                />
              </div>
            </div>
            
    <!-- Workspace Usage Metrics -->
            <div>
              <h2 class="text-lg font-semibold text-gray-900 mb-4">Workspace Usage</h2>
              <div class="grid grid-cols-1 gap-5 sm:grid-cols-3">
                <.metric_card
                  title="Daily Active Workspaces"
                  value={@metrics.usage_metrics.daily_active_workspaces}
                />
                <.metric_card
                  title="Weekly Active Workspaces"
                  value={@metrics.usage_metrics.weekly_active_workspaces}
                />
                <.metric_card
                  title="Zero-Usage Workspaces (7d)"
                  value={@metrics.usage_metrics.zero_usage_workspaces_7d}
                />
              </div>
            </div>
            
    <!-- Risk Signal -->
            <div>
              <h2 class="text-lg font-semibold text-gray-900 mb-4">Risk Signal</h2>
              <div class="grid grid-cols-1 gap-5 sm:grid-cols-1">
                <.metric_card
                  title="Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)"
                  value={@metrics.risk_metrics.paid_workspaces_with_balance_and_no_usage}
                />
              </div>
            </div>
          </div>
        </main>
      </div>
    </div>
    """
  end

  # Component: Simple metric card
  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <dt class="text-sm font-medium text-gray-500 truncate">
          {@title}
        </dt>
        <dd class="mt-2 text-3xl font-bold text-gray-900">
          {format_number(@value)}
        </dd>
      </div>
    </div>
    """
  end

  # Component: Package distribution card
  defp package_distribution_card(assigns) do
    ~H"""
    <div class="bg-white overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <dt class="text-sm font-medium text-gray-500 mb-4">
          Package Distribution
        </dt>
        <dd class="space-y-2">
          <div :for={item <- @distribution} class="flex justify-between">
            <span class="text-sm text-gray-600 capitalize">
              {item.subscription_plan}
            </span>
            <span class="text-sm font-semibold text-gray-900">
              {format_number(item.count)}
            </span>
          </div>
        </dd>
      </div>
    </div>
    """
  end

  # Helpers

  defp format_number(nil), do: "0"
  defp format_number(num) when is_integer(num), do: Integer.to_string(num)
  defp format_number(num), do: to_string(num)

  defp format_time(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
