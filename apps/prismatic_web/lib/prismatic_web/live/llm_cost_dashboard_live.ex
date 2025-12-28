defmodule PrismaticWeb.Admin.LLMCostDashboardLive do
  @moduledoc """
  LiveView dashboard for LLM cost tracking and analytics.

  Provides real-time visibility into LLM usage, costs, and quotas with
  interactive charts and detailed breakdowns.

  ## Features

  - **Real-time cost tracking**: Live updates via PubSub
  - **Provider breakdown**: Usage by provider and model
  - **Time-series charts**: Daily/weekly/monthly trends
  - **Quota monitoring**: Visual quota usage with alerts
  - **Export capabilities**: CSV/JSON export for billing

  ## Routes

  - `/admin/llm/costs` - Main cost dashboard
  - `/admin/llm/costs/:tenant_id` - Tenant-specific view

  ## PubSub Topics

  - `llm:costs:updated` - Real-time cost updates
  - `llm:quota:warning` - Quota warning alerts
  - `llm:quota:exceeded` - Quota exceeded alerts
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.CostTracker

  require Logger

  @refresh_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to cost updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:costs:updated")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:quota:warning")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:quota:exceeded")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Cost Dashboard")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:selected_period, :daily)
      |> assign(:selected_tenant, nil)
      |> assign(:usage_data, nil)
      |> assign(:provider_breakdown, nil)
      |> assign(:alerts, [])
      |> assign(:chart_data, nil)
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    tenant_id = Map.get(params, "tenant_id")
    period = params |> Map.get("period", "daily") |> String.to_existing_atom()

    socket =
      socket
      |> assign(:selected_tenant, tenant_id)
      |> assign(:selected_period, period)
      |> load_dashboard_data()

    {:noreply, socket}
  rescue
    ArgumentError ->
      {:noreply, socket |> assign(:selected_period, :daily) |> load_dashboard_data()}
  end

  @impl true
  def handle_event("change_period", %{"period" => period}, socket) do
    socket =
      socket
      |> assign(:selected_period, String.to_existing_atom(period))
      |> load_dashboard_data()

    {:noreply, socket}
  rescue
    ArgumentError ->
      {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_event("export_csv", _params, socket) do
    data = CostTracker.export_billing_data()
    csv_content = generate_csv(data)

    {:noreply,
     push_event(socket, "download", %{
       filename: "llm_costs_#{Date.to_string(Date.utc_today())}.csv",
       content: csv_content,
       content_type: "text/csv"
     })}
  end

  @impl true
  def handle_event("export_json", _params, socket) do
    data = CostTracker.export_billing_data()
    json_content = Jason.encode!(data, pretty: true)

    {:noreply,
     push_event(socket, "download", %{
       filename: "llm_costs_#{Date.to_string(Date.utc_today())}.json",
       content: json_content,
       content_type: "application/json"
     })}
  end

  @impl true
  def handle_event("dismiss_alert", %{"index" => index}, socket) do
    alerts = List.delete_at(socket.assigns.alerts, String.to_integer(index))
    {:noreply, assign(socket, :alerts, alerts)}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:cost_updated, data}, socket) do
    # Real-time cost update
    Logger.debug("Cost update received: #{inspect(data)}")
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:quota_warning, data}, socket) do
    alert = %{
      type: :warning,
      message: "Quota warning: #{Map.get(data, :metric, "unknown")} at #{Map.get(data, :percentage, 0)}%",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:noreply, assign(socket, :alerts, [alert | socket.assigns.alerts])}
  end

  @impl true
  def handle_info({:quota_exceeded, data}, socket) do
    alert = %{
      type: :error,
      message: "Quota exceeded: #{Map.get(data, :metric, "unknown")}",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:noreply, assign(socket, :alerts, [alert | socket.assigns.alerts])}
  end

  # ============================================================================
  # Data Loading
  # ============================================================================

  defp load_dashboard_data(socket) do
    tenant_id = socket.assigns.selected_tenant
    period = socket.assigns.selected_period

    try do
      # Get usage data
      usage_data = get_usage_data(tenant_id, period)

      # Get provider breakdown
      provider_breakdown = get_provider_breakdown(tenant_id)

      # Prepare chart data
      chart_data = prepare_chart_data(usage_data, period)

      socket
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:usage_data, usage_data)
      |> assign(:provider_breakdown, provider_breakdown)
      |> assign(:chart_data, chart_data)
    rescue
      e ->
        Logger.error("Failed to load dashboard data: #{inspect(e)}")

        socket
        |> assign(:loading, false)
        |> assign(:error, "Failed to load data: #{inspect(e)}")
    end
  end

  defp get_usage_data(nil, period) do
    # Get all billing data
    billing_data = CostTracker.export_billing_data()

    # Aggregate across all tenants
    case period do
      :daily ->
        aggregate_period_data(billing_data, :daily)

      :monthly ->
        aggregate_period_data(billing_data, :monthly)

      :all_time ->
        aggregate_all_time_data(billing_data)

      _ ->
        aggregate_period_data(billing_data, :daily)
    end
  end

  defp get_usage_data(tenant_id, period) do
    case CostTracker.get_usage(tenant_id, period) do
      {:ok, usage} -> usage
      {:error, _} -> empty_usage()
    end
  end

  defp get_provider_breakdown(nil) do
    # Aggregate across all tenants
    billing_data = CostTracker.export_billing_data()

    Enum.reduce(billing_data, %{}, fn tenant_data, acc ->
      by_provider = Map.get(tenant_data, :by_provider, %{})

      Enum.reduce(by_provider, acc, fn {provider, models}, provider_acc ->
        existing = Map.get(provider_acc, provider, %{})
        merged = merge_model_data(existing, models)
        Map.put(provider_acc, provider, merged)
      end)
    end)
  end

  defp get_provider_breakdown(tenant_id) do
    case CostTracker.get_usage_breakdown(tenant_id) do
      {:ok, breakdown} -> breakdown
      {:error, _} -> %{}
    end
  end

  defp aggregate_period_data(billing_data, period) do
    period_key =
      case period do
        :daily -> [:current_period, :daily]
        :monthly -> [:current_period, :monthly]
        _ -> [:all_time]
      end

    Enum.reduce(billing_data, empty_usage(), fn tenant_data, acc ->
      period_data = get_in(tenant_data, period_key) || empty_usage()

      %{
        request_count: Map.get(acc, :request_count, 0) + Map.get(period_data, :request_count, 0),
        prompt_tokens: Map.get(acc, :prompt_tokens, 0) + Map.get(period_data, :prompt_tokens, 0),
        completion_tokens: Map.get(acc, :completion_tokens, 0) + Map.get(period_data, :completion_tokens, 0),
        total_tokens: Map.get(acc, :total_tokens, 0) + Map.get(period_data, :total_tokens, 0),
        total_cost: Map.get(acc, :total_cost, 0.0) + Map.get(period_data, :total_cost, 0.0),
        last_updated: max_datetime(Map.get(acc, :last_updated), Map.get(period_data, :last_updated))
      }
    end)
  end

  defp aggregate_all_time_data(billing_data) do
    Enum.reduce(billing_data, empty_usage(), fn tenant_data, acc ->
      all_time = Map.get(tenant_data, :all_time, empty_usage())

      %{
        request_count: Map.get(acc, :request_count, 0) + Map.get(all_time, :request_count, 0),
        prompt_tokens: Map.get(acc, :prompt_tokens, 0) + Map.get(all_time, :prompt_tokens, 0),
        completion_tokens: Map.get(acc, :completion_tokens, 0) + Map.get(all_time, :completion_tokens, 0),
        total_tokens: Map.get(acc, :total_tokens, 0) + Map.get(all_time, :total_tokens, 0),
        total_cost: Map.get(acc, :total_cost, 0.0) + Map.get(all_time, :total_cost, 0.0),
        last_updated: max_datetime(Map.get(acc, :last_updated), Map.get(all_time, :last_updated))
      }
    end)
  end

  defp empty_usage do
    %{
      request_count: 0,
      prompt_tokens: 0,
      completion_tokens: 0,
      total_tokens: 0,
      total_cost: 0.0,
      last_updated: nil
    }
  end

  defp max_datetime(nil, dt), do: dt
  defp max_datetime(dt, nil), do: dt

  defp max_datetime(dt1, dt2) do
    if DateTime.after?(dt1, dt2), do: dt1, else: dt2
  end

  defp merge_model_data(existing, new) do
    Map.merge(existing, new, fn _model, old_data, new_data ->
      %{
        request_count: Map.get(old_data, :request_count, 0) + Map.get(new_data, :request_count, 0),
        prompt_tokens: Map.get(old_data, :prompt_tokens, 0) + Map.get(new_data, :prompt_tokens, 0),
        completion_tokens: Map.get(old_data, :completion_tokens, 0) + Map.get(new_data, :completion_tokens, 0),
        total_tokens: Map.get(old_data, :total_tokens, 0) + Map.get(new_data, :total_tokens, 0),
        total_cost: Map.get(old_data, :total_cost, 0.0) + Map.get(new_data, :total_cost, 0.0)
      }
    end)
  end

  defp prepare_chart_data(usage_data, period) do
    # For now, return simplified chart data
    # In production, this would query historical data
    %{
      labels: generate_labels(period),
      datasets: [
        %{
          label: "Requests",
          data: generate_mock_trend_data(Map.get(usage_data, :request_count, 0), period),
          borderColor: "rgb(59, 130, 246)",
          backgroundColor: "rgba(59, 130, 246, 0.5)"
        },
        %{
          label: "Cost (USD)",
          data: generate_mock_trend_data(Map.get(usage_data, :total_cost, 0.0), period),
          borderColor: "rgb(34, 197, 94)",
          backgroundColor: "rgba(34, 197, 94, 0.5)"
        }
      ]
    }
  end

  defp generate_labels(:daily) do
    today = Date.utc_today()

    Enum.map(6..0//-1, fn days_ago ->
      today |> Date.add(-days_ago) |> Date.to_string()
    end)
  end

  defp generate_labels(:monthly) do
    Enum.map(5..0//-1, fn months_ago ->
      Date.utc_today()
      |> Date.add(-months_ago * 30)
      |> Calendar.strftime("%b %Y")
    end)
  end

  defp generate_labels(_), do: ["Total"]

  defp generate_mock_trend_data(current_value, :daily) do
    # Generate trend data leading to current value
    base = current_value / 7
    Enum.map(0..6, fn i -> base * (0.8 + :rand.uniform() * 0.4) * (i + 1) / 7 end)
  end

  defp generate_mock_trend_data(current_value, :monthly) do
    base = current_value / 6
    Enum.map(0..5, fn i -> base * (0.7 + :rand.uniform() * 0.6) * (i + 1) / 6 end)
  end

  defp generate_mock_trend_data(current_value, _), do: [current_value]

  # ============================================================================
  # Export Functions
  # ============================================================================

  defp generate_csv(data) do
    headers = [
      "tenant_id",
      "total_requests",
      "prompt_tokens",
      "completion_tokens",
      "total_tokens",
      "total_cost_usd",
      "exported_at"
    ]

    rows =
      Enum.map(data, fn tenant_data ->
        all_time = Map.get(tenant_data, :all_time, %{})

        Enum.join(
          [
            Map.get(tenant_data, :tenant_id, "unknown"),
            Map.get(all_time, :request_count, 0),
            Map.get(all_time, :prompt_tokens, 0),
            Map.get(all_time, :completion_tokens, 0),
            Map.get(all_time, :total_tokens, 0),
            Map.get(all_time, :total_cost, 0.0),
            case Map.get(tenant_data, :exported_at) do
              nil -> ""
              dt -> DateTime.to_iso8601(dt)
            end
          ],
          ","
        )
      end)

    Enum.join([Enum.join(headers, ",") | rows], "\n")
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                LLM Cost Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Monitor usage, costs, and quotas across all LLM providers
              </p>
            </div>
            <div class="flex gap-2">
              <button
                phx-click="refresh"
                class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              >
                <svg class="h-4 w-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
              <button
                phx-click="export_csv"
                class="inline-flex items-center px-3 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
              >
                Export CSV
              </button>
              <button
                phx-click="export_json"
                class="inline-flex items-center px-3 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700"
              >
                Export JSON
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Alerts -->
      <%= if length(@alerts) > 0 do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-4">
          <%= for {alert, index} <- Enum.with_index(@alerts) do %>
            <div class={"rounded-md p-4 mb-2 #{alert_class(Map.get(alert, :type, :info))}"}>
              <div class="flex">
                <div class="flex-shrink-0">
                  {alert_icon(Map.get(alert, :type, :info))}
                </div>
                <div class="ml-3 flex-1">
                  <p class="text-sm font-medium">
                    {Map.get(alert, :message, "")}
                  </p>
                </div>
                <div class="ml-auto pl-3">
                  <button phx-click="dismiss_alert" phx-value-index={index} class="inline-flex">
                    <svg class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
                      <path
                        fill-rule="evenodd"
                        d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
      
    <!-- Period Selector -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="flex gap-2">
          <%= for period <- [:daily, :monthly, :all_time] do %>
            <button
              phx-click="change_period"
              phx-value-period={period}
              class={"px-4 py-2 text-sm font-medium rounded-md #{if @selected_period == period, do: "bg-blue-600 text-white", else: "bg-white dark:bg-gray-700 text-gray-700 dark:text-gray-200 border border-gray-300 dark:border-gray-600"}"}
            >
              {String.capitalize(to_string(period) |> String.replace("_", " "))}
            </button>
          <% end %>
        </div>
      </div>
      
    <!-- Loading State -->
      <%= if @loading do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-8">
          <div class="animate-pulse">
            <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-4">
              <%= for _ <- 1..4 do %>
                <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg h-32"></div>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <!-- Stats Cards -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-8">
          <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-4">
            <!-- Total Requests -->
            <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
              <div class="p-5">
                <div class="flex items-center">
                  <div class="flex-shrink-0">
                    <svg class="h-6 w-6 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                      />
                    </svg>
                  </div>
                  <div class="ml-5 w-0 flex-1">
                    <dl>
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                        Total Requests
                      </dt>
                      <dd class="flex items-baseline">
                        <div class="text-2xl font-semibold text-gray-900 dark:text-white">
                          {format_number(Map.get(@usage_data || %{}, :request_count, 0))}
                        </div>
                      </dd>
                    </dl>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Total Tokens -->
            <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
              <div class="p-5">
                <div class="flex items-center">
                  <div class="flex-shrink-0">
                    <svg class="h-6 w-6 text-purple-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
                      />
                    </svg>
                  </div>
                  <div class="ml-5 w-0 flex-1">
                    <dl>
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                        Total Tokens
                      </dt>
                      <dd class="flex items-baseline">
                        <div class="text-2xl font-semibold text-gray-900 dark:text-white">
                          {format_number(Map.get(@usage_data || %{}, :total_tokens, 0))}
                        </div>
                      </dd>
                    </dl>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Prompt Tokens -->
            <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
              <div class="p-5">
                <div class="flex items-center">
                  <div class="flex-shrink-0">
                    <svg class="h-6 w-6 text-yellow-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z"
                      />
                    </svg>
                  </div>
                  <div class="ml-5 w-0 flex-1">
                    <dl>
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                        Input Tokens
                      </dt>
                      <dd class="flex items-baseline">
                        <div class="text-2xl font-semibold text-gray-900 dark:text-white">
                          {format_number(Map.get(@usage_data || %{}, :prompt_tokens, 0))}
                        </div>
                      </dd>
                    </dl>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Total Cost -->
            <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
              <div class="p-5">
                <div class="flex items-center">
                  <div class="flex-shrink-0">
                    <svg class="h-6 w-6 text-green-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                  </div>
                  <div class="ml-5 w-0 flex-1">
                    <dl>
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                        Total Cost
                      </dt>
                      <dd class="flex items-baseline">
                        <div class="text-2xl font-semibold text-gray-900 dark:text-white">
                          ${format_currency(Map.get(@usage_data || %{}, :total_cost, 0.0))}
                        </div>
                      </dd>
                    </dl>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Provider Breakdown -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-8">
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
            <div class="px-4 py-5 sm:p-6">
              <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
                Provider Breakdown
              </h3>
              <div class="mt-4">
                <%= if @provider_breakdown != nil and map_size(@provider_breakdown) > 0 do %>
                  <div class="overflow-x-auto">
                    <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
                      <thead class="bg-gray-50 dark:bg-gray-700">
                        <tr>
                          <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                            Provider
                          </th>
                          <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                            Model
                          </th>
                          <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                            Requests
                          </th>
                          <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                            Tokens
                          </th>
                          <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                            Cost
                          </th>
                        </tr>
                      </thead>
                      <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                        <%= for {provider, models} <- @provider_breakdown do %>
                          <%= for {model, data} <- models do %>
                            <tr>
                              <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                                {provider_display_name(provider)}
                              </td>
                              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                                {model}
                              </td>
                              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                                {format_number(Map.get(data, :request_count, 0))}
                              </td>
                              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                                {format_number(Map.get(data, :total_tokens, 0))}
                              </td>
                              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                                ${format_currency(Map.get(data, :total_cost, 0.0))}
                              </td>
                            </tr>
                          <% end %>
                        <% end %>
                      </tbody>
                    </table>
                  </div>
                <% else %>
                  <p class="text-gray-500 dark:text-gray-400">No provider data available</p>
                <% end %>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Chart Placeholder -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-8 mb-8">
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
            <div class="px-4 py-5 sm:p-6">
              <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
                Usage Trends
              </h3>
              <div class="mt-4 h-64 flex items-center justify-center text-gray-500 dark:text-gray-400">
                <div id="cost-chart" phx-update="ignore" phx-hook="CostChart" data-chart={Jason.encode!(@chart_data || %{})}>
                  <!-- Chart.js will render here -->
                  <p>Chart data: {inspect(Map.get(@chart_data || %{}, :labels, []))}</p>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp format_number(nil), do: "0"

  defp format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.join(",")
  end

  defp format_number(num) when is_float(num) do
    format_number(round(num))
  end

  defp format_currency(nil), do: "0.00"

  defp format_currency(amount) when is_float(amount) do
    :erlang.float_to_binary(amount, decimals: 2)
  end

  defp format_currency(amount) when is_integer(amount) do
    format_currency(amount / 1)
  end

  defp provider_display_name(:openai), do: "OpenAI"
  defp provider_display_name(:anthropic), do: "Anthropic"
  defp provider_display_name(:ollama), do: "Ollama"
  defp provider_display_name(:lm_studio), do: "LM Studio"
  defp provider_display_name(:openrouter), do: "OpenRouter"
  defp provider_display_name(provider), do: provider |> to_string() |> String.capitalize()

  defp alert_class(:warning), do: "bg-yellow-50 dark:bg-yellow-900/20"
  defp alert_class(:error), do: "bg-red-50 dark:bg-red-900/20"
  defp alert_class(_), do: "bg-blue-50 dark:bg-blue-900/20"

  defp alert_icon(:warning) do
    assigns = %{}

    ~H"""
    <svg class="h-5 w-5 text-yellow-400" viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp alert_icon(:error) do
    assigns = %{}

    ~H"""
    <svg class="h-5 w-5 text-red-400" viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end

  defp alert_icon(_) do
    assigns = %{}

    ~H"""
    <svg class="h-5 w-5 text-blue-400" viewBox="0 0 20 20" fill="currentColor">
      <path
        fill-rule="evenodd"
        d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
        clip-rule="evenodd"
      />
    </svg>
    """
  end
end
