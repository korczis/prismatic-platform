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
    <div>
      <p class="mb-2 font-bold">viral.expert — Admin</p>
      <form method="post" action="/auth/session" class="inline mb-4">
        <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
        <input type="hidden" name="_method" value="delete" />
        <button
          type="submit"
          class="bg-transparent border border-gray-300 px-2 py-1 cursor-pointer"
        >
          Logout
        </button>
      </form>

      <h1 class="mb-4 text-2xl font-bold">Business Dashboard</h1>

      <button
        phx-click="refresh"
        disabled={@loading}
        class="bg-sky-600 text-white border-none px-4 py-2 rounded cursor-pointer mb-4"
      >
        ↻ Refresh
      </button>
      <span :if={@last_updated} class="ml-2 text-sm text-gray-500">
        Last updated: {format_time(@last_updated)}
      </span>

      <div :if={@loading} class="text-center p-8">
        Loading...
      </div>

      <div :if={!@loading && @metrics}>
        <h2 class="mt-4 mb-2 font-bold">Registrations</h2>
        <div class="flex gap-4 flex-wrap mb-4">
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">Today's Registrations</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.registration_metrics.todays_registrations)}
            </div>
          </div>
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">Yesterday's Registrations</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.registration_metrics.yesterdays_registrations)}
            </div>
          </div>
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">7-Day Registration Count</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.registration_metrics.seven_day_registration_count)}
            </div>
          </div>
        </div>

        <h2 class="mt-4 mb-2 font-bold">Packages</h2>
        <div class="flex gap-4 flex-wrap mb-4">
          <div class="p-2 border border-gray-300 rounded min-w-[160px]">
            <div class="text-xs text-gray-500">Package Distribution</div>
            <div
              :for={item <- @metrics.package_metrics.package_distribution}
              class="flex justify-between my-1"
            >
              <span class="text-sm text-gray-700">{item.subscription_plan}</span>
              <span class="text-sm font-bold">{format_number(item.count)}</span>
            </div>
          </div>
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">First Paid Purchase Today</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.package_metrics.workspaces_with_first_paid_purchase_today)}
            </div>
          </div>
        </div>

        <h2 class="mt-4 mb-2 font-bold">Workspace Usage</h2>
        <div class="flex gap-4 flex-wrap mb-4">
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">Daily Active Workspaces</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.usage_metrics.daily_active_workspaces)}
            </div>
          </div>
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">Weekly Active Workspaces</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.usage_metrics.weekly_active_workspaces)}
            </div>
          </div>
          <div class="p-2 border border-gray-300 rounded min-w-[120px]">
            <div class="text-xs text-gray-500">Zero-Usage Workspaces (7d)</div>
            <div class="text-2xl font-bold">
              {format_number(@metrics.usage_metrics.zero_usage_workspaces_7d)}
            </div>
          </div>
        </div>

        <h2 class="mt-4 mb-2 font-bold">Risk Signal</h2>
        <div class="p-2 border border-gray-300 rounded max-w-[300px]">
          <div class="text-xs text-gray-500">Paid Workspaces (Balance > 5, No Usage 7d)</div>
          <div class="text-2xl font-bold">
            {format_number(@metrics.risk_metrics.paid_workspaces_with_balance_and_no_usage)}
          </div>
        </div>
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
