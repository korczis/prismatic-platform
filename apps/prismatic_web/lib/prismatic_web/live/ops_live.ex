defmodule PrismaticWeb.OpsLive do
  @moduledoc """
  OPS Panel - Operational command center for MR-first automation.

  Displays:
  - Intel snapshot: coverage, # NMND_IMPLEMENTATION_REQUIRED: debt, CI latency
  - Playbook runs: history with status and artifacts
  - Pending MRs: draft MRs ready for review
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.Ops.PlaybookRunRow
  alias PrismaticWeb.Components.Ops.StatsCard

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Refresh data every 30 seconds
      Process.send_after(self(), :refresh_data, 30_000)
    end

    socket =
      socket
      |> assign(:page_title, "OPS Panel")
      |> assign(:loading, true)
      |> load_ops_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, 30_000)
    {:noreply, load_ops_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, load_ops_data(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/[0.03] shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-white">
                OPS Panel
              </h1>
              <p class="mt-1 text-sm text-gray-400">
                MR-first operational automation
              </p>
            </div>

            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-white/10 rounded-md shadow-sm text-sm font-medium text-gray-200 bg-white/[0.03] hover:bg-white/5"
            >
              <svg class="h-5 w-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                />
              </svg>
              Refresh
            </button>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Intel Snapshot -->
        <section class="mb-8">
          <h2 class="text-xl font-semibold text-white mb-4">
            Intel Snapshot
          </h2>

          <div :if={@loading} class="text-center py-12">
            <div class="inline-block animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
            <p class="mt-4 text-gray-400">Loading metrics...</p>
          </div>

          <div :if={!@loading} class="grid grid-cols-1 gap-6 lg:grid-cols-2 lg:grid-cols-4">
            <StatsCard.stats_card
              title="Test Coverage"
              value={@metrics["coverage"]["current"]}
              trend={@metrics["coverage"]["trend_7d"]}
              status={@metrics["coverage"]["status"]}
              unit="%"
            />

            <StatsCard.stats_card
              title="# NMND_IMPLEMENTATION_REQUIRED: Debt"
              value={@metrics["todo_debt"]["current"]}
              trend={@metrics["todo_debt"]["trend_7d"]}
              status={@metrics["todo_debt"]["status"]}
            />

            <StatsCard.stats_card
              title="CI p95"
              value={@metrics["ci_p95_ms"]["current"]}
              trend={@metrics["ci_p95_ms"]["trend_7d"]}
              status={@metrics["ci_p95_ms"]["status"]}
              unit="ms"
            />

            <StatsCard.stats_card
              title="Warnings"
              value={@metrics["warnings"]["current"]}
              trend={@metrics["warnings"]["trend_7d"]}
              status={@metrics["warnings"]["status"]}
            />
          </div>
        </section>
        
    <!-- Playbook Runs -->
        <section class="mb-8">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-white">
              Recent Playbook Runs
            </h2>
            <span class="text-sm text-gray-400">
              Last 10 runs
            </span>
          </div>

          <div class="bg-white/[0.03] shadow rounded-lg overflow-hidden">
            <table class="min-w-full divide-y divide-white/5">
              <thead class="bg-white/[0.03]">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Playbook
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Status
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Duration
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Started
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Details
                  </th>
                  <th class="px-6 py-3 text-right text-xs font-medium text-gray-400 uppercase tracking-wider">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white/[0.03] divide-y divide-white/5">
                <PlaybookRunRow.playbook_run_row :for={run <- @playbook_runs} run={run} />

                <tr :if={Enum.empty?(@playbook_runs)}>
                  <td colspan="6" class="px-6 py-12 text-center text-gray-400">
                    No playbook runs yet
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>
        
    <!-- Pending MRs -->
        <section>
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-white">
              Pending Merge Requests
            </h2>
            <span class="text-sm text-gray-400">
              {@pending_mrs |> length()} draft MRs
            </span>
          </div>

          <div class="bg-white/[0.03] shadow rounded-lg divide-y divide-white/5">
            <div :for={mr <- @pending_mrs} class="p-6 hover:bg-white/5">
              <div class="flex items-center justify-between">
                <div class="flex-1">
                  <h3 class="text-lg font-medium text-white">
                    {mr["title"]}
                  </h3>
                  <div class="mt-2 flex items-center space-x-4 text-sm text-gray-400">
                    <span class="inline-flex items-center">
                      <svg class="mr-1.5 h-4 w-4" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4z"
                          clip-rule="evenodd"
                        />
                      </svg>
                      {mr["stats"]["files_changed"]} files
                    </span>
                    <span class="text-green-600">+{mr["stats"]["additions"]}</span>
                    <span class="text-red-600">-{mr["stats"]["deletions"]}</span>
                    <span>{format_time(mr["created_at"])}</span>
                  </div>
                </div>

                <div class="ml-4 flex-shrink-0">
                  <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-gray-100 text-gray-200 bg-white/5 text-gray-200">
                    {mr["status"]}
                  </span>
                </div>
              </div>
            </div>

            <div
              :if={Enum.empty?(@pending_mrs)}
              class="p-12 text-center text-gray-400"
            >
              No pending MRs
            </div>
          </div>
        </section>
        
    <!-- Run Locally Panel -->
        <div class="mt-8 bg-blue-50 bg-blue-500/10 border border-blue-200 border-blue-700 rounded-lg p-6">
          <h3 class="text-lg font-medium text-blue-900 text-blue-300 mb-2">
            Run Playbooks Locally
          </h3>
          <p class="text-sm text-blue-700 text-blue-300 mb-4">
            Execute playbooks safely with dry-run mode:
          </p>
          <div class="bg-white/[0.03] rounded p-4 font-mono text-sm space-y-2">
            <div class="text-gray-200">
              <code>mix ops.run lint_sweep --dry-run</code>
            </div>
            <div class="text-gray-200">
              <code>mix ops.run doc_sync --dry-run</code>
            </div>
            <div class="text-gray-200">
              <code>mix ops.mr package</code>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp load_ops_data(socket) do
    adapter = get_adapter()

    with {:ok, metrics} <- adapter.get_metrics(),
         {:ok, runs} <- adapter.get_playbook_runs(limit: 10),
         {:ok, mrs} <- adapter.get_pending_mrs(limit: 20) do
      socket
      |> assign(:loading, false)
      |> assign(:metrics, metrics)
      |> assign(:playbook_runs, runs)
      |> assign(:pending_mrs, mrs)
    else
      {:error, reason} ->
        Logger.error("[OpsLive] Failed to load data: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> assign(:metrics, default_metrics())
        |> assign(:playbook_runs, [])
        |> assign(:pending_mrs, [])
        |> put_flash(:error, "Failed to load OPS data")
    end
  end

  defp get_adapter do
    Application.get_env(:prismatic, :ops_adapter, Prismatic.Ops.API.Mock)
  end

  defp default_metrics do
    %{
      "coverage" => %{"current" => 0.0, "trend_7d" => 0.0, "status" => "unknown"},
      "todo_debt" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"},
      "ci_p95_ms" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"},
      "warnings" => %{"current" => 0, "trend_7d" => 0, "status" => "unknown"}
    }
  end

  defp format_time(iso_string) when is_binary(iso_string) do
    case DateTime.from_iso8601(iso_string) do
      {:ok, dt, _} ->
        now = DateTime.truncate(DateTime.utc_now(), :second)
        diff_seconds = DateTime.diff(now, dt)

        cond do
          diff_seconds < 60 -> "just now"
          diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
          diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
          true -> "#{div(diff_seconds, 86_400)}d ago"
        end

      _ ->
        iso_string
    end
  end

  defp format_time(_), do: "-"
end
