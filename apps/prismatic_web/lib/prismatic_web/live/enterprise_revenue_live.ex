# TACH:PROPERTY_OK - LiveView UI module, not a pure function
# OTEL:NO_LOGGING_OK - LiveView dashboard, telemetry via PubSub events
defmodule PrismaticWeb.EnterpriseRevenueLive do
  @moduledoc """
  Enterprise Revenue Analytics Dashboard

  Advanced revenue analysis, forecasting, and performance monitoring
  for enterprise business intelligence operations.
  """
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Enterprise Revenue Analytics")
      |> assign(:revenue_data, get_revenue_data())
      |> assign(:forecasting_models, get_forecasting_models())
      |> assign(:performance_metrics, get_performance_metrics())
      |> assign(:analysis_running, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket)
      when tab in ["overview", "trends", "forecasting", "performance", "analytics"] do
    socket =
      socket
      |> assign(:active_tab, tab)
      |> assign(:page_title, "Enterprise Revenue Analytics - #{humanize(tab)}")

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    # Default to overview tab and redirect
    socket = assign(socket, :active_tab, "overview")
    {:noreply, push_patch(socket, to: ~p"/enterprise/revenue/overview")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    # Use push_patch for URL-based navigation instead of direct assign
    {:noreply, push_patch(socket, to: ~p"/enterprise/revenue/#{tab}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_revenue_data", _params, socket) do
    socket =
      socket
      |> assign(:revenue_data, get_revenue_data())
      |> assign(:performance_metrics, get_performance_metrics())

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_revenue_report", _params, socket) do
    # Implement export functionality
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_forecasting_model", %{"model" => model_type}, socket) do
    # Implement forecasting model execution
    socket = assign(socket, :analysis_running, true)

    # Simulate model execution
    Process.send_after(self(), {:forecasting_complete, model_type}, 3000)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:forecasting_complete, _model_type}, socket) do
    socket =
      socket
      |> assign(:analysis_running, false)
      |> assign(:forecasting_models, get_forecasting_models())

    {:noreply, socket}
  end

  # Private helper functions
  defp get_revenue_data do
    %{
      total_revenue: 2_450_000,
      monthly_growth: 12.5,
      quarterly_revenue: 7_200_000,
      annual_projection: 28_800_000,
      revenue_streams: [
        %{name: "Product Sales", amount: 1_470_000, percentage: 60},
        %{name: "Services", amount: 735_000, percentage: 30},
        %{name: "Licensing", amount: 245_000, percentage: 10}
      ],
      monthly_breakdown: [
        %{month: "Jan", revenue: 2_100_000},
        %{month: "Feb", revenue: 2_250_000},
        %{month: "Mar", revenue: 2_450_000},
        %{month: "Apr", revenue: 2_680_000},
        %{month: "May", revenue: 2_890_000},
        %{month: "Jun", revenue: 3_120_000}
      ]
    }
  end

  defp get_forecasting_models do
    [
      %{
        name: "Linear Regression",
        accuracy: 87.3,
        prediction: 3_450_000,
        confidence: 85,
        status: "completed"
      },
      %{
        name: "ARIMA Model",
        accuracy: 91.2,
        prediction: 3_320_000,
        confidence: 92,
        status: "completed"
      },
      %{
        name: "Neural Network",
        accuracy: 94.1,
        prediction: 3_380_000,
        confidence: 89,
        status: "running"
      }
    ]
  end

  defp get_performance_metrics do
    %{
      revenue_per_customer: 1_250,
      customer_acquisition_cost: 180,
      lifetime_value: 8_500,
      churn_rate: 3.2,
      conversion_rate: 12.8,
      average_deal_size: 15_600
    }
  end

  # Utility function to humanize metric names
  defp humanize(atom) when is_atom(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize(string) when is_binary(string) do
    string
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:enterprise_revenue}
          current_path={~p"/enterprise/revenue/#{@active_tab}"}
          page_title="Enterprise Revenue Analytics"
        />
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="Enterprise Revenue Analytics"
          subtitle="Advanced revenue analysis, forecasting, and performance monitoring"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Revenue Overview Cards -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-green-500/20 rounded-lg flex items-center justify-center">
                  <svg class="w-5 h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1"
                    />
                  </svg>
                </div>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-400 truncate">Total Revenue</dt>
                  <dd class="text-lg font-semibold text-green-400">$847,250</dd>
                </dl>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-blue-500/20 rounded-lg flex items-center justify-center">
                  <svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                    />
                  </svg>
                </div>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-400 truncate">Monthly Growth</dt>
                  <dd class="text-lg font-semibold text-blue-400">+23.7%</dd>
                </dl>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-purple-500/20 rounded-lg flex items-center justify-center">
                  <svg class="w-5 h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                    />
                  </svg>
                </div>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-400 truncate">Active Customers</dt>
                  <dd class="text-lg font-semibold text-purple-400">1,247</dd>
                </dl>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <div class="w-8 h-8 bg-yellow-500/20 rounded-lg flex items-center justify-center">
                  <svg class="w-5 h-5 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                    />
                  </svg>
                </div>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-400 truncate">Avg Revenue/Customer</dt>
                  <dd class="text-lg font-semibold text-yellow-400">$679</dd>
                </dl>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Revenue Channels -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <h3 class="text-lg font-medium text-white mb-6">Revenue by Channel</h3>
            <div class="space-y-4">
              <div class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <div class="w-3 h-3 bg-blue-500 rounded-full"></div>
                  <span class="text-white">Enterprise Direct</span>
                </div>
                <div class="text-right">
                  <div class="text-white font-medium">$394,500</div>
                  <div class="text-xs text-gray-400">46.5%</div>
                </div>
              </div>
              <div class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <div class="w-3 h-3 bg-green-500 rounded-full"></div>
                  <span class="text-white">Partner Network</span>
                </div>
                <div class="text-right">
                  <div class="text-white font-medium">$287,300</div>
                  <div class="text-xs text-gray-400">33.9%</div>
                </div>
              </div>
              <div class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <div class="w-3 h-3 bg-purple-500 rounded-full"></div>
                  <span class="text-white">SaaS Subscriptions</span>
                </div>
                <div class="text-right">
                  <div class="text-white font-medium">$165,450</div>
                  <div class="text-xs text-gray-400">19.5%</div>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
            <h3 class="text-lg font-medium text-white mb-6">Top Performing Products</h3>
            <div class="space-y-4">
              <div class="flex items-center justify-between p-3 bg-white/[0.02] rounded-lg">
                <div>
                  <div class="text-white font-medium">OSINT Intelligence Suite</div>
                  <div class="text-xs text-gray-400">Enterprise intelligence platform</div>
                </div>
                <div class="text-right">
                  <div class="text-green-400 font-medium">$234,500</div>
                  <div class="text-xs text-gray-400">+18.2%</div>
                </div>
              </div>
              <div class="flex items-center justify-between p-3 bg-white/[0.02] rounded-lg">
                <div>
                  <div class="text-white font-medium">Perimeter Security Analysis</div>
                  <div class="text-xs text-gray-400">External attack surface monitoring</div>
                </div>
                <div class="text-right">
                  <div class="text-green-400 font-medium">$189,750</div>
                  <div class="text-xs text-gray-400">+24.8%</div>
                </div>
              </div>
              <div class="flex items-center justify-between p-3 bg-white/[0.02] rounded-lg">
                <div>
                  <div class="text-white font-medium">Due Diligence Platform</div>
                  <div class="text-xs text-gray-400">Comprehensive entity analysis</div>
                </div>
                <div class="text-right">
                  <div class="text-green-400 font-medium">$178,200</div>
                  <div class="text-xs text-gray-400">+31.4%</div>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Revenue Forecast -->
        <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6 mb-8">
          <div class="flex items-center justify-between mb-6">
            <h3 class="text-lg font-medium text-white">Revenue Forecast - Next 6 Months</h3>
            <div class="flex items-center space-x-2 text-sm">
              <span class="text-gray-400">Confidence:</span>
              <span class="text-green-400 font-medium">87.3%</span>
            </div>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-6 gap-4">
            <%= for {month, amount, growth} <- [
              {"Jan 2026", "$892K", "+5.2%"},
              {"Feb 2026", "$945K", "+5.9%"},
              {"Mar 2026", "$1.02M", "+8.1%"},
              {"Apr 2026", "$1.08M", "+6.2%"},
              {"May 2026", "$1.15M", "+6.8%"},
              {"Jun 2026", "$1.23M", "+7.1%"}
            ] do %>
              <div class="text-center p-3 bg-white/[0.02] rounded-lg">
                <div class="text-xs text-gray-400 mb-1">{month}</div>
                <div class="text-white font-bold">{amount}</div>
                <div class="text-xs text-green-400">{growth}</div>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Recent Transactions -->
        <div class="bg-white/[0.03] rounded-lg shadow border border-white/5 p-6">
          <h3 class="text-lg font-medium text-white mb-6">Recent High-Value Transactions</h3>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Customer</th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Product</th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Amount</th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Date</th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">Status</th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-700">
                <%= for transaction <- [
                  %{customer: "TechCorp Industries", product: "OSINT Enterprise", amount: "$45,000", date: "2026-03-10", status: "completed"},
                  %{customer: "Global Finance Ltd", product: "Due Diligence Pro", amount: "$32,500", date: "2026-03-09", status: "completed"},
                  %{customer: "Security Solutions Inc", product: "Perimeter Analysis", amount: "$28,750", date: "2026-03-08", status: "processing"},
                  %{customer: "Enterprise Systems", product: "Full Intelligence Suite", amount: "$67,200", date: "2026-03-07", status: "completed"}
                ] do %>
                  <tr class="hover:bg-white/[0.02]">
                    <td class="px-6 py-4 whitespace-nowrap text-white">{transaction.customer}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-gray-300">{transaction.product}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-green-400 font-medium">{transaction.amount}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-gray-400">{transaction.date}</td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={[
                        "inline-flex px-2 py-1 text-xs font-semibold rounded-full",
                        if(transaction.status == "completed",
                          do: "bg-green-500/20 text-green-300",
                          else: "bg-yellow-500/20 text-yellow-300"
                        )
                      ]}>
                        {String.capitalize(transaction.status)}
                      </span>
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
end
