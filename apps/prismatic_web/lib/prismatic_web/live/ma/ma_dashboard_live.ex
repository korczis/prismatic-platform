defmodule PrismaticWeb.MA.MADashboardLive do
  @moduledoc """
  M&A Deal Pipeline Dashboard - Main overview of all deals.

  Provides comprehensive deal management interface with:
  - Real-time deal pipeline visualization
  - Deal filtering and sorting
  - Quick actions and navigation
  - Performance metrics and statistics
  """
  use PrismaticWeb, :live_view

  alias PrismaticPresales.MA.Deal
  alias PrismaticPresales.MA.ValuationEngine
  alias PrismaticPresales.MA.RiskEngine

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ma:deals")
    end

    deals = list_active_deals()
    dashboard_metrics = calculate_dashboard_metrics(deals)

    socket =
      assign(socket,
        deals: deals,
        dashboard_metrics: dashboard_metrics,
        filters: %{status: :all, deal_type: :all, risk_level: :all},
        sort_by: :progress,
        sort_direction: :desc,
        page_title: "M&A Command Center"
      )

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_deals", %{"filter" => filter_params}, socket) do
    filters = %{
      status: parse_filter_atom(filter_params["status"]),
      deal_type: parse_filter_atom(filter_params["deal_type"]),
      risk_level: parse_filter_atom(filter_params["risk_level"])
    }

    filtered_deals = apply_filters(socket.assigns.deals, filters)
    {:noreply, assign(socket, deals: filtered_deals, filters: filters)}
  end

  @impl true
  def handle_event("sort_deals", %{"sort_by" => sort_by}, socket) do
    current_direction = socket.assigns.sort_direction
    new_direction = if socket.assigns.sort_by == sort_by and current_direction == :asc, do: :desc, else: :asc

    sorted_deals = sort_deals(socket.assigns.deals, String.to_existing_atom(sort_by), new_direction)

    {:noreply, assign(socket, deals: sorted_deals, sort_by: String.to_existing_atom(sort_by), sort_direction: new_direction)}
  end

  @impl true
  def handle_event("create_deal", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/ma/deals/new")}
  end

  @impl true
  def handle_event("view_deal", %{"deal_id" => deal_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/ma/deals/#{deal_id}")}
  end

  @impl true
  def handle_info({:deal_updated, deal}, socket) do
    updated_deals =
      Enum.map(socket.assigns.deals, fn d ->
        if d.deal_id == deal.deal_id, do: deal, else: d
      end)

    {:noreply, assign(socket, deals: updated_deals)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header with Stats -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <div class="flex justify-between items-center mb-6">
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">M&A Command Center</h1>
                <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                  Strategic Mergers & Acquisitions Intelligence Platform
                </p>
              </div>
              <button
                phx-click="create_deal"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
              >
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 4v16m8-8H4"
                  />
                </svg>
                New Deal
              </button>
            </div>

            <!-- Dashboard Metrics -->
            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
              <.metric_card
                title="Active Deals"
                value={@dashboard_metrics.active_deals}
                icon="briefcase"
                color="blue"
              />
              <.metric_card
                title="Total Deal Value"
                value={"$#{format_millions(@dashboard_metrics.total_deal_value)}M"}
                icon="currency-dollar"
                color="green"
              />
              <.metric_card
                title="Avg Days to Close"
                value={@dashboard_metrics.avg_days_to_close}
                icon="clock"
                color="yellow"
              />
              <.metric_card
                title="Success Rate"
                value={"#{@dashboard_metrics.success_rate}%"}
                icon="check-circle"
                color="green"
              />
            </div>
          </div>
        </div>
      </div>

      <!-- Filters and Deal List -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Filters Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow mb-6">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white">Deal Pipeline</h2>
          </div>
          <div class="px-6 py-4">
            <form phx-change="filter_deals" class="grid grid-cols-1 md:grid-cols-3 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Status
                </label>
                <select
                  name="filter[status]"
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                >
                  <option value="all">All Statuses</option>
                  <option value="screening">Screening</option>
                  <option value="preliminary">Preliminary DD</option>
                  <option value="comprehensive">Comprehensive DD</option>
                  <option value="closing">Closing</option>
                  <option value="integration">Integration</option>
                  <option value="completed">Completed</option>
                </select>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Deal Type
                </label>
                <select
                  name="filter[deal_type]"
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                >
                  <option value="all">All Types</option>
                  <option value="acquisition">Acquisition</option>
                  <option value="merger">Merger</option>
                  <option value="joint_venture">Joint Venture</option>
                  <option value="divestiture">Divestiture</option>
                </select>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Risk Level
                </label>
                <select
                  name="filter[risk_level]"
                  class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                >
                  <option value="all">All Risk Levels</option>
                  <option value="low">Low Risk</option>
                  <option value="medium">Medium Risk</option>
                  <option value="high">High Risk</option>
                  <option value="very_high">Very High Risk</option>
                </select>
              </div>
            </form>
          </div>
        </div>

        <!-- Deal Table -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                    phx-click="sort_deals"
                    phx-value-sort_by="code_name"
                  >
                    Deal
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                    phx-click="sort_deals"
                    phx-value-sort_by="target_company"
                  >
                    Target
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                    phx-click="sort_deals"
                    phx-value-sort_by="deal_value"
                  >
                    Value
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Status
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider"
                  >
                    Risk Level
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                    phx-click="sort_deals"
                    phx-value-sort_by="progress"
                  >
                    Progress
                  </th>
                  <th scope="col" class="relative px-6 py-3">
                    <span class="sr-only">Actions</span>
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                <%= for deal <- @deals do %>
                  <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors duration-200">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div>
                        <div class="text-sm font-medium text-gray-900 dark:text-white">
                          <%= deal.code_name %>
                        </div>
                        <div class="text-sm text-gray-500 dark:text-gray-400">
                          <%= deal.deal_type %>
                        </div>
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm text-gray-900 dark:text-white">
                        <%= deal.target_company %>
                      </div>
                      <div class="text-sm text-gray-500 dark:text-gray-400">
                        <%= deal.industry %>
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      $<%= format_millions(deal.deal_value) %>M
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.ma_status_badge status={deal.status} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.risk_badge risk_level={deal.risk_level} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.progress_bar percentage={deal.progress_percentage} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <button
                        phx-click="view_deal"
                        phx-value-deal_id={deal.deal_id}
                        class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300"
                      >
                        View
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component: Metric Card
  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "blue"

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400"><%= @title %></p>
          <p class="text-2xl font-bold text-gray-900 dark:text-white"><%= @value %></p>
        </div>
        <div class={"h-12 w-12 rounded-lg flex items-center justify-center #{metric_icon_color(@color)}"}>
          <%= render_metric_icon(@icon) %>
        </div>
      </div>
    </div>
    """
  end

  defp metric_icon_color("blue"), do: "bg-blue-100 dark:bg-blue-900"
  defp metric_icon_color("green"), do: "bg-green-100 dark:bg-green-900"
  defp metric_icon_color("yellow"), do: "bg-yellow-100 dark:bg-yellow-900"
  defp metric_icon_color(_), do: "bg-gray-100 dark:bg-gray-700"

  defp render_metric_icon("briefcase") do
    assigns = %{}

    ~H"""
    <svg class="h-6 w-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M21 13.255A23.931 23.931 0 0112 15c-3.183 0-6.22-.62-9-1.745M16 6V4a2 2 0 00-2-2h-4a2 2 0 00-2 2v2m4 6h.01M5 20h14a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
      />
    </svg>
    """
  end

  defp render_metric_icon("currency-dollar") do
    assigns = %{}

    ~H"""
    <svg class="h-6 w-6 text-green-600 dark:text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
    </svg>
    """
  end

  defp render_metric_icon("clock") do
    assigns = %{}

    ~H"""
    <svg class="h-6 w-6 text-yellow-600 dark:text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
    </svg>
    """
  end

  defp render_metric_icon("check-circle") do
    assigns = %{}

    ~H"""
    <svg class="h-6 w-6 text-green-600 dark:text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
    </svg>
    """
  end

  defp render_metric_icon(_), do: ""

  # Component: M&A Status Badge (renamed to avoid conflict with imported status_badge)
  attr :status, :atom, required: true

  defp ma_status_badge(assigns) do
    {color, text} = status_display(assigns.status)
    assigns = assign(assigns, color: color, text: text)

    ~H"""
    <span class={"inline-flex px-2 py-1 text-xs font-semibold rounded-full #{@color}"}>
      <%= @text %>
    </span>
    """
  end

  defp status_display(:screening), do: {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", "Screening"}
  defp status_display(:preliminary), do: {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200", "Preliminary DD"}
  defp status_display(:comprehensive), do: {"bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-200", "Comprehensive DD"}
  defp status_display(:closing), do: {"bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200", "Closing"}
  defp status_display(:integration), do: {"bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200", "Integration"}
  defp status_display(:completed), do: {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", "Completed"}
  defp status_display(_), do: {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200", "Unknown"}

  # Component: Risk Badge
  attr :risk_level, :atom, required: true

  defp risk_badge(assigns) do
    {color, text} = risk_display(assigns.risk_level)
    assigns = assign(assigns, color: color, text: text)

    ~H"""
    <span class={"inline-flex px-2 py-1 text-xs font-semibold rounded-full #{@color}"}>
      <%= @text %>
    </span>
    """
  end

  defp risk_display(:low), do: {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", "Low"}
  defp risk_display(:medium), do: {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", "Medium"}
  defp risk_display(:high), do: {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200", "High"}
  defp risk_display(:very_high), do: {"bg-red-200 text-red-900 dark:bg-red-900 dark:text-red-100", "Very High"}
  defp risk_display(_), do: {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200", "Unknown"}

  # Component: Progress Bar
  attr :percentage, :integer, required: true

  defp progress_bar(assigns) do
    ~H"""
    <div class="flex items-center">
      <div class="w-24 bg-gray-200 rounded-full h-2 dark:bg-gray-700 mr-2">
        <div
          class="bg-indigo-600 h-2 rounded-full"
          style={"width: #{@percentage}%"}
        >
        </div>
      </div>
      <span class="text-xs text-gray-600 dark:text-gray-400"><%= @percentage %>%</span>
    </div>
    """
  end

  # Data functions (mock implementation - replace with real DB queries)

  defp list_active_deals do
    [
      %{
        deal_id: "MA-001",
        code_name: "Project Alpha",
        target_company: "TechCorp Inc.",
        deal_value: Decimal.new("150000000"),
        status: :preliminary,
        risk_level: :medium,
        progress_percentage: 35,
        deal_type: :acquisition,
        industry: "Technology",
        geography: "North America"
      },
      %{
        deal_id: "MA-002",
        code_name: "Project Bravo",
        target_company: "DataSys Ltd",
        deal_value: Decimal.new("85000000"),
        status: :comprehensive,
        risk_level: :low,
        progress_percentage: 65,
        deal_type: :merger,
        industry: "Software",
        geography: "Europe"
      },
      %{
        deal_id: "MA-003",
        code_name: "Project Charlie",
        target_company: "CloudNet Solutions",
        deal_value: Decimal.new("220000000"),
        status: :screening,
        risk_level: :high,
        progress_percentage: 15,
        deal_type: :acquisition,
        industry: "Cloud Services",
        geography: "Asia Pacific"
      }
    ]
  end

  defp calculate_dashboard_metrics(deals) do
    active_count = length(deals)
    total_value = Enum.reduce(deals, Decimal.new(0), fn deal, acc -> Decimal.add(acc, deal.deal_value) end)

    %{
      active_deals: active_count,
      total_deal_value: total_value,
      avg_days_to_close: 142,
      success_rate: 87
    }
  end

  defp apply_filters(deals, filters) do
    deals
    |> filter_by_status(filters.status)
    |> filter_by_deal_type(filters.deal_type)
    |> filter_by_risk_level(filters.risk_level)
  end

  defp filter_by_status(deals, :all), do: deals
  defp filter_by_status(deals, status), do: Enum.filter(deals, &(&1.status == status))

  defp filter_by_deal_type(deals, :all), do: deals
  defp filter_by_deal_type(deals, deal_type), do: Enum.filter(deals, &(&1.deal_type == deal_type))

  defp filter_by_risk_level(deals, :all), do: deals
  defp filter_by_risk_level(deals, risk_level), do: Enum.filter(deals, &(&1.risk_level == risk_level))

  defp sort_deals(deals, :code_name, direction), do: Enum.sort_by(deals, &(&1.code_name), direction)
  defp sort_deals(deals, :target_company, direction), do: Enum.sort_by(deals, &(&1.target_company), direction)
  defp sort_deals(deals, :deal_value, direction), do: Enum.sort_by(deals, &Decimal.to_float(&1.deal_value), direction)
  defp sort_deals(deals, :progress, direction), do: Enum.sort_by(deals, &(&1.progress_percentage), direction)
  defp sort_deals(deals, _field, _direction), do: deals

  defp parse_filter_atom("all"), do: :all
  defp parse_filter_atom(value) when is_binary(value), do: String.to_existing_atom(value)
  defp parse_filter_atom(_), do: :all

  defp format_millions(decimal) when is_struct(decimal, Decimal) do
    value = Decimal.to_float(decimal) / 1_000_000
    :erlang.float_to_binary(value, decimals: 1)
  end

  defp format_millions(_), do: "0.0"
end
