defmodule PrismaticWeb.AbResultsLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  # Note: PrismaticClaude.Storage called dynamically via apply/3
  # to avoid compile-time dependency warnings (cross-app compilation order)

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to live updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelium:runs")
    end

    {:ok,
     socket
     |> assign(:runs, load_runs())
     |> assign(:filter, "all")
     |> assign(:page_title, "A/B Results")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, assign(socket, :runs, load_runs())}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_json", _params, socket) do
    runs = socket.assigns.runs
    json = Jason.encode!(runs, pretty: true)

    # Push download event to client
    {:noreply,
     push_event(socket, "download", %{
       filename: "ab_results_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
       content: json,
       mime_type: "application/json"
     })}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter", %{"filter" => filter_type}, socket) do
    {:noreply, assign(socket, :filter, filter_type)}
  end

  @impl true
  def handle_info({:run_completed, run_data}, socket) do
    # Live update when new run completes
    runs = Enum.take([run_data | socket.assigns.runs], 100)
    {:noreply, assign(socket, :runs, runs)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <div class="flex justify-between items-center mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          A/B Test Results
        </h1>

        <div class="flex gap-3">
          <button
            phx-click="refresh"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            <svg class="w-4 h-4 inline mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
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
            phx-click="export_json"
            class="text-white bg-green-700 hover:bg-green-800 focus:ring-4 focus:ring-green-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-green-600 dark:hover:bg-green-700 dark:focus:ring-green-800"
          >
            <svg class="w-4 h-4 inline mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            Export JSON
          </button>
        </div>
      </div>
      
    <!-- Filter tabs -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <ul class="flex flex-wrap -mb-px text-sm font-medium text-center">
          <li class="mr-2">
            <button
              phx-click="filter"
              phx-value-filter="all"
              class={"inline-block p-4 border-b-2 rounded-t-lg #{if @filter == "all", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
            >
              All Runs
            </button>
          </li>
          <li class="mr-2">
            <button
              phx-click="filter"
              phx-value-filter="completed"
              class={"inline-block p-4 border-b-2 rounded-t-lg #{if @filter == "completed", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
            >
              Completed
            </button>
          </li>
          <li class="mr-2">
            <button
              phx-click="filter"
              phx-value-filter="running"
              class={"inline-block p-4 border-b-2 rounded-t-lg #{if @filter == "running", do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500", else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"}"}
            >
              Running
            </button>
          </li>
        </ul>
      </div>
      
    <!-- Results table -->
      <div class="relative overflow-x-auto shadow-md sm:rounded-lg">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th scope="col" class="px-6 py-3">Run ID</th>
              <th scope="col" class="px-6 py-3">Cohort</th>
              <th scope="col" class="px-6 py-3">Latency (ms)</th>
              <th scope="col" class="px-6 py-3">Primary Metric</th>
              <th scope="col" class="px-6 py-3">Status</th>
              <th scope="col" class="px-6 py-3">Sparkline</th>
              <th scope="col" class="px-6 py-3">Actions</th>
            </tr>
          </thead>
          <tbody>
            <%= if Enum.empty?(filter_runs(@runs, @filter)) do %>
              <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                <td colspan="7" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                  No results found. Launch an A/B test to see results here.
                </td>
              </tr>
            <% else %>
              <%= for run <- filter_runs(@runs, @filter) do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    {String.slice(run.run_id, 0..7)}
                  </td>
                  <td class="px-6 py-4">
                    <span class="bg-blue-100 text-blue-800 text-xs font-medium mr-2 px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300">
                      {run.cohort}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    {format_number(run.latency_ms)}
                  </td>
                  <td class="px-6 py-4">
                    <div class="flex items-center">
                      {format_metric(run.primary_metric)}
                      <%= if run.delta do %>
                        <span class={"ml-2 text-xs #{if run.delta > 0, do: "text-green-600 dark:text-green-400", else: "text-red-600 dark:text-red-400"}"}>
                          {if run.delta > 0, do: "↑", else: "↓"} {abs(run.delta)}%
                        </span>
                      <% end %>
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    {render_status_badge(run.status)}
                  </td>
                  <td class="px-6 py-4">
                    <div
                      phx-hook="Sparkline"
                      id={"sparkline-#{run.run_id}"}
                      data-values={Jason.encode!(run.metrics_history || [])}
                      class="w-24 h-8"
                    >
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    <button
                      phx-click="open_replay"
                      phx-value-run-id={run.run_id}
                      class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                    >
                      Replay
                    </button>
                  </td>
                </tr>
              <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
      
    <!-- Summary stats -->
      <div class="mt-6 grid grid-cols-1 md:grid-cols-4 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Total Runs</div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white">
            {length(@runs)}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Avg Latency</div>
          <div class="text-2xl font-bold text-gray-900 dark:text-white">
            {avg_latency(@runs)} ms
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Completed</div>
          <div class="text-2xl font-bold text-green-600 dark:text-green-400">
            {count_by_status(@runs, "completed")}
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Running</div>
          <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
            {count_by_status(@runs, "running")}
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helpers

  defp load_runs do
    storage_root = System.get_env("PRISMATIC_TMP", "./tmp/prismatic")
    mendel_root = Path.join(storage_root, "mendel")

    case File.ls(mendel_root) do
      {:ok, run_dirs} ->
        run_dirs
        |> Enum.map(fn run_id ->
          load_run_data(mendel_root, run_id)
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(& &1.timestamp, :desc)
        |> Enum.take(100)

      {:error, _} ->
        []
    end
  end

  defp load_run_data(_mendel_root, run_id) do
    # run_dir would be: Path.join(mendel_root, run_id) - reserved for future use

    with {:ok, eval_data} <- safe_storage_read("mendel/#{run_id}", "eval.json"),
         {:ok, eval} <- Jason.decode(eval_data) do
      %{
        run_id: run_id,
        cohort: eval["cohort"] || "A",
        latency_ms: eval["latency_ms"] || 0,
        primary_metric: eval["primary_metric"] || 0.0,
        delta: eval["delta"],
        status: eval["status"] || "completed",
        timestamp: eval["timestamp"] || DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
        metrics_history: eval["metrics_history"] || []
      }
    else
      _ -> nil
    end
  end

  defp filter_runs(runs, "all"), do: runs
  defp filter_runs(runs, filter), do: Enum.filter(runs, &(&1.status == filter))

  defp format_number(num) when is_number(num), do: :erlang.float_to_binary(num * 1.0, decimals: 2)
  defp format_number(_), do: "N/A"

  defp format_metric(metric) when is_number(metric), do: :erlang.float_to_binary(metric * 1.0, decimals: 4)

  defp format_metric(_), do: "N/A"

  defp render_status_badge("completed") do
    assigns = %{}

    ~H"""
    <span class="bg-green-100 text-green-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-green-900 dark:text-green-300">
      Completed
    </span>
    """
  end

  defp render_status_badge("running") do
    assigns = %{}

    ~H"""
    <span class="bg-yellow-100 text-yellow-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-yellow-900 dark:text-yellow-300">
      Running
    </span>
    """
  end

  defp render_status_badge("failed") do
    assigns = %{}

    ~H"""
    <span class="bg-red-100 text-red-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-red-900 dark:text-red-300">
      Failed
    </span>
    """
  end

  defp render_status_badge(_) do
    assigns = %{}

    ~H"""
    <span class="bg-gray-100 text-gray-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-gray-700 dark:text-gray-300">
      Unknown
    </span>
    """
  end

  defp avg_latency([]), do: 0

  defp avg_latency(runs) do
    sum = Enum.reduce(runs, 0, fn run, acc -> acc + (run.latency_ms || 0) end)
    avg = sum / length(runs)
    :erlang.float_to_binary(avg, decimals: 2)
  end

  defp count_by_status(runs, status) do
    Enum.count(runs, &(&1.status == status))
  end

  # Safe PrismaticClaude Calls - Cross-App Defensive Pattern

  defp safe_storage_read(path, key) do
    if Code.ensure_loaded?(PrismaticClaude.Storage) do
      apply(PrismaticClaude.Storage, :read, [path, key])
    else
      {:error, :module_not_available}
    end
  end
end
