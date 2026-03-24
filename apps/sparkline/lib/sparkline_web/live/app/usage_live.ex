# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.App.UsageLive do
  @moduledoc """
  LiveView for displaying workspace usage analytics and billing metrics.
  """
  use SparklineWeb, :live_view

  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Workspace

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:active_tab, :usage)
      |> assign(:page_title, "Usage - Sparkline")
      |> load_usage_data()

    {:ok, socket, layout: {SparklineWeb.Layouts, :app}}
  end

  defp load_usage_data(socket) do
    current_user = socket.assigns.current_user

    case get_user_workspace(current_user) do
      {:ok, workspace} ->
        case LedgerIntegration.get_usage_summary(workspace.id, limit: 50) do
          {:ok, summary} ->
            socket
            |> assign(:remaining_credits, summary.current_balance)
            |> assign(:ledger_entries, summary.recent_transactions)
            |> assign(:recent_consumption, summary.recent_consumption)
            |> assign(:recent_purchases, summary.recent_purchases)
            |> assign(:load_error, nil)

          {:error, reason} ->
            Logger.error("Failed to load usage summary: #{inspect(reason)}")

            socket
            |> assign(:remaining_credits, Decimal.new(0))
            |> assign(:ledger_entries, [])
            |> assign(:recent_consumption, Decimal.new(0))
            |> assign(:recent_purchases, Decimal.new(0))
            |> assign(:load_error, "Unable to load usage data")
        end

      {:error, reason} ->
        Logger.error("Failed to get workspace: #{inspect(reason)}")

        socket
        |> assign(:remaining_credits, Decimal.new(0))
        |> assign(:ledger_entries, [])
        |> assign(:recent_consumption, Decimal.new(0))
        |> assign(:recent_purchases, Decimal.new(0))
        |> assign(:load_error, "No workspace found")
    end
  end

  defp get_user_workspace(nil), do: {:error, :no_user}

  defp get_user_workspace(user) do
    # Get the first workspace for the user (primary workspace)
    case Workspace.list_user_workspaces(user) do
      [] ->
        {:error, :no_workspace}

      [{workspace, _role} | _] ->
        {:ok, workspace}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <h1 class="text-3xl font-bold text-gray-900">Usage Overview</h1>
      
    <!-- Error Alert -->
      <%= if @load_error do %>
        <div class="bg-yellow-50 border border-yellow-200 rounded-lg p-4">
          <div class="flex items-start">
            <svg
              xmlns="http://www.w3.org/2000/svg"
              class="w-5 h-5 text-yellow-600 mt-0.5 mr-3 flex-shrink-0"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
              />
            </svg>
            <div>
              <h3 class="text-yellow-800 font-medium">Warning</h3>
              <p class="text-yellow-700 text-sm mt-1">{@load_error}</p>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Credit Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <!-- Remaining Credits -->
        <div class="bg-gradient-to-br from-blue-50 to-blue-100 rounded-lg p-6 border border-blue-200">
          <div class="flex items-center">
            <div class="p-3 bg-blue-600 rounded-lg">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                class="w-6 h-6 text-white"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M3 10h18M7 15h1m4 0h1m-7 4h12a3 3 0 003-3V8a3 3 0 00-3-3H6a3 3 0 00-3 3v8a3 3 0 003 3z"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-blue-600">Remaining Credits</p>
              <p class="text-3xl font-bold text-gray-900">{format_credits(@remaining_credits)}</p>
              <p class="text-xs text-gray-600 mt-1">Available for analysis</p>
            </div>
          </div>
        </div>
        
    <!-- Recent Usage -->
        <div class="bg-gradient-to-br from-red-50 to-red-100 rounded-lg p-6 border border-red-200">
          <div class="flex items-center">
            <div class="p-3 bg-red-600 rounded-lg">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                class="w-6 h-6 text-white"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-red-600">Recent Usage</p>
              <p class="text-3xl font-bold text-gray-900">{format_credits(@recent_consumption)}</p>
              <p class="text-xs text-gray-600 mt-1">Credits consumed</p>
            </div>
          </div>
        </div>
        
    <!-- Recent Purchases -->
        <div class="bg-gradient-to-br from-green-50 to-green-100 rounded-lg p-6 border border-green-200">
          <div class="flex items-center">
            <div class="p-3 bg-green-600 rounded-lg">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                class="w-6 h-6 text-white"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-green-600">Recent Purchases</p>
              <p class="text-3xl font-bold text-gray-900">{format_credits(@recent_purchases)}</p>
              <p class="text-xs text-gray-600 mt-1">Credits added</p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Transaction History Card -->
      <div class="bg-white rounded-xl shadow-sm border border-gray-200 p-6">
        <h2 class="text-xl font-semibold text-gray-900 mb-6">Transaction History</h2>

        <%= if @ledger_entries == [] do %>
          <div class="bg-blue-50 border border-blue-200 rounded-lg p-4">
            <div class="flex items-center">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                class="w-5 h-5 text-blue-600 mr-3"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <p class="text-blue-800">No transactions yet. Purchase credits to get started!</p>
            </div>
          </div>
        <% else %>
          <div class="overflow-hidden rounded-lg border border-gray-200">
            <table class="min-w-full divide-y divide-gray-200">
              <thead class="bg-gray-50">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Date
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Type
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Description
                  </th>
                  <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Amount
                  </th>
                  <th class="px-6 py-3 text-right text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Balance
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white divide-y divide-gray-200">
                <%= for entry <- @ledger_entries do %>
                  <tr class="hover:bg-gray-50">
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                      {format_date(entry.inserted_at)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <%= if entry.transaction_type == "debit" do %>
                        <span class="px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800">
                          Debit
                        </span>
                      <% else %>
                        <span class="px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">
                          Credit
                        </span>
                      <% end %>
                    </td>
                    <td class="px-6 py-4 max-w-xs truncate text-sm text-gray-900">
                      {entry.description || "—"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-right font-mono">
                      <%= if entry.transaction_type == "debit" do %>
                        <span class="text-red-600 font-medium">-{format_credits(entry.amount)}</span>
                      <% else %>
                        <span class="text-green-600 font-medium">
                          +{format_credits(entry.amount)}
                        </span>
                      <% end %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-right font-mono font-semibold text-gray-900">
                      {format_credits(entry.balance_after)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Helper functions
  defp format_credits(nil), do: "0"
  defp format_credits(credits) when is_binary(credits), do: credits

  defp format_credits(%Decimal{} = credits) do
    credits
    |> Decimal.to_string()
    |> String.replace(~r/\.0+$/, "")
  end

  defp format_credits(credits) when is_number(credits) do
    credits
    |> to_string()
    |> String.replace(~r/\.0+$/, "")
  end

  defp format_date(nil), do: "—"

  defp format_date(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
  rescue
    _ -> "—"
  end
end
