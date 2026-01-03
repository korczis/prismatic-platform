defmodule SparklineWeb.App.UsageLive do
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
      <h1 class="text-3xl font-bold">Usage Overview</h1>

      <!-- Error Alert -->
      <%= if @load_error do %>
        <div class="alert alert-warning">
          <svg xmlns="http://www.w3.org/2000/svg" class="stroke-current shrink-0 h-6 w-6" fill="none" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
          </svg>
          <span><%= @load_error %></span>
        </div>
      <% end %>

      <!-- Credits Card -->
      <div class="card bg-base-200 shadow-lg">
        <div class="card-body">
          <h2 class="card-title text-2xl mb-4">Credit Balance</h2>

          <div class="stats stats-vertical lg:stats-horizontal bg-base-100">
            <div class="stat">
              <div class="stat-figure text-primary">
                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" class="inline-block w-8 h-8 stroke-current">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M3 10h18M7 15h1m4 0h1m-7 4h12a3 3 0 003-3V8a3 3 0 00-3-3H6a3 3 0 00-3 3v8a3 3 0 003 3z"></path>
                </svg>
              </div>
              <div class="stat-title">Remaining Credits</div>
              <div class="stat-value text-primary"><%= format_credits(@remaining_credits) %></div>
              <div class="stat-desc">Available for analysis</div>
            </div>

            <div class="stat">
              <div class="stat-figure text-secondary">
                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" class="inline-block w-8 h-8 stroke-current">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"></path>
                </svg>
              </div>
              <div class="stat-title">Recent Usage</div>
              <div class="stat-value text-secondary"><%= format_credits(@recent_consumption) %></div>
              <div class="stat-desc">Credits consumed</div>
            </div>

            <div class="stat">
              <div class="stat-figure text-accent">
                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" class="inline-block w-8 h-8 stroke-current">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
                </svg>
              </div>
              <div class="stat-title">Recent Purchases</div>
              <div class="stat-value text-accent"><%= format_credits(@recent_purchases) %></div>
              <div class="stat-desc">Credits added</div>
            </div>
          </div>
        </div>
      </div>

      <!-- Credit Ledger -->
      <div class="card bg-base-200 shadow-lg">
        <div class="card-body">
          <h2 class="card-title mb-4">Transaction History</h2>

          <%= if @ledger_entries == [] do %>
            <div class="alert">
              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" class="stroke-info shrink-0 w-6 h-6">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
              </svg>
              <span>No transactions yet. Purchase credits to get started!</span>
            </div>
          <% else %>
            <div class="overflow-x-auto">
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Type</th>
                    <th>Description</th>
                    <th class="text-right">Amount</th>
                    <th class="text-right">Balance</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for entry <- @ledger_entries do %>
                    <tr>
                      <td><%= format_date(entry.inserted_at) %></td>
                      <td>
                        <%= if entry.transaction_type == "debit" do %>
                          <span class="badge badge-error badge-sm">Debit</span>
                        <% else %>
                          <span class="badge badge-success badge-sm">Credit</span>
                        <% end %>
                      </td>
                      <td class="max-w-xs truncate"><%= entry.description || "—" %></td>
                      <td class="text-right font-mono">
                        <%= if entry.transaction_type == "debit" do %>
                          <span class="text-error">-<%= format_credits(entry.amount) %></span>
                        <% else %>
                          <span class="text-success">+<%= format_credits(entry.amount) %></span>
                        <% end %>
                      </td>
                      <td class="text-right font-mono font-semibold">
                        <%= format_credits(entry.balance_after) %>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
        </div>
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