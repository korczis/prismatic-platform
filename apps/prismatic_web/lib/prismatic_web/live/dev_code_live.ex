defmodule PrismaticWeb.DevCodeLive do
  @moduledoc """
  DevCodeLive - Distributed code generation workspace.

  Features:
  - Cluster-aware distributed worker execution
  - RuntimeAdapter integration for unified LLM access
  - Real-time Blackboard frame storage and display
  - Flowbite UI with tabbed interface
  - Multi-node development support with IEx observer
  - **Mycelium network discovery** for worker coordination (NEW)

  Architecture:
  - Uses **Mycelium network** for worker discovery and coordination
  - Integrates with RuntimeAdapter for session-based LLM calls
  - Stores results in Blackboard ETS frames with PubSub broadcast
  - Supports libcluster gossip-based auto-discovery
  - Emits mycelium signals for worker status coordination

  Usage:
    # Start multiple nodes
    iex --sname node1 -S mix phx.server  # Terminal 1
    iex --sname node2 -S mix phx.server  # Terminal 2

    # Access at http://localhost:4000/dev/code
    # Workers automatically discovered via Mycelium network
  """
  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.LLM.RuntimeAdapter
  alias Prismatic.Mycelium.Signals

  require Logger

  # Session management topics (from RuntimeAdapter pattern)
  @worker_topic "dev_code:workers"
  @blackboard_topic "dev_code:blackboard"
  @mycelium_topic "mycelium:devcode"

  # Worker discovery capabilities for Mycelium
  @worker_capabilities [:code_execution, :devcode, :llm_worker]

  @impl true
  def mount(_params, _session, socket) do
    session_id = generate_session_id()

    # Emit telemetry (from BlackboardLive pattern)
    :telemetry.execute(
      [:prismatic_web, :dev_code, :mount],
      %{timestamp: System.system_time()},
      %{user_id: get_in(socket.assigns, [:current_user, :id]), source: "dev_code_live"}
    )

    if connected?(socket) do
      # Subscribe to worker updates (cluster-wide)
      PubSub.subscribe(Prismatic.PubSub, @worker_topic)

      # Subscribe to session-specific updates (RuntimeAdapter pattern)
      RuntimeAdapter.subscribe_session(session_id)

      # Subscribe to blackboard frames
      PubSub.subscribe(Prismatic.PubSub, @blackboard_topic)
      PubSub.subscribe(Prismatic.PubSub, "blackboard:frames")

      # Subscribe to mycelium worker signals (NEW - Mycelium integration)
      PubSub.subscribe(Prismatic.PubSub, @mycelium_topic)

      # Timer for metrics refresh (from BlackboardLive)
      :timer.send_interval(5_000, self(), :update_cluster_stats)
      # Worker discovery via Mycelium network (reduced interval - mycelium-aware)
      :timer.send_interval(10_000, self(), :refresh_workers)

      # Emit mycelium signal announcing DevCode workspace presence
      emit_workspace_signal(:workspace_online, %{session_id: session_id, node: node()})
    end

    socket =
      socket
      |> assign(:page_title, "DevCode Workspace")
      |> assign(:session_id, session_id)
      |> assign(:active_tab, "workspace")
      |> assign(:loading, true)
      |> assign(:workers, %{})
      |> assign(:active_tasks, [])
      |> assign(:completed_tasks, [])
      |> assign(:recent_frames, [])
      |> assign(:frame_count, 0)
      |> assign(:cluster_stats, default_cluster_stats())
      |> assign(:prompt_form, default_prompt_form())
      |> assign(:provider, :ollama)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-4">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center gap-3">
                <svg class="w-8 h-8 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                  >
                  </path>
                </svg>
                DevCode Workspace
              </h1>
              <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                Distributed code generation with RuntimeAdapter
              </p>
            </div>
            
    <!-- Cluster Status + Local LLM Indicator -->
            <div class="flex items-center gap-4">
              <!-- Local LLM Status - Transparent indicator -->
              <%= if @provider in [:ollama, :lm_studio] do %>
                <div class="inline-flex items-center space-x-1.5 px-2.5 py-1 bg-green-100 dark:bg-green-900/50 text-green-800 dark:text-green-200 rounded-full text-xs font-medium border border-green-200 dark:border-green-700">
                  <div class="w-1.5 h-1.5 bg-green-500 rounded-full animate-pulse"></div>
                  <span>Local LLM</span>
                  <span class="text-green-600 dark:text-green-400">
                    ({provider_display_name(@provider)})
                  </span>
                  <span class="text-green-700 dark:text-green-300 font-semibold">$0</span>
                </div>
              <% else %>
                <div class="inline-flex items-center space-x-1.5 px-2.5 py-1 bg-blue-100 dark:bg-blue-900/50 text-blue-800 dark:text-blue-200 rounded-full text-xs font-medium border border-blue-200 dark:border-blue-700">
                  <div class="w-1.5 h-1.5 bg-blue-500 rounded-full"></div>
                  <span>Cloud</span>
                  <span class="text-blue-600 dark:text-blue-400">
                    ({provider_display_name(@provider)})
                  </span>
                </div>
              <% end %>

              <div class="text-sm">
                <span class="text-gray-500 dark:text-gray-400">Node:</span>
                <span class="font-mono text-blue-600 dark:text-blue-400">{node()}</span>
              </div>
              <div class="flex items-center gap-2">
                <div class="w-2 h-2 rounded-full bg-green-500"></div>
                <span class="text-sm text-gray-600 dark:text-gray-400">
                  {@cluster_stats.total_workers} workers
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="-mb-px flex space-x-8">
            <%= for tab <- ["workspace", "workers", "blackboard", "history"] do %>
              <button
                phx-click="switch_tab"
                phx-value-tab={tab}
                class={[
                  "py-3 px-1 border-b-2 font-medium text-sm transition-colors",
                  if(@active_tab == tab,
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"
                  )
                ]}
              >
                {String.capitalize(tab)}
              </button>
            <% end %>
          </nav>
        </div>
      </div>
      
    <!-- Content Area -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <%= case @active_tab do %>
          <% "workspace" -> %>
            {render_workspace(assigns)}
          <% "workers" -> %>
            {render_workers(assigns)}
          <% "blackboard" -> %>
            {render_blackboard(assigns)}
          <% "history" -> %>
            {render_history(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Content Renderers

  defp render_workspace(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Prompt Input -->
      <div class="lg:col-span-2">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4 flex items-center gap-2">
            <svg class="w-5 h-5 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15.232 5.232l3.536 3.536m-2.036-5.036a2.5 2.5 0 113.536 3.536L6.5 21.036H3v-3.572L16.732 3.732z"
              >
              </path>
            </svg>
            Code Generation Prompt
          </h3>

          <form phx-submit="submit_task">
            <!-- Provider Selection -->
            <div class="mb-4">
              <label for="provider" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                LLM Provider
              </label>
              <select
                name="provider"
                value={@provider}
                phx-change="change_provider"
                class="block w-full rounded-lg border border-gray-300 dark:border-gray-600 px-3 py-2 text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent dark:bg-gray-700 dark:text-white"
              >
                <option value="ollama">Ollama (Local)</option>
                <option value="openai">OpenAI</option>
                <option value="anthropic">Anthropic</option>
              </select>
            </div>
            
    <!-- Prompt Input -->
            <div class="mb-4">
              <label for="prompt" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Code Generation Prompt
              </label>
              <textarea
                name="prompt"
                rows="8"
                value={@prompt_form.prompt}
                placeholder="Describe the code you want to generate...&#10;Example: Write an Elixir function to calculate fibonacci numbers with memoization"
                class="block w-full rounded-lg border border-gray-300 dark:border-gray-600 px-3 py-2 text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent dark:bg-gray-700 dark:text-white"
                required
              ></textarea>
            </div>
            
    <!-- Priority & Target Worker -->
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 mb-6">
              <div>
                <label for="priority" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Priority
                </label>
                <select
                  name="priority"
                  value={@prompt_form.priority}
                  class="block w-full rounded-lg border border-gray-300 dark:border-gray-600 px-3 py-2 text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent dark:bg-gray-700 dark:text-white"
                >
                  <option value="low">Low</option>
                  <option value="normal" selected>Normal</option>
                  <option value="high">High</option>
                </select>
              </div>

              <div>
                <label for="target_worker" class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Target Worker
                </label>
                <select
                  name="target_worker"
                  value={@prompt_form.target_worker}
                  class="block w-full rounded-lg border border-gray-300 dark:border-gray-600 px-3 py-2 text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent dark:bg-gray-700 dark:text-white"
                >
                  <option value="">Auto-assign</option>
                  <%= for {worker_id, _worker} <- @workers do %>
                    <option value={worker_id}>{worker_id}</option>
                  <% end %>
                </select>
              </div>
            </div>
            
    <!-- Submit Button -->
            <button
              type="submit"
              disabled={@submitting_task || String.trim(@prompt_form.prompt || "") == ""}
              class="w-full flex justify-center items-center px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 disabled:bg-gray-400 disabled:cursor-not-allowed rounded-lg transition-colors"
            >
              <%= if @submitting_task do %>
                <svg
                  class="animate-spin -ml-1 mr-3 h-4 w-4 text-white"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                >
                  <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                  <path
                    class="opacity-75"
                    fill="currentColor"
                    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                  >
                  </path>
                </svg>
                Submitting...
              <% else %>
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4v16m8-8H4"></path>
                </svg>
                Generate Code
              <% end %>
            </button>
          </form>
        </div>
      </div>
      
    <!-- Quick Stats & Active Tasks -->
      <div class="space-y-6">
        <!-- Quick Stats -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Cluster Stats</h3>
          <div class="space-y-4">
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Total Workers:</span>
              <span class="font-medium text-gray-900 dark:text-white">{@cluster_stats.total_workers}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Active Workers:</span>
              <span class="font-medium text-green-600">{@cluster_stats.active_workers}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Pending Tasks:</span>
              <span class="font-medium text-yellow-600">{@cluster_stats.pending_tasks}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Completed Today:</span>
              <span class="font-medium text-blue-600">{@cluster_stats.completed_today}</span>
            </div>
          </div>
        </div>
        
    <!-- Active Tasks -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Active Tasks</h3>
          <%= if length(@active_tasks) == 0 do %>
            <p class="text-sm text-gray-500 dark:text-gray-400 italic">No active tasks</p>
          <% else %>
            <div class="space-y-3">
              <%= for task <- @active_tasks do %>
                <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-3">
                  <div class="flex justify-between items-start mb-2">
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {task.id}
                    </span>
                    <span class={[
                      "px-2 py-1 text-xs rounded-full",
                      case task.status do
                        :pending -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
                        :executing -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
                        :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                        :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                      end
                    ]}>
                      {task.status}
                    </span>
                  </div>
                  <p class="text-xs text-gray-600 dark:text-gray-400 truncate">
                    {task.prompt}
                  </p>
                  <div class="flex justify-between items-center mt-2">
                    <span class="text-xs text-gray-500">Worker: {task.worker_id}</span>
                    <button
                      phx-click="cancel_task"
                      phx-value-task_id={task.id}
                      class="text-xs text-red-600 hover:text-red-800"
                    >
                      Cancel
                    </button>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_workers(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
      <%= for {worker_id, worker} <- @workers do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex justify-between items-start mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{worker_id}</h3>
            <span class={[
              "px-2 py-1 text-xs rounded-full",
              case worker.status do
                :idle -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
                :busy -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
                :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
              end
            ]}>
              {worker.status}
            </span>
          </div>

          <div class="space-y-2 text-sm">
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Node:</span>
              <span class="font-mono text-gray-900 dark:text-white">{worker.node}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-gray-600 dark:text-gray-400">Started:</span>
              <span class="text-gray-900 dark:text-white">{format_time(worker.started_at)}</span>
            </div>
            <%= if worker.current_task do %>
              <div class="mt-3 p-2 bg-gray-50 dark:bg-gray-700 rounded">
                <span class="text-xs font-medium text-gray-700 dark:text-gray-300">Current Task:</span>
                <p class="text-xs text-gray-600 dark:text-gray-400 truncate">{worker.current_task}</p>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>

      <%= if map_size(@workers) == 0 do %>
        <div class="col-span-full text-center py-12">
          <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
            >
            </path>
          </svg>
          <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No Workers Found</h3>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Start additional nodes to see distributed workers here.
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_blackboard(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
      <!-- Recent Frames -->
      <div class="lg:col-span-3">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Recent DevCode Frames</h3>

          <%= if length(@recent_frames) == 0 do %>
            <p class="text-sm text-gray-500 dark:text-gray-400 italic">No frames available</p>
          <% else %>
            <div class="space-y-4">
              <%= for frame <- @recent_frames do %>
                <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4">
                  <div class="flex justify-between items-start mb-2">
                    <span class="font-mono text-sm text-blue-600 dark:text-blue-400">{frame.id}</span>
                    <span class="text-xs text-gray-500">{format_time(frame.created_at)}</span>
                  </div>
                  <div class="text-sm text-gray-700 dark:text-gray-300">
                    <%= if is_map(frame.data) and Map.has_key?(frame.data, :result) do %>
                      <pre class="bg-gray-50 dark:bg-gray-900 p-3 rounded text-xs overflow-x-auto"><%= frame.data.result %></pre>
                    <% else %>
                      <p>{inspect(frame.data)}</p>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Frame Stats -->
      <div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Frame Stats</h3>
          <div class="space-y-4">
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Total Frames:</span>
              <span class="font-medium text-gray-900 dark:text-white">{@frame_count}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-400">Recent:</span>
              <span class="font-medium text-blue-600">{length(@recent_frames)}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_history(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Completed Tasks</h3>

      <%= if length(@completed_tasks) == 0 do %>
        <p class="text-sm text-gray-500 dark:text-gray-400 italic">No completed tasks</p>
      <% else %>
        <div class="overflow-x-auto">
          <table class="min-w-full">
            <thead>
              <tr class="border-b border-gray-200 dark:border-gray-600">
                <th class="text-left text-sm font-medium text-gray-900 dark:text-white py-2">Task ID</th>
                <th class="text-left text-sm font-medium text-gray-900 dark:text-white py-2">Prompt</th>
                <th class="text-left text-sm font-medium text-gray-900 dark:text-white py-2">Worker</th>
                <th class="text-left text-sm font-medium text-gray-900 dark:text-white py-2">Status</th>
                <th class="text-left text-sm font-medium text-gray-900 dark:text-white py-2">Completed</th>
              </tr>
            </thead>
            <tbody>
              <%= for task <- @completed_tasks do %>
                <tr class="border-b border-gray-100 dark:border-gray-700">
                  <td class="py-3 text-sm font-mono text-blue-600 dark:text-blue-400">{task.id}</td>
                  <td class="py-3 text-sm text-gray-900 dark:text-white max-w-xs truncate">{task.prompt}</td>
                  <td class="py-3 text-sm text-gray-600 dark:text-gray-400">{task.worker_id}</td>
                  <td class="py-3">
                    <span class={[
                      "px-2 py-1 text-xs rounded-full",
                      case task.status do
                        :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                        :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                        :cancelled -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"
                      end
                    ]}>
                      {task.status}
                    </span>
                  </td>
                  <td class="py-3 text-sm text-gray-600 dark:text-gray-400">{format_time(task.completed_at)}</td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      <% end %>
    </div>
    """
  end

  # Event Handlers (Implementation of architecture design)

  # Tab switching (from BlackboardLive pattern)
  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    :telemetry.execute(
      [:prismatic_web, :dev_code, :tab_switched],
      %{timestamp: System.system_time()},
      %{from_tab: socket.assigns.active_tab, to_tab: tab}
    )

    {:noreply, assign(socket, :active_tab, tab)}
  end

  # Provider change
  @impl true
  def handle_event("change_provider", %{"provider" => provider}, socket) do
    provider_atom =
      case provider do
        "openai" -> :openai
        "anthropic" -> :anthropic
        "ollama" -> :ollama
        "lm_studio" -> :lm_studio
        "mock" -> :mock
        # Default fallback
        _ -> :ollama
      end

    {:noreply, assign(socket, :provider, provider_atom)}
  end

  # Submit task to worker (RuntimeAdapter integration)
  @impl true
  def handle_event("submit_task", params, socket) do
    socket = assign(socket, :submitting_task, true)

    task_id = generate_task_id()
    prompt = params["prompt"]

    priority =
      case params["priority"] || "normal" do
        "low" -> :low
        "high" -> :high
        "urgent" -> :urgent
        _ -> :normal
      end

    target_worker = params["target_worker"]

    # Send via RuntimeAdapter (unified LLM interface)
    case RuntimeAdapter.send_request(
           provider: socket.assigns.provider,
           prompt: prompt,
           session_id: socket.assigns.session_id,
           context: %{
             worker_id: target_worker,
             task_id: task_id,
             priority: priority,
             feature: "devcode"
           }
         ) do
      {:ok, _response} ->
        task = %{
          id: task_id,
          worker_id: target_worker || "auto",
          prompt: prompt,
          status: :pending,
          started_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        # Emit mycelium signal for task started (NEW - Mycelium coordination)
        emit_task_signal(:task_started, %{
          task_id: task_id,
          worker_id: target_worker || "auto",
          priority: priority,
          session_id: socket.assigns.session_id
        })

        socket =
          socket
          |> update(:active_tasks, &[task | &1])
          |> assign(:submitting_task, false)
          |> assign(:prompt_form, default_prompt_form())
          |> put_flash(:info, "Task submitted successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:submitting_task, false)
          |> put_flash(:error, "Failed to submit task: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  # Cancel task
  @impl true
  def handle_event("cancel_task", %{"task_id" => task_id}, socket) do
    # Broadcast cancellation to worker
    PubSub.broadcast(Prismatic.PubSub, @worker_topic, {:cancel_task, task_id})

    socket =
      update(socket, :active_tasks, fn tasks ->
        Enum.map(tasks, fn task ->
          if task.id == task_id, do: %{task | status: :cancelled}, else: task
        end)
      end)

    {:noreply, socket}
  end

  # PubSub Message Handlers (from architecture design)

  # RuntimeAdapter response (from RuntimeAdapter pattern)
  @impl true
  def handle_info({:runtime_response, session_id, response}, socket) do
    if session_id == socket.assigns.session_id do
      updated_socket =
        socket
        |> update(:active_tasks, &update_task_with_response(&1, response))
        |> maybe_move_to_completed(response)
        |> push_event("response_received", %{task_id: response.request_id})

      {:noreply, updated_socket}
    else
      {:noreply, socket}
    end
  end

  # Cluster stats refresh timer
  @impl true
  def handle_info(:update_cluster_stats, socket) do
    stats = fetch_cluster_stats()
    {:noreply, assign(socket, :cluster_stats, stats)}
  end

  # Worker discovery refresh (Mycelium-powered)
  @impl true
  def handle_info(:refresh_workers, socket) do
    workers = discover_mycelium_workers()
    {:noreply, assign(socket, :workers, workers)}
  end

  # Mycelium signal handler for worker status updates
  @impl true
  def handle_info({:mycelium_worker_update, worker_id, status_data}, socket) do
    default_worker = %{
      status: Map.get(status_data, :status, :idle),
      node: Map.get(status_data, :node, node()),
      started_at: Map.get(status_data, :started_at, DateTime.truncate(DateTime.utc_now(), :second)),
      current_task: Map.get(status_data, :current_task, nil),
      capabilities: Map.get(status_data, :capabilities, @worker_capabilities)
    }

    socket =
      update(socket, :workers, fn workers ->
        Map.update(workers, worker_id, default_worker, fn existing ->
          Map.merge(existing, status_data)
        end)
      end)

    {:noreply, socket}
  end

  # Handle mycelium task completion signals
  @impl true
  def handle_info({:mycelium_task_completed, task_id, result}, socket) do
    # Emit completion signal to network
    emit_task_signal(:task_completed, %{task_id: task_id, result: result})

    socket =
      update(socket, :active_tasks, fn tasks ->
        Enum.map(tasks, fn task ->
          if task.id == task_id do
            %{task | status: :completed, completed_at: DateTime.truncate(DateTime.utc_now(), :second)}
          else
            task
          end
        end)
      end)

    {:noreply, socket}
  end

  # Blackboard frame updates (from BlackboardLive pattern)
  @impl true
  def handle_info({:frame_created, frame}, socket) do
    # Only show DevCode related frames
    if String.starts_with?(frame.id, "devcode:") do
      updated_socket =
        socket
        |> update(:recent_frames, fn frames -> [frame | Enum.take(frames, 49)] end)
        |> update(:frame_count, &(&1 + 1))

      {:noreply, updated_socket}
    else
      {:noreply, socket}
    end
  end

  # Worker status updates (cluster-wide)
  @impl true
  def handle_info({:worker_status, worker_id, status}, socket) do
    default_worker = %{
      status: status,
      node: node(),
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      current_task: nil
    }

    socket =
      update(socket, :workers, fn workers ->
        Map.update(workers, worker_id, default_worker, &Map.put(&1, :status, status))
      end)

    {:noreply, socket}
  end

  # Catch-all for unknown messages
  @impl true
  def handle_info(msg, socket) do
    Logger.debug("DevCodeLive received unknown message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Helper Functions

  defp generate_session_id do
    "devcode_#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  defp generate_task_id do
    "task_#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  defp default_cluster_stats do
    %{
      total_workers: 0,
      active_workers: 0,
      pending_tasks: 0,
      completed_today: 0,
      avg_execution_ms: 0
    }
  end

  defp default_prompt_form do
    %{
      prompt: "",
      priority: :normal,
      target_worker: nil
    }
  end

  # Provider display name helper for transparent local LLM status
  defp provider_display_name(:ollama), do: "Ollama"
  defp provider_display_name(:lm_studio), do: "LM Studio"
  defp provider_display_name(:openai), do: "OpenAI"
  defp provider_display_name(:anthropic), do: "Anthropic"
  defp provider_display_name(:mock), do: "Mock"
  defp provider_display_name(provider) when is_atom(provider), do: provider |> to_string() |> String.capitalize()
  defp provider_display_name(_), do: "Unknown"

  defp load_initial_data(socket) do
    # Load initial state (mock data for now)
    socket
    |> assign(:loading, false)
    |> assign(:submitting_task, false)
  end

  defp fetch_cluster_stats do
    # Fetch cluster stats with Mycelium network awareness
    workers = discover_mycelium_workers()
    worker_count = map_size(workers)
    active_count = Enum.count(workers, fn {_id, w} -> w.status == :busy end)
    idle_count = worker_count - active_count

    %{
      total_workers: worker_count,
      active_workers: active_count,
      idle_workers: idle_count,
      # Will be updated from task tracking
      pending_tasks: 0,
      completed_today: 0,
      avg_execution_ms: 0
    }
  end

  # Mycelium-powered worker discovery (CHARLIE-2: Core implementation)
  defp discover_mycelium_workers do
    # Use Code.ensure_loaded? guards for safe mycelium calls
    if mycelium_available?() do
      case PrismaticAgents.Mycelium.find_agents(@worker_capabilities) do
        {:ok, agent_ids} when is_list(agent_ids) ->
          # Build worker map from discovered agents
          Enum.reduce(agent_ids, %{}, fn agent_id, acc ->
            worker_info = fetch_worker_info(agent_id)
            Map.put(acc, agent_id, worker_info)
          end)

        {:ok, []} ->
          # No workers found, return empty map
          Logger.debug("DevCodeLive: No workers found via Mycelium network")
          %{}

        {:error, reason} ->
          Logger.warning("DevCodeLive: Mycelium worker discovery failed: #{inspect(reason)}")
          %{}
      end
    else
      # Fallback when mycelium not available
      Logger.debug("DevCodeLive: Mycelium not available, using fallback discovery")
      %{}
    end
  end

  # Check if Mycelium module is available
  defp mycelium_available? do
    Code.ensure_loaded?(PrismaticAgents.Mycelium) and
      function_exported?(PrismaticAgents.Mycelium, :find_agents, 1)
  end

  # Fetch individual worker info from mycelium network
  defp fetch_worker_info(agent_id) do
    %{
      id: agent_id,
      status: :idle,
      node: node(),
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      current_task: nil,
      capabilities: @worker_capabilities
    }
  end

  # Emit mycelium signals for workspace events (CHARLIE-4)
  defp emit_workspace_signal(signal_type, metadata) do
    if mycelium_signals_available?() do
      Signals.emit(
        signal_type_to_mycelium(signal_type),
        :moderate,
        Map.merge(metadata, %{source: :devcode_workspace, timestamp: DateTime.truncate(DateTime.utc_now(), :second)})
      )
    else
      # Fallback: broadcast via PubSub
      PubSub.broadcast(Prismatic.PubSub, @mycelium_topic, {:workspace_signal, signal_type, metadata})
    end
  end

  # Emit mycelium signals for task events (CHARLIE-4)
  defp emit_task_signal(signal_type, metadata) do
    if mycelium_signals_available?() do
      strength = if signal_type == :task_completed, do: :moderate, else: :strong

      Signals.emit(
        signal_type_to_mycelium(signal_type),
        strength,
        Map.merge(metadata, %{source: :devcode_task, timestamp: DateTime.truncate(DateTime.utc_now(), :second)})
      )
    else
      # Fallback: broadcast via PubSub
      PubSub.broadcast(Prismatic.PubSub, @mycelium_topic, {:task_signal, signal_type, metadata})
    end
  end

  # Check if Mycelium Signals module is available
  defp mycelium_signals_available? do
    Code.ensure_loaded?(Signals) and
      function_exported?(Signals, :emit, 3)
  end

  # Map DevCode signal types to Mycelium signal types
  defp signal_type_to_mycelium(:workspace_online), do: :growth_opportunity
  defp signal_type_to_mycelium(:workspace_offline), do: :dispersal_signal
  defp signal_type_to_mycelium(:task_started), do: :assembly_call
  defp signal_type_to_mycelium(:task_completed), do: :nutrient_flow
  defp signal_type_to_mycelium(:worker_busy), do: :nutrient_scarce
  defp signal_type_to_mycelium(:worker_idle), do: :nutrient_abundant
  defp signal_type_to_mycelium(_), do: :nutrient_flow

  defp update_task_with_response(tasks, response) do
    Enum.map(tasks, fn task ->
      if task.id == response.request_id do
        %{task | status: :completed, completed_at: DateTime.utc_now()}
      else
        task
      end
    end)
  end

  defp maybe_move_to_completed(socket, response) do
    case Enum.find(socket.assigns.active_tasks, &(&1.id == response.request_id)) do
      %{status: :completed} = completed_task ->
        socket
        |> update(:active_tasks, fn tasks -> Enum.reject(tasks, &(&1.id == completed_task.id)) end)
        |> update(:completed_tasks, &[completed_task | Enum.take(&1, 49)])

      _ ->
        socket
    end
  end

  defp format_time(nil), do: "—"

  defp format_time(%DateTime{} = datetime) do
    datetime
    |> DateTime.to_time()
    |> Time.to_string()
    |> String.slice(0, 8)
  end

  defp format_time(_), do: "—"
end
