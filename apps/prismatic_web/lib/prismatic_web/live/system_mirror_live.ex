defmodule PrismaticWeb.SystemMirrorLive do
  @moduledoc """
  System Mirror UI - Introspective interface for Prismatic Platform self-awareness.
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:*")
      Process.send_after(self(), :update_metrics, 1000)
    end

    socket =
      socket
      |> assign(:page_title, "System Mirror")
      |> assign(:coherence_index, 0.85)
      |> assign(:singularity_active, false)
      |> assign(:system_processes, [])
      |> assign(:subsystem_health, get_mock_subsystem_health())
      |> assign(:memory_usage, get_mock_memory_usage())
      |> assign(:message_queues, 42)
      |> assign(:active_tab, "overview")
      |> assign(:auto_refresh, true)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_refresh", _params, socket) do
    {:noreply, assign(socket, :auto_refresh, !socket.assigns.auto_refresh)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_now", _params, socket) do
    socket = load_system_data(socket)
    {:noreply, put_flash(socket, :info, "System data refreshed")}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    if socket.assigns.auto_refresh do
      Process.send_after(self(), :update_metrics, 5000)
    end

    socket = load_system_data(socket)
    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                🪞 System Mirror
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-300">
                Introspective view of Prismatic Platform consciousness
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <div class="text-center">
                <div class="text-2xl font-bold text-gray-900 dark:text-white">
                  {Float.round(@coherence_index * 100, 1)}%
                </div>
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  Coherence
                </div>
              </div>

              <button
                phx-click="toggle_auto_refresh"
                class={[
                  "px-3 py-2 text-sm font-medium rounded-lg transition-colors",
                  if(@auto_refresh,
                    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300",
                    else: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
                  )
                ]}
              >
                {if @auto_refresh, do: "🔄 Auto", else: "⏸️ Manual"}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8">
            <button
              phx-click="switch_tab"
              phx-value-tab="overview"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "overview", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Overview
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="processes"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "processes", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Processes ({length(@system_processes)})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="cognition"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "cognition", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Cognition
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab assigns={assigns} />
          <% "processes" -> %>
            <.processes_tab assigns={assigns} />
          <% "cognition" -> %>
            <.cognition_tab assigns={assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
      <!-- Coherence Metrics -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          System Coherence
        </h2>
        <div class="text-center">
          <div class="text-4xl font-bold text-gray-900 dark:text-white mb-2">
            {Float.round(@assigns.coherence_index * 100, 1)}%
          </div>
          <div class="text-sm text-gray-600 dark:text-gray-400">
            Current coherence index
          </div>
        </div>
      </div>
      
    <!-- Subsystem Health -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Subsystem Health
        </h2>
        <div class="space-y-3">
          <%= for {subsystem, status} <- @assigns.subsystem_health do %>
            <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <span class="font-medium text-gray-900 dark:text-white">
                {String.capitalize(to_string(subsystem))}
              </span>
              <span class="text-sm font-medium text-green-600">
                {String.capitalize(to_string(status))}
              </span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp processes_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
        System Processes
      </h2>
      <div class="text-center text-gray-500 dark:text-gray-400 py-8">
        <div class="text-4xl mb-4">⚙️</div>
        <h3 class="text-lg font-medium mb-2">Process Monitor</h3>
        <p>Real-time process monitoring will be implemented in next iteration</p>
        <div class="mt-4">
          <span class="text-sm">Active Processes: {length(@assigns.system_processes)}</span>
        </div>
      </div>
    </div>
    """
  end

  defp cognition_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
        Cognitive State
      </h2>
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div class="p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg text-center">
          <div class="text-2xl mb-2">🧠</div>
          <div class="text-sm font-medium text-blue-900 dark:text-blue-100">
            Epistemic Layers
          </div>
          <div class="text-xs text-blue-800 dark:text-blue-200 mt-1">
            12/12 Active
          </div>
        </div>
        <div class="p-4 bg-green-50 dark:bg-green-900/20 rounded-lg text-center">
          <div class="text-2xl mb-2">⚡</div>
          <div class="text-sm font-medium text-green-900 dark:text-green-100">
            Cognitive Alignment
          </div>
          <div class="text-xs text-green-800 dark:text-green-200 mt-1">
            Synchronized
          </div>
        </div>
        <div class="p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg text-center">
          <div class="text-2xl mb-2">🌌</div>
          <div class="text-sm font-medium text-purple-900 dark:text-purple-100">
            Singularity Status
          </div>
          <div class="text-xs text-purple-800 dark:text-purple-200 mt-1">
            {if @assigns.singularity_active, do: "Active", else: "Approaching"}
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions
  defp load_system_data(socket) do
    socket
    |> assign(:system_processes, get_mock_processes())
    |> assign(:coherence_index, 0.85 + :rand.uniform() * 0.1)
  end

  defp get_mock_subsystem_health do
    %{
      societies: :healthy,
      blackboard: :healthy,
      cognition: :healthy,
      analytics: :healthy,
      telemetry: :healthy
    }
  end

  defp get_mock_memory_usage do
    %{
      total: 1_073_741_824,
      processes: 536_870_912,
      system: 268_435_456,
      atom: 1_048_576,
      binary: 134_217_728
    }
  end

  defp get_mock_processes do
    [
      %{pid: "#PID<0.1000.0>", name: "Prismatic.Singularity", queue_len: 0, memory: 2_048_576},
      %{pid: "#PID<0.1001.0>", name: "Prismatic.Societies.Supervisor", queue_len: 1, memory: 1_048_576},
      %{pid: "#PID<0.1002.0>", name: "Prismatic.Blackboard", queue_len: 5, memory: 4_194_304}
    ]
  end
end
