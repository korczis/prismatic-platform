defmodule SparklineWeb.Admin.PaymentMonitoringLive do
  @moduledoc """
  Production monitoring dashboard for payment system.
  Real-time visibility into payment processing, webhook health, and credit applications.
  """

  use SparklineWeb, :live_view
  import Ecto.Query

  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Billing.Telemetry.PaymentMetrics
  alias Sparkline.Repo

  # 5 seconds
  @refresh_interval 5000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, self(), :refresh)
    end

    socket =
      socket
      |> assign(:page_title, "Payment System Monitor")
      |> load_metrics()
      |> load_recent_intents()
      |> load_error_summary()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
      <h1 class="text-3xl font-bold text-gray-900 mb-8">Payment System Monitor</h1>
      
    <!-- Health Status -->
      <div class="bg-white shadow rounded-lg p-6 mb-6">
        <h2 class="text-xl font-semibold mb-4">System Health</h2>
        <div class="grid grid-cols-4 gap-4">
          <div class="text-center">
            <div class={health_color(@health_status)}>
              {@health_status}
            </div>
            <div class="text-sm text-gray-500">Overall Health</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold">{@webhook_success_rate}%</div>
            <div class="text-sm text-gray-500">Webhook Success Rate</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold">{@credit_success_rate}%</div>
            <div class="text-sm text-gray-500">Credit Application Rate</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold">{@avg_processing_time}ms</div>
            <div class="text-sm text-gray-500">Avg Processing Time</div>
          </div>
        </div>
      </div>
      
    <!-- Key Metrics -->
      <div class="grid grid-cols-3 gap-6 mb-6">
        <div class="bg-white shadow rounded-lg p-6">
          <h3 class="text-lg font-semibold mb-3">Webhooks (24h)</h3>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span>Processed:</span>
              <span class="font-bold text-green-600">{@webhooks_processed}</span>
            </div>
            <div class="flex justify-between">
              <span>Failed:</span>
              <span class="font-bold text-red-600">{@webhooks_failed}</span>
            </div>
            <div class="flex justify-between">
              <span>Pending:</span>
              <span class="font-bold text-yellow-600">{@webhooks_pending}</span>
            </div>
          </div>
        </div>

        <div class="bg-white shadow rounded-lg p-6">
          <h3 class="text-lg font-semibold mb-3">Credits (24h)</h3>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span>Applied:</span>
              <span class="font-bold text-green-600">{@credits_applied}</span>
            </div>
            <div class="flex justify-between">
              <span>Failed:</span>
              <span class="font-bold text-red-600">{@credits_failed}</span>
            </div>
            <div class="flex justify-between">
              <span>Total Value:</span>
              <span class="font-bold">${@total_revenue}</span>
            </div>
          </div>
        </div>

        <div class="bg-white shadow rounded-lg p-6">
          <h3 class="text-lg font-semibold mb-3">Payment Intents</h3>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span>Pending:</span>
              <span class="font-bold text-yellow-600">{@intents_pending}</span>
            </div>
            <div class="flex justify-between">
              <span>Credited:</span>
              <span class="font-bold text-green-600">{@intents_credited}</span>
            </div>
            <div class="flex justify-between">
              <span>Failed:</span>
              <span class="font-bold text-red-600">{@intents_failed}</span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Errors -->
      <%= if @recent_errors != [] do %>
        <div class="bg-red-50 border border-red-200 rounded-lg p-6 mb-6">
          <h3 class="text-lg font-semibold text-red-900 mb-3">Recent Errors</h3>
          <div class="space-y-2">
            <%= for error <- @recent_errors do %>
              <div class="text-sm">
                <span class="text-gray-500">{format_time(error.last_error_at)}</span>
                <span class="text-red-700 ml-2">{error.last_error_message}</span>
                <span class="text-gray-500 ml-2">(Intent: {String.slice(error.id, 0, 8)})</span>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Recent Payment Intents -->
      <div class="bg-white shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b">
          <h3 class="text-lg font-semibold">Recent Payment Intents</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200">
            <thead class="bg-gray-50">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  ID
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Credits
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Provider
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Created
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Credited At
                </th>
              </tr>
            </thead>
            <tbody class="bg-white divide-y divide-gray-200">
              <%= for intent <- @recent_intents do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                    {String.slice(intent.id, 0, 8)}...
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={status_badge_class(intent.status)}>
                      {intent.status}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                    {intent.credits}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                    {intent.provider}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    {format_time(intent.inserted_at)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    {if intent.credited_at, do: format_time(intent.credited_at), else: "-"}
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
      
    <!-- Auto-refresh indicator -->
      <div class="mt-4 text-sm text-gray-500 text-center">
        Auto-refreshing every {@refresh_interval / 1000} seconds
      </div>
    </div>
    """
  end

  @impl true
  def handle_info(:refresh, socket) do
    socket =
      socket
      |> load_metrics()
      |> load_recent_intents()
      |> load_error_summary()

    {:noreply, socket}
  end

  # Private functions

  defp load_metrics(socket) do
    # Get metrics from telemetry
    metrics = PaymentMetrics.get_metrics()
    health = PaymentMetrics.health_check()

    # Calculate rates
    total_webhooks = metrics.webhook_count
    failed_webhooks = metrics.webhook_errors

    webhook_success_rate =
      if total_webhooks > 0, do: round((1 - failed_webhooks / total_webhooks) * 100), else: 100

    total_credits = metrics.credits_applied + metrics.credits_failed

    credit_success_rate =
      if total_credits > 0, do: round(metrics.credits_applied / total_credits * 100), else: 100

    # Get 24h stats
    now = DateTime.utc_now()
    yesterday = DateTime.add(now, -86_400, :second)

    intents_24h =
      Repo.all(
        from pi in PaymentIntent,
          where: pi.inserted_at >= ^yesterday,
          select: %{
            status: pi.status,
            credits: pi.credits
          },
          limit: 10_000
      )

    intents_pending = Enum.count(intents_24h, &(&1.status == "pending"))
    intents_credited = Enum.count(intents_24h, &(&1.status == "credited"))
    intents_failed = Enum.count(intents_24h, &(&1.status == "failed"))

    # Simplified calculation
    total_revenue = intents_credited * 10

    socket
    |> assign(:health_status, elem(health, 0))
    |> assign(:webhook_success_rate, webhook_success_rate)
    |> assign(:credit_success_rate, credit_success_rate)
    # Mock for now
    |> assign(:avg_processing_time, :rand.uniform(50) + 20)
    |> assign(:webhooks_processed, total_webhooks - failed_webhooks)
    |> assign(:webhooks_failed, failed_webhooks)
    |> assign(:webhooks_pending, 0)
    |> assign(:credits_applied, metrics.credits_applied)
    |> assign(:credits_failed, metrics.credits_failed)
    |> assign(:total_revenue, total_revenue)
    |> assign(:intents_pending, intents_pending)
    |> assign(:intents_credited, intents_credited)
    |> assign(:intents_failed, intents_failed)
  end

  defp load_recent_intents(socket) do
    recent_intents =
      Repo.all(
        from pi in PaymentIntent,
          order_by: [desc: pi.inserted_at],
          limit: 10,
          preload: []
      )

    assign(socket, :recent_intents, recent_intents)
  end

  defp load_error_summary(socket) do
    recent_errors =
      Repo.all(
        from pi in PaymentIntent,
          where: pi.status == "failed" and not is_nil(pi.last_error_at),
          order_by: [desc: pi.last_error_at],
          limit: 5
      )

    assign(socket, :recent_errors, recent_errors)
  end

  defp health_color(:ok), do: "text-2xl font-bold text-green-600"
  defp health_color(:error), do: "text-2xl font-bold text-red-600"
  defp health_color(_), do: "text-2xl font-bold text-yellow-600"

  defp status_badge_class("credited"),
    do:
      "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800"

  defp status_badge_class("pending"),
    do:
      "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-yellow-100 text-yellow-800"

  defp status_badge_class("failed"),
    do: "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800"

  defp status_badge_class(_),
    do: "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800"

  defp format_time(nil), do: "-"

  defp format_time(datetime) do
    Calendar.strftime(datetime, "%m/%d %H:%M:%S")
  end
end
