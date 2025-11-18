defmodule PrismaticWeb.Adrs.RunLive do
  @moduledoc """
  LiveView for ADR (Architecture Decision Record) execution.

  Provides a form to select and run ADRs through the Plan → Execute → Verify pipeline,
  with real-time progress updates and artifact downloads.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.AsyncResult
  alias Prismatic.ADR.Orchestrator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "ADR Runner")
      |> assign(:adrs, [])
      |> assign(:selected_adr, nil)
      |> assign(:params, "")
      |> assign(:current_run, nil)
      |> assign(:run_status, :idle)
      |> assign(:plan_result, %AsyncResult{})
      |> assign(:execute_result, %AsyncResult{})
      |> assign(:verify_result, %AsyncResult{})
      |> assign(:recent_runs, [])
      |> load_adrs()
      |> load_recent_runs()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_adr", %{"adr_id" => adr_id}, socket) do
    {:noreply, assign(socket, :selected_adr, adr_id)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :params, params)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_adr", _params, socket) do
    if socket.assigns.selected_adr do
      # Extract assigns before async to avoid copying entire socket
      selected_adr = socket.assigns.selected_adr
      params_raw = socket.assigns.params

      socket =
        socket
        |> assign(:run_status, :planning)
        |> assign(:plan_result, AsyncResult.loading())
        |> assign(:execute_result, %AsyncResult{})
        |> assign(:verify_result, %AsyncResult{})
        |> start_async(:plan_adr, fn ->
          params = parse_params(params_raw)
          Orchestrator.plan(selected_adr, params)
        end)

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "Please select an ADR to run")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_artifact", %{"path" => path}, socket) do
    # Security check - ensure path is within allowed directory
    if safe_artifact_path?(path) do
      case File.read(path) do
        {:ok, content} ->
          {:noreply,
           push_event(socket, "download_artifact", %{
             filename: Path.basename(path),
             content: content,
             content_type: "application/json"
           })}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Failed to read artifact: #{inspect(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "Invalid artifact path")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_runs", _params, socket) do
    {:noreply, load_recent_runs(socket)}
  end

  @impl true
  # Note: Orchestrator.plan/2 always returns {:ok, plan}, never {:error, _}
  @spec handle_async(term(), term(), term(), term(), term()) :: term()
  def handle_async(:plan_adr, {:ok, {:ok, plan}}, socket) do
    socket =
      socket
      |> assign(:plan_result, AsyncResult.ok(plan))
      |> assign(:run_status, :executing)
      |> assign(:execute_result, AsyncResult.loading())
      |> start_async(:execute_plan, fn ->
        Orchestrator.execute(plan)
      end)

    {:noreply, socket}
  end

  # Handle async task crashes (process exit)
  @spec handle_async(term(), term(), term(), term()) :: term()
  def handle_async(:plan_adr, {:exit, reason}, socket) do
    socket =
      socket
      |> assign(:plan_result, AsyncResult.failed(socket.assigns.plan_result, reason))
      |> assign(:run_status, :failed)
      |> put_flash(:error, "Planning crashed: #{inspect(reason)}")

    {:noreply, socket}
  end

  @spec handle_async(term(), term(), term(), term(), term()) :: term()
  def handle_async(:execute_plan, {:ok, {:ok, run_id}}, socket) do
    socket =
      socket
      |> assign(:execute_result, AsyncResult.ok(run_id))
      |> assign(:current_run, run_id)
      |> assign(:run_status, :verifying)
      |> assign(:verify_result, AsyncResult.loading())
      |> start_async(:verify_run, fn ->
        # Poll for completion
        poll_run_completion(run_id)
      end)

    # Start polling for logs
    if connected?(socket) do
      Process.send_after(self(), {:poll_logs, run_id}, 1000)
    end

    {:noreply, socket}
  end

  # Handle async task crashes (process exit)
  @spec handle_async(term(), term(), term(), term()) :: term()
  def handle_async(:execute_plan, {:exit, reason}, socket) do
    socket =
      socket
      |> assign(:execute_result, AsyncResult.failed(socket.assigns.execute_result, reason))
      |> assign(:run_status, :failed)
      |> put_flash(:error, "Execution crashed: #{inspect(reason)}")

    {:noreply, socket}
  end

  @spec handle_async(term(), term(), term(), term(), term()) :: term()
  def handle_async(:verify_run, {:ok, {:ok, artifacts}}, socket) do
    socket =
      socket
      |> assign(:verify_result, AsyncResult.ok(artifacts))
      |> assign(:run_status, :completed)
      |> put_flash(:info, "ADR execution completed successfully!")
      |> load_recent_runs()

    {:noreply, socket}
  end

  # Handle async task crashes (process exit)
  @spec handle_async(term(), term(), term(), term()) :: term()
  def handle_async(:verify_run, {:exit, reason}, socket) do
    socket =
      socket
      |> assign(:verify_result, AsyncResult.failed(socket.assigns.verify_result, reason))
      |> assign(:run_status, :failed)
      |> put_flash(:error, "Verification crashed: #{inspect(reason)}")
      |> load_recent_runs()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:poll_logs, run_id}, socket) do
    if socket.assigns.current_run == run_id && socket.assigns.run_status in [:executing, :verifying] do
      # Update logs
      case Orchestrator.get_run(run_id) do
        {:ok, run} ->
          socket = assign(socket, :current_run_data, run)
          Process.send_after(self(), {:poll_logs, run_id}, 1000)
          {:noreply, socket}

        _ ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  # Private functions

  defp load_adrs(socket) do
    case Orchestrator.list_adrs() do
      {:ok, adrs} -> assign(socket, :adrs, adrs)
      {:error, _} -> assign(socket, :adrs, [])
    end
  end

  defp load_recent_runs(socket) do
    runs = Orchestrator.list_runs(10)
    assign(socket, :recent_runs, runs)
  end

  defp parse_params(""), do: %{}

  defp parse_params(params) do
    # Try to parse as JSON first
    case Jason.decode(params) do
      {:ok, map} when is_map(map) ->
        map

      _ ->
        # Fall back to key=value parsing
        params
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(fn line ->
          case String.split(line, "=", parts: 2) do
            [key, value] -> {String.trim(key), String.trim(value)}
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Map.new()
    end
  end

  defp poll_run_completion(run_id) do
    case Orchestrator.get_run(run_id) do
      {:ok, %{status: :completed} = _run} ->
        Orchestrator.verify(run_id)

      {:ok, %{status: :failed} = run} ->
        {:error, {:run_failed, run.error}}

      {:ok, _run} ->
        # Still running
        Process.sleep(1000)
        poll_run_completion(run_id)

      error ->
        error
    end
  end

  defp safe_artifact_path?(path) do
    # Ensure path is within the allowed artifact directory
    base_path = Path.join([Application.app_dir(:prismatic), "priv", "tmp", "adr_artifacts"])
    expanded = Path.expand(path)
    String.starts_with?(expanded, Path.expand(base_path))
  end

  defp format_timestamp(nil), do: "N/A"
  defp format_timestamp(dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")

  defp format_duration(nil, nil), do: "N/A"
  defp format_duration(_started_at, nil), do: "Running..."

  defp format_duration(started_at, finished_at) do
    seconds = DateTime.diff(finished_at, started_at)

    if seconds < 60 do
      "#{seconds}s"
    else
      "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
    end
  end

  defp status_color(:completed), do: "green"
  defp status_color(:failed), do: "red"
  defp status_color(:executing), do: "yellow"
  defp status_color(:planning), do: "blue"
  defp status_color(:verifying), do: "purple"
  defp status_color(_), do: "gray"

  defp status_icon(:completed), do: "hero-check-circle"
  defp status_icon(:failed), do: "hero-x-circle"
  defp status_icon(:executing), do: "hero-arrow-path"
  defp status_icon(:planning), do: "hero-document-text"
  defp status_icon(:verifying), do: "hero-magnifying-glass"
  defp status_icon(_), do: "hero-clock"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-900 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-xl font-semibold text-gray-800 dark:text-gray-200">
            ADR Runner
          </h2>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Execute Architecture Decision Records through the Plan → Execute → Verify pipeline
          </p>
        </div>
        
    <!-- ADR Selection Form -->
        <div class="p-6">
          <div class="space-y-6">
            <!-- ADR Selector -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Select ADR
              </label>
              <select
                phx-change="select_adr"
                name="adr_id"
                class="w-full px-3 py-2 bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500"
                disabled={@run_status != :idle}
              >
                <option value="">-- Select an ADR --</option>
                <option :for={adr <- @adrs} value={adr.id} selected={@selected_adr == adr.id}>
                  {adr.title}
                </option>
              </select>
            </div>
            
    <!-- Parameters Input -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Parameters (Optional)
              </label>
              <textarea
                phx-change="update_params"
                name="params"
                rows="4"
                placeholder="Enter parameters as JSON or key=value pairs (one per line)"
                class="w-full px-3 py-2 bg-white dark:bg-gray-800 border border-gray-300 dark:border-gray-600 rounded-lg focus:ring-2 focus:ring-blue-500"
                disabled={@run_status != :idle}
              ><%= @params %></textarea>
            </div>
            
    <!-- Run Button -->
            <div>
              <button
                phx-click="run_adr"
                disabled={!@selected_adr || @run_status != :idle}
                class={"px-4 py-2 text-white rounded-lg font-medium #{if @selected_adr && @run_status == :idle, do: "bg-blue-600 hover:bg-blue-700", else: "bg-gray-400 cursor-not-allowed"}"}
              >
                <span class="flex items-center space-x-2">
                  <.icon name="hero-play" class="w-4 h-4" />
                  <span>Run ADR</span>
                </span>
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Progress Pipeline -->
      <div :if={@run_status != :idle} class="bg-white dark:bg-gray-900 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-800 dark:text-gray-200 mb-4">
          Execution Progress
        </h3>

        <div class="flex items-center justify-between">
          <!-- Plan Step -->
          <div class="flex-1">
            <div class="flex flex-col items-center">
              <div class={"w-10 h-10 rounded-full flex items-center justify-center #{step_color(@plan_result, @run_status, :planning)}"}>
                <.icon name={step_icon(@plan_result)} class="w-6 h-6 text-white" />
              </div>
              <span class="mt-2 text-sm font-medium">Plan</span>
            </div>
          </div>

          <div class="flex-1 relative">
            <div class="absolute top-5 left-0 right-0 h-0.5 bg-gray-300 dark:bg-gray-600"></div>
          </div>
          
    <!-- Execute Step -->
          <div class="flex-1">
            <div class="flex flex-col items-center">
              <div class={"w-10 h-10 rounded-full flex items-center justify-center #{step_color(@execute_result, @run_status, :executing)}"}>
                <.icon name={step_icon(@execute_result)} class="w-6 h-6 text-white" />
              </div>
              <span class="mt-2 text-sm font-medium">Execute</span>
            </div>
          </div>

          <div class="flex-1 relative">
            <div class="absolute top-5 left-0 right-0 h-0.5 bg-gray-300 dark:bg-gray-600"></div>
          </div>
          
    <!-- Verify Step -->
          <div class="flex-1">
            <div class="flex flex-col items-center">
              <div class={"w-10 h-10 rounded-full flex items-center justify-center #{step_color(@verify_result, @run_status, :verifying)}"}>
                <.icon name={step_icon(@verify_result)} class="w-6 h-6 text-white" />
              </div>
              <span class="mt-2 text-sm font-medium">Verify</span>
            </div>
          </div>
        </div>
        
    <!-- Logs -->
        <div :if={@current_run && assigns[:current_run_data]} class="mt-6">
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Execution Logs
          </h4>
          <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-4 max-h-48 overflow-y-auto">
            <pre class="text-xs font-mono text-gray-700 dark:text-gray-300"><%= Enum.join(@current_run_data.logs, "\n") %></pre>
          </div>
        </div>
        
    <!-- Artifacts -->
        <div :if={@run_status == :completed && @verify_result.ok?} class="mt-6">
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Artifacts
          </h4>
          <div class="bg-green-50 dark:bg-green-900 rounded-lg p-4">
            <div class="flex items-center justify-between">
              <span class="text-sm text-green-700 dark:text-green-300">
                Execution completed successfully
              </span>
              <button
                :if={@verify_result.result["artifact_path"]}
                phx-click="view_artifact"
                phx-value-path={@verify_result.result["artifact_path"]}
                class="px-3 py-1 text-sm bg-green-600 text-white rounded hover:bg-green-700"
              >
                Download Artifact
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Runs -->
      <div class="bg-white dark:bg-gray-900 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <h3 class="text-lg font-medium text-gray-800 dark:text-gray-200">
              Recent Runs
            </h3>
            <button
              phx-click="refresh_runs"
              class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-400"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          </div>
        </div>

        <div class="overflow-x-auto">
          <table class="w-full">
            <thead class="bg-gray-50 dark:bg-gray-800">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  ADR
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Started
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Executor
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <tr :for={run <- @recent_runs} class="hover:bg-gray-50 dark:hover:bg-gray-800">
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {run.adr_id}
                </td>
                <td class="px-6 py-4 whitespace-nowrap">
                  <span class={"inline-flex items-center px-2 py-1 text-xs font-medium rounded-full bg-#{status_color(run.status)}-100 text-#{status_color(run.status)}-800"}>
                    <.icon name={status_icon(run.status)} class="w-3 h-3 mr-1" />
                    {run.status}
                  </span>
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {format_timestamp(run.started_at)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {format_duration(run.started_at, run.finished_at)}
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-gray-100">
                  {run.executor || "pending"}
                </td>
              </tr>
            </tbody>
          </table>

          <div :if={@recent_runs == []} class="text-center py-8 text-gray-500 dark:text-gray-400">
            No runs yet
          </div>
        </div>
      </div>
    </div>

    <script>
      // Download artifact handler
      window.addEventListener("phx:download_artifact", (e) => {
        const { filename, content, content_type } = e.detail;
        const blob = new Blob([content], { type: content_type });
        const url = window.URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.style.display = "none";
        a.href = url;
        a.download = filename;
        document.body.appendChild(a);
        a.click();
        window.URL.revokeObjectURL(url);
        document.body.removeChild(a);
      });
    </script>
    """
  end

  # Helper functions for the template
  defp step_color(%AsyncResult{loading: true}, _status, _step), do: "bg-blue-500 animate-pulse"
  defp step_color(%AsyncResult{ok?: true}, _status, _step), do: "bg-green-500"
  defp step_color(%AsyncResult{failed: reason}, _status, _step) when reason != nil, do: "bg-red-500"

  defp step_color(_, status, step) do
    cond do
      status == step -> "bg-blue-500 animate-pulse"
      step_completed?(status, step) -> "bg-green-500"
      true -> "bg-gray-300"
    end
  end

  defp step_icon(%AsyncResult{loading: true}), do: "hero-arrow-path"
  defp step_icon(%AsyncResult{ok?: true}), do: "hero-check"
  defp step_icon(%AsyncResult{failed: reason}) when reason != nil, do: "hero-x-mark"
  defp step_icon(_), do: "hero-minus"

  defp step_completed?(status, step) do
    status_order = [:planning, :executing, :verifying, :completed]
    step_index = Enum.find_index(status_order, &(&1 == step))
    status_index = Enum.find_index(status_order, &(&1 == status))

    status_index && step_index && status_index > step_index
  end
end
