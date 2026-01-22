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
      <p style="margin: 0 0 8px 0; font-weight: bold;">viral.expert — Admin</p>
      <form method="post" action="/auth/session" style="display: inline; margin: 0 0 16px 0;">
        <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
        <input type="hidden" name="_method" value="delete" />
        <button
          type="submit"
          style="background: none; border: 1px solid #ccc; padding: 4px 8px; cursor: pointer;"
        >
          Logout
        </button>
      </form>

      <h1 style="margin: 0 0 16px 0; font-size: 24px; font-weight: bold;">Business Dashboard</h1>

      <div style="margin-bottom: 16px; padding: 8px; background: #fff3cd; border: 1px solid #ffeaa7; border-radius: 4px;">
        <strong>⚠️ Shared Database:</strong>
        Staging and Production share the same database. Metrics show combined data from both environments.
      </div>

      <button
        phx-click="refresh"
        disabled={@loading}
        style="background: #007cba; color: white; border: none; padding: 8px 16px; border-radius: 4px; cursor: pointer; margin-bottom: 16px;"
      >
        ↻ Refresh
      </button>
      <span :if={@last_updated} style="margin-left: 8px; font-size: 14px; color: #666;">
        Last updated: {format_time(@last_updated)}
      </span>

      <div :if={@loading} style="text-align: center; padding: 32px;">
        Loading...
      </div>

      <div :if={!@loading && @metrics}>
        <h2 style="margin: 16px 0 8px 0; font-weight: bold;">Registrations</h2>
        <div style="display: flex; gap: 16px; flex-wrap: wrap; margin-bottom: 16px;">
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">Today's Registrations</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.registration_metrics.todays_registrations)}
            </div>
          </div>
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">Yesterday's Registrations</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.registration_metrics.yesterdays_registrations)}
            </div>
          </div>
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">7-Day Registration Count</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.registration_metrics.seven_day_registration_count)}
            </div>
          </div>
        </div>

        <h2 style="margin: 16px 0 8px 0; font-weight: bold;">Packages</h2>
        <div style="display: flex; gap: 16px; flex-wrap: wrap; margin-bottom: 16px;">
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 160px;">
            <div style="font-size: 12px; color: #666;">Package Distribution</div>
            <div
              :for={item <- @metrics.package_metrics.package_distribution}
              style="display: flex; justify-content: space-between; margin: 4px 0;"
            >
              <span style="font-size: 14px; color: #333;">{item.subscription_plan}</span>
              <span style="font-size: 14px; font-weight: bold;">{format_number(item.count)}</span>
            </div>
          </div>
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">First Paid Purchase Today</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.package_metrics.workspaces_with_first_paid_purchase_today)}
            </div>
          </div>
        </div>

        <h2 style="margin: 16px 0 8px 0; font-weight: bold;">Workspace Usage</h2>
        <div style="display: flex; gap: 16px; flex-wrap: wrap; margin-bottom: 16px;">
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">Daily Active Workspaces</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.usage_metrics.daily_active_workspaces)}
            </div>
          </div>
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">Weekly Active Workspaces</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.usage_metrics.weekly_active_workspaces)}
            </div>
          </div>
          <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; min-width: 120px;">
            <div style="font-size: 12px; color: #666;">Zero-Usage Workspaces (7d)</div>
            <div style="font-size: 24px; font-weight: bold;">
              {format_number(@metrics.usage_metrics.zero_usage_workspaces_7d)}
            </div>
          </div>
        </div>

        <h2 style="margin: 16px 0 8px 0; font-weight: bold;">Risk Signal</h2>
        <div style="padding: 8px; border: 1px solid #ddd; border-radius: 4px; max-width: 300px;">
          <div style="font-size: 12px; color: #666;">Paid Workspaces (Balance > 5, No Usage 7d)</div>
          <div style="font-size: 24px; font-weight: bold;">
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
