defmodule PrismaticWeb.KernelLlmLive do
  @moduledoc """
  Kernel LLM dashboard with real data from the Prismatic LLM backends.

  Displays live LLM metrics including:
  - Backend health status and response times
  - Error rates and success metrics
  - Configuration status and availability
  - Performance trends and usage statistics

  No mock data - all metrics sourced from actual LLM backend health checks.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.KernelLayout

  alias PrismaticWeb.Kernel.LLMProvider
  alias PrismaticWeb.Security.KernelLlmValidator

  require Logger

  # 30 seconds (LLM calls are expensive)
  @update_interval 30_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Backends")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:status_filter, nil)
      |> assign(:config_filter, nil)
      |> assign(:pinging, %{})
      |> load_llm_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_llm_data(socket)}
  end

  @impl true
  def handle_info({:ping_result, backend, result}, socket) do
    # Remove pinging state
    socket = update(socket, :pinging, &Map.delete(&1, backend))

    # Show toast notification
    socket =
      case result do
        {:ok, %{response_time_ms: time, status: :healthy}} ->
          put_flash(socket, :info, "#{backend}: Ping successful (#{time}ms)")

        {:ok, %{response_time_ms: time, status: :unhealthy, error: error}} ->
          put_flash(socket, :error, "#{backend}: Ping failed - #{inspect(error)} (#{time}ms)")

        {:error, reason} ->
          put_flash(socket, :error, "#{backend}: Ping error - #{inspect(reason)}")
      end

    # Reload metrics to show updated status
    socket = load_llm_data(socket)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    status_atom =
      if status == "" do
        nil
      else
        case KernelLlmValidator.validate_status(status) do
          {:ok, atom} -> atom
          {:error, :invalid_status} -> nil
        end
      end

    socket =
      socket
      |> assign(:status_filter, status_atom)
      |> filter_backends()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_config", %{"config" => config}, socket) do
    config_atom =
      if config == "" do
        nil
      else
        case KernelLlmValidator.validate_config(config) do
          {:ok, atom} -> atom
          {:error, :invalid_config} -> nil
        end
      end

    socket =
      socket
      |> assign(:config_filter, config_atom)
      |> filter_backends()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:status_filter, nil)
      |> assign(:config_filter, nil)
      |> load_llm_data()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("ping_backend", %{"backend" => backend}, socket) do
    case KernelLlmValidator.validate_backend(backend) do
      {:ok, backend_atom} ->
        # Mark backend as pinging
        socket = update(socket, :pinging, &Map.put(&1, backend_atom, true))

        # Start async ping task
        pid = self()

        Task.start(fn ->
          result = LLMProvider.ping_backend(backend_atom)
          send(pid, {:ping_result, backend_atom, result})
        end)

        {:noreply, socket}

      {:error, :invalid_backend} ->
        # Log security violation and ignore request
        Logger.warning("SECURITY: Invalid backend ping attempted", backend: backend)
        {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.kernel_layout current_tab="llm" page_title="LLM Backends">
      <div class="space-y-6">
        <!-- Status Summary -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
              LLM Backend Status
            </h2>
            <div :if={@loading} class="flex items-center text-blue-600 dark:text-blue-400">
              <svg
                class="animate-spin -ml-1 mr-3 h-5 w-5"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle
                  class="opacity-25"
                  cx="12"
                  cy="12"
                  r="10"
                  stroke="currentColor"
                  stroke-width="4"
                >
                </circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              Loading...
            </div>
          </div>

          <div :if={@metrics} class="grid grid-cols-1 md:grid-cols-4 gap-6">
            <div class="text-center">
              <div class="text-2xl font-bold text-gray-900 dark:text-white">
                {@metrics.total_backends}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Total Backends</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                {@metrics.healthy_backends}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Healthy</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
                {@metrics.degraded_backends}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Degraded</div>
            </div>
            <div class="text-center">
              <div class="text-2xl font-bold text-red-600 dark:text-red-400">
                {@metrics.unhealthy_backends + @metrics.offline_backends}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Unhealthy/Offline</div>
            </div>
          </div>

          <div :if={@metrics} class="mt-6 grid grid-cols-1 md:grid-cols-3 gap-6">
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @metrics.average_response_time,
                  do: "#{@metrics.average_response_time}ms",
                  else: "N/A"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Avg Response Time</div>
            </div>
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {Number.Delimit.number_to_delimited(@metrics.total_requests)}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Total Requests</div>
            </div>
            <div class="text-center">
              <div class="text-lg font-semibold text-gray-900 dark:text-white">
                {if @metrics.overall_success_rate,
                  do: "#{@metrics.overall_success_rate}%",
                  else: "N/A"}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">Success Rate</div>
            </div>
          </div>
        </div>
        
    <!-- Filters -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex flex-col sm:flex-row gap-4">
            <div class="sm:w-48">
              <label
                for="status-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Status Filter
              </label>
              <select
                id="status-filter"
                name="status"
                class="block w-full pl-3 pr-10 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                phx-change="filter_status"
              >
                <option value="">All Status</option>
                <option value="healthy" selected={@status_filter == :healthy}>Healthy</option>
                <option value="degraded" selected={@status_filter == :degraded}>Degraded</option>
                <option value="unhealthy" selected={@status_filter == :unhealthy}>Unhealthy</option>
                <option value="offline" selected={@status_filter == :offline}>Offline</option>
              </select>
            </div>
            <div class="sm:w-48">
              <label
                for="config-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1"
              >
                Config Filter
              </label>
              <select
                id="config-filter"
                name="config"
                class="block w-full pl-3 pr-10 py-2 border border-gray-300 rounded-md leading-5 bg-white dark:bg-gray-700 dark:border-gray-600 focus:outline-none focus:ring-1 focus:ring-blue-500 focus:border-blue-500 text-sm"
                phx-change="filter_config"
              >
                <option value="">All Configs</option>
                <option value="configured" selected={@config_filter == :configured}>
                  Configured
                </option>
                <option value="missing" selected={@config_filter == :missing}>Missing</option>
                <option value="invalid" selected={@config_filter == :invalid}>Invalid</option>
              </select>
            </div>
            <div class="flex items-end">
              <button
                type="button"
                phx-click="clear_filters"
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                Clear Filters
              </button>
            </div>
          </div>
        </div>
        
    <!-- Backends Table -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              LLM Backends
              <span
                :if={@filtered_backends}
                class="text-sm font-normal text-gray-500 dark:text-gray-400"
              >
                ({length(@filtered_backends)} backends)
              </span>
            </h3>
          </div>

          <div :if={@filtered_backends && length(@filtered_backends) > 0} class="overflow-hidden">
            <div class="overflow-x-auto">
              <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-700">
                  <tr>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Backend
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Status
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Config
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Response Time
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Success Rate
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Requests
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Last Error
                    </th>
                    <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                      Actions
                    </th>
                  </tr>
                </thead>
                <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                  <tr
                    :for={backend <- @filtered_backends}
                    class="hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="flex items-center">
                        <div>
                          <.link
                            navigate={"/kernel/llm/#{backend.name}"}
                            class="text-sm font-medium text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                          >
                            {backend.display_name}
                          </.link>
                          <div class="text-sm text-gray-500 dark:text-gray-400">
                            {backend.name}
                          </div>
                        </div>
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.kernel_status_badge status={backend.status} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.config_badge config={backend.config_status} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {if backend.response_time_ms, do: "#{backend.response_time_ms}ms", else: "N/A"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {if backend.success_rate, do: "#{backend.success_rate}%", else: "N/A"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {Number.Delimit.number_to_delimited(backend.requests_total)}
                      <div :if={backend.error_count > 0} class="text-xs text-red-500">
                        {backend.error_count} errors
                      </div>
                    </td>
                    <td class="px-6 py-4 text-sm text-gray-500 dark:text-gray-400 max-w-xs">
                      <div :if={backend.last_error} class="truncate" title={backend.last_error}>
                        {backend.last_error}
                      </div>
                      <div :if={!backend.last_error} class="text-green-600 dark:text-green-400">
                        No errors
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                      <button
                        phx-click="ping_backend"
                        phx-value-backend={backend.name}
                        disabled={Map.get(@pinging, backend.name, false)}
                        class={"inline-flex items-center px-3 py-1.5 border border-transparent text-xs font-medium rounded #{if Map.get(@pinging, backend.name, false), do: "bg-gray-300 text-gray-500 cursor-not-allowed", else: "text-blue-600 bg-blue-50 hover:bg-blue-100 dark:bg-blue-900 dark:text-blue-300 dark:hover:bg-blue-800"}"}
                        title="Ping backend"
                      >
                        <span :if={Map.get(@pinging, backend.name, false)} class="mr-2">
                          <svg
                            class="animate-spin h-3 w-3"
                            xmlns="http://www.w3.org/2000/svg"
                            fill="none"
                            viewBox="0 0 24 24"
                          >
                            <circle
                              class="opacity-25"
                              cx="12"
                              cy="12"
                              r="10"
                              stroke="currentColor"
                              stroke-width="4"
                            >
                            </circle>
                            <path
                              class="opacity-75"
                              fill="currentColor"
                              d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                            >
                            </path>
                          </svg>
                        </span>
                        {if Map.get(@pinging, backend.name, false), do: "Pinging...", else: "Ping"}
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
          
    <!-- Empty State -->
          <div :if={!@filtered_backends || length(@filtered_backends) == 0} class="text-center py-12">
            <.icon name="cpu-chip" class="w-16 h-16 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
              No LLM Backends Found
            </h3>
            <p class="text-gray-600 dark:text-gray-400 mb-4">
              <%= if @status_filter || @config_filter do %>
                No backends match your current filters.
              <% else %>
                No LLM backends are currently configured in the system.
              <% end %>
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Configure LLM backends in your application settings to see data here.
            </p>
          </div>
        </div>
      </div>
    </.kernel_layout>
    """
  end

  # Private functions

  defp load_llm_data(socket) do
    case LLMProvider.get_llm_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:filtered_backends, metrics.backends)
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, error} ->
        socket
        |> assign(:metrics, nil)
        |> assign(:filtered_backends, [])
        |> assign(:loading, false)
        |> assign(:error, error)
    end
  end

  defp filter_backends(socket) do
    if socket.assigns.metrics do
      backends =
        socket.assigns.metrics.backends
        |> filter_by_status(socket.assigns.status_filter)
        |> filter_by_config(socket.assigns.config_filter)

      assign(socket, :filtered_backends, backends)
    else
      socket
    end
  end

  defp filter_by_status(backends, nil), do: backends

  defp filter_by_status(backends, status) do
    Enum.filter(backends, &(&1.status == status))
  end

  defp filter_by_config(backends, nil), do: backends

  defp filter_by_config(backends, config) do
    Enum.filter(backends, &(&1.config_status == config))
  end

  defp kernel_status_badge(assigns) do
    {color_class, text, icon} =
      case assigns.status do
        :healthy ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Healthy", "check-circle"}

        :degraded ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Degraded", "exclamation-triangle"}

        :unhealthy ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Unhealthy", "x-circle"}

        :offline ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Offline", "minus-circle"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown", "question-mark-circle"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)
    assigns = assign(assigns, :icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      <.icon name={@icon} class="w-3 h-3 mr-1" />
      {@text}
    </span>
    """
  end

  defp config_badge(assigns) do
    {color_class, text, icon} =
      case assigns.config do
        :configured ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Configured", "check-circle"}

        :missing ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Missing", "exclamation-triangle"}

        :invalid ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Invalid", "x-circle"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300", "Unknown", "question-mark-circle"}
      end

    assigns = assign(assigns, :color_class, color_class)
    assigns = assign(assigns, :text, text)
    assigns = assign(assigns, :icon, icon)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@color_class}"}>
      <.icon name={@icon} class="w-3 h-3 mr-1" />
      {@text}
    </span>
    """
  end
end
