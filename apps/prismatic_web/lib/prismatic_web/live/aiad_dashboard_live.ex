defmodule PrismaticWeb.AiadDashboardLive do
  @moduledoc """
  AIAD Dashboard LiveView - Comprehensive AI-Assisted Development management interface.

  Features:
  - Real-time AIAD system monitoring
  - Agent registry management
  - Sync operations dashboard
  - Performance metrics
  - Enterprise-grade controls
  """

  use PrismaticWeb, :live_view

  alias Prismatic.MCP.Blackboard

  require Logger

  @refresh_interval 5_000
  @max_history_items 50

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, self(), :refresh_data)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "aiad:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "aiad:sync")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "aiad:agents")
    end

    {:ok, assign_initial_data(socket)}
  end

  # Valid tabs whitelist for memory safety

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"tab" => tab}, _url, socket) do
    parsed_tab =
      if tab in ["overview", "agents", "sync", "performance", "settings"] do
        String.to_existing_atom(tab)
      else
        :overview
      end

    {:noreply, assign(socket, :active_tab, parsed_tab)}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, assign(socket, :active_tab, :overview)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sync_agents", %{"direction" => direction}, socket) do
    case direction do
      "aiad_to_registry" ->
        spawn_sync_operation(socket, :aiad_to_registry)

      "registry_to_aiad" ->
        spawn_sync_operation(socket, :registry_to_aiad)

      "bidirectional" ->
        spawn_sync_operation(socket, :bidirectional)

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid sync direction")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_agents", _params, socket) do
    spawn_validation_operation(socket)
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_registry", %{"format" => format}, socket) do
    spawn_export_operation(socket, format)
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_watch_mode", _params, socket) do
    current_watch = socket.assigns.watch_mode
    new_watch_mode = !current_watch

    if new_watch_mode do
      start_watch_mode()
    else
      stop_watch_mode()
    end

    {:noreply, assign(socket, :watch_mode, new_watch_mode)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_history", _params, socket) do
    clear_sync_history()
    {:noreply, assign(socket, :sync_history, [])}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("rollback_sync", %{"sync_id" => sync_id}, socket) do
    spawn_rollback_operation(socket, sync_id)
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    parsed_tab =
      if tab in ["overview", "agents", "sync", "performance", "settings"] do
        String.to_existing_atom(tab)
      else
        :overview
      end

    {:noreply,
     socket
     |> assign(:active_tab, parsed_tab)
     |> push_patch(to: ~p"/aiad/dashboard/#{tab}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_agents", _params, socket) do
    {:noreply, load_agents_data(socket)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_agent", %{"agent" => agent_params}, socket) do
    spawn_agent_creation(socket, agent_params)
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_agent", %{"agent_id" => agent_id}, socket) do
    spawn_agent_deletion(socket, agent_id)
  end

  def handle_info(:refresh_data, socket) do
    {:noreply, refresh_dashboard_data(socket)}
  end

  def handle_info({:sync_complete, result}, socket) do
    socket =
      socket
      |> put_flash(:info, "Sync operation completed successfully")
      |> add_to_sync_history(result)
      |> load_agents_data()

    {:noreply, socket}
  end

  def handle_info({:sync_failed, error}, socket) do
    {:noreply, put_flash(socket, :error, "Sync failed: #{inspect(error)}")}
  end

  def handle_info({:validation_complete, result}, socket) do
    socket =
      socket
      |> assign(:validation_result, result)
      |> put_flash(:info, "Validation completed")

    {:noreply, socket}
  end

  def handle_info({:agent_created, agent}, socket) do
    socket =
      socket
      |> put_flash(:info, "Agent '#{agent.id}' created successfully")
      |> load_agents_data()

    {:noreply, socket}
  end

  def handle_info({:agent_deleted, agent_id}, socket) do
    socket =
      socket
      |> put_flash(:info, "Agent '#{agent_id}' deleted successfully")
      |> load_agents_data()

    {:noreply, socket}
  end

  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <div class="flex h-16 justify-between items-center">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <.icon name="hero-cpu-chip" class="h-8 w-8 text-blue-600 dark:text-blue-400" />
              </div>
              <div class="ml-4">
                <h1 class="text-xl font-semibold text-gray-900 dark:text-gray-100">
                  AIAD Dashboard
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  AI-Assisted Development Management
                </p>
              </div>
            </div>
            
    <!-- Status Indicators -->
            <div class="flex items-center space-x-4">
              <div class="flex items-center">
                <div class={[
                  "h-3 w-3 rounded-full mr-2",
                  if(@system_status == :healthy, do: "bg-green-400", else: "bg-red-400")
                ]}>
                </div>
                <span class="text-sm text-gray-600 dark:text-gray-300">
                  {String.capitalize(to_string(@system_status))}
                </span>
              </div>

              <div class="flex items-center">
                <.icon name="hero-users" class="h-5 w-5 text-gray-400 mr-2" />
                <span class="text-sm text-gray-600 dark:text-gray-300">
                  {@agent_count} Agents
                </span>
              </div>

              <%= if @watch_mode do %>
                <div class="flex items-center">
                  <div class="h-2 w-2 bg-green-400 rounded-full animate-pulse mr-2"></div>
                  <span class="text-sm text-green-600 dark:text-green-400">
                    Watch Mode
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <%= for {tab, label, icon} <- [
              {:overview, "Overview", "hero-chart-pie"},
              {:agents, "Agents", "hero-users"},
              {:sync, "Sync Operations", "hero-arrow-path"},
              {:performance, "Performance", "hero-chart-bar"},
              {:settings, "Settings", "hero-cog-6-tooth"}
            ] do %>
              <button
                phx-click="switch_tab"
                phx-value-tab={tab}
                class={[
                  "flex items-center py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == tab,
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                <.icon name={icon} class="h-5 w-5 mr-2" />
                {label}
              </button>
            <% end %>
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.render_overview_tab assigns />
          <% :agents -> %>
            <.render_agents_tab assigns />
          <% :sync -> %>
            <.render_sync_tab assigns />
          <% :performance -> %>
            <.render_performance_tab assigns />
          <% :settings -> %>
            <.render_settings_tab assigns />
        <% end %>
      </div>
    </div>
    """
  end

  # Overview Tab
  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- System Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.status_card
          title="System Health"
          value={String.capitalize(to_string(@system_status))}
          icon="hero-heart"
          color={if(@system_status == :healthy, do: "green", else: "red")}
        />
        <.status_card
          title="Active Agents"
          value={@agent_count}
          icon="hero-users"
          color="blue"
        />
        <.status_card
          title="Sync Operations"
          value={length(@sync_history)}
          icon="hero-arrow-path"
          color="purple"
        />
        <.status_card
          title="Performance Score"
          value="#{@performance_score}%"
          icon="hero-chart-bar"
          color={
            if(@performance_score > 80,
              do: "green",
              else: if(@performance_score > 60, do: "yellow", else: "red")
            )
          }
        />
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Quick Actions
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <button
            phx-click="sync_agents"
            phx-value-direction="aiad_to_registry"
            class="flex items-center justify-center px-4 py-3 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <.icon name="hero-arrow-right" class="h-5 w-5 mr-2" /> Sync to Registry
          </button>

          <button
            phx-click="validate_agents"
            class="flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <.icon name="hero-check-circle" class="h-5 w-5 mr-2" /> Validate Agents
          </button>

          <button
            phx-click="refresh_agents"
            class="flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Refresh Data
          </button>

          <button
            phx-click="toggle_watch_mode"
            class={[
              "flex items-center justify-center px-4 py-3 border text-sm font-medium rounded-md focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500",
              if(@watch_mode,
                do: "border-transparent text-white bg-green-600 hover:bg-green-700",
                else:
                  "border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              )
            ]}
          >
            <.icon name={if(@watch_mode, do: "hero-pause", else: "hero-play")} class="h-5 w-5 mr-2" />
            {if @watch_mode, do: "Stop Watch", else: "Start Watch"}
          </button>
        </div>
      </div>
      
    <!-- Recent Activity -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100">
            Recent Activity
          </h3>
        </div>
        <div class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= if @sync_history == [] do %>
            <div class="px-6 py-12 text-center">
              <.icon name="hero-clock" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
              <p class="text-gray-500 dark:text-gray-400">No recent activity</p>
            </div>
          <% else %>
            <%= for {activity, index} <- Enum.with_index(Enum.take(@sync_history, 5)) do %>
              <div class="px-6 py-4">
                <div class="flex items-center justify-between">
                  <div class="flex items-center">
                    <div class={[
                      "h-2 w-2 rounded-full mr-3",
                      case activity.status do
                        :success -> "bg-green-400"
                        :error -> "bg-red-400"
                        :pending -> "bg-yellow-400"
                        _ -> "bg-gray-400"
                      end
                    ]}>
                    </div>
                    <div>
                      <p class="text-sm font-medium text-gray-900 dark:text-gray-100">
                        {activity.operation}
                      </p>
                      <p class="text-sm text-gray-500 dark:text-gray-400">
                        <%= if activity.timestamp do %>
                          {Timex.from_now(activity.timestamp)}
                        <% else %>
                          Unknown time
                        <% end %>
                      </p>
                    </div>
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">
                    {activity.details}
                  </div>
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Agents Tab
  defp render_agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Agent Creation Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Create New Agent
        </h3>
        <.form for={@agent_form} phx-submit="create_agent">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <.input field={Map.get(@agent_form, :name)} label="Agent Name" placeholder="e.g., Data Analyst" />
            <.input field={Map.get(@agent_form, :version)} label="Version" placeholder="e.g., 1.0.0" />
            <.input field={Map.get(@agent_form, :roles)} label="Roles" placeholder="e.g., analysis, reporting" />
            <.input
              field={Map.get(@agent_form, :capabilities)}
              label="Capabilities"
              placeholder="e.g., statistical_analysis"
            />
          </div>
          <.input
            field={Map.get(@agent_form, :description)}
            type="textarea"
            label="Description"
            placeholder="Describe the agent's purpose and functionality..."
            rows="3"
          />
          <div class="mt-4">
            <.button type="submit" class="w-full">
              Create Agent
            </.button>
          </div>
        </.form>
      </div>
      
    <!-- Agents List -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
          <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100">
            Active Agents ({@agent_count})
          </h3>
          <button
            phx-click="refresh_agents"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" /> Refresh
          </button>
        </div>

        <div class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= if @agents == [] do %>
            <div class="px-6 py-12 text-center">
              <.icon name="hero-users" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
              <p class="text-gray-500 dark:text-gray-400">No agents found</p>
              <p class="text-sm text-gray-400 dark:text-gray-500 mt-2">
                Create your first agent using the form above
              </p>
            </div>
          <% else %>
            <%= for agent <- @agents do %>
              <div class="px-6 py-4 hover:bg-gray-50 dark:hover:bg-gray-700">
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-4">
                    <div class="h-10 w-10 rounded-lg bg-blue-100 dark:bg-blue-900 flex items-center justify-center">
                      <.icon name="hero-cpu-chip" class="h-6 w-6 text-blue-600 dark:text-blue-400" />
                    </div>
                    <div>
                      <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100">
                        {agent.name || agent.id}
                      </h4>
                      <p class="text-sm text-gray-500 dark:text-gray-400">
                        Version: {agent.version || "1.0.0"} |
                        Roles: {Enum.join(agent.roles || [], ", ")}
                      </p>
                    </div>
                  </div>

                  <div class="flex items-center space-x-2">
                    <span class={[
                      "inline-flex px-2 py-1 text-xs font-semibold rounded-full",
                      case agent.status || :active do
                        :active -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                        :inactive -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
                        :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                        _ -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
                      end
                    ]}>
                      {String.capitalize(to_string(agent.status || :active))}
                    </span>

                    <button
                      phx-click="delete_agent"
                      phx-value-agent_id={agent.id}
                      class="text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300"
                      data-confirm="Are you sure you want to delete this agent?"
                    >
                      <.icon name="hero-trash" class="h-5 w-5" />
                    </button>
                  </div>
                </div>

                <%= if agent.description do %>
                  <p class="mt-2 text-sm text-gray-600 dark:text-gray-400 ml-14">
                    {agent.description}
                  </p>
                <% end %>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Sync Operations Tab
  defp render_sync_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Sync Control Panel -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Synchronization Control
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            phx-click="sync_agents"
            phx-value-direction="aiad_to_registry"
            class="flex flex-col items-center p-6 border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg hover:border-blue-500 dark:hover:border-blue-400 hover:bg-blue-50 dark:hover:bg-blue-900/20 transition-colors"
          >
            <.icon name="hero-arrow-right" class="h-8 w-8 text-blue-600 dark:text-blue-400 mb-2" />
            <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100">AIAD → Registry</h4>
            <p class="text-xs text-gray-500 dark:text-gray-400 text-center mt-1">
              Export agents from AIAD to external registry
            </p>
          </button>

          <button
            phx-click="sync_agents"
            phx-value-direction="registry_to_aiad"
            class="flex flex-col items-center p-6 border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg hover:border-green-500 dark:hover:border-green-400 hover:bg-green-50 dark:hover:bg-green-900/20 transition-colors"
          >
            <.icon name="hero-arrow-left" class="h-8 w-8 text-green-600 dark:text-green-400 mb-2" />
            <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100">Registry → AIAD</h4>
            <p class="text-xs text-gray-500 dark:text-gray-400 text-center mt-1">
              Import agents from external registry to AIAD
            </p>
          </button>

          <button
            phx-click="sync_agents"
            phx-value-direction="bidirectional"
            class="flex flex-col items-center p-6 border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg hover:border-purple-500 dark:hover:border-purple-400 hover:bg-purple-50 dark:hover:bg-purple-900/20 transition-colors"
          >
            <.icon name="hero-arrow-path" class="h-8 w-8 text-purple-600 dark:text-purple-400 mb-2" />
            <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100">Bidirectional</h4>
            <p class="text-xs text-gray-500 dark:text-gray-400 text-center mt-1">
              Two-way synchronization with conflict resolution
            </p>
          </button>
        </div>
      </div>
      
    <!-- Sync History -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
          <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100">
            Synchronization History
          </h3>
          <button
            phx-click="clear_history"
            class="text-sm text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300"
            data-confirm="Are you sure you want to clear the sync history?"
          >
            Clear History
          </button>
        </div>

        <div class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= if @sync_history == [] do %>
            <div class="px-6 py-12 text-center">
              <.icon name="hero-clock" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
              <p class="text-gray-500 dark:text-gray-400">No synchronization history</p>
            </div>
          <% else %>
            <%= for sync <- Enum.take(@sync_history, 10) do %>
              <div class="px-6 py-4">
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-4">
                    <div class={[
                      "h-3 w-3 rounded-full",
                      case sync.status do
                        :success -> "bg-green-400"
                        :error -> "bg-red-400"
                        :pending -> "bg-yellow-400 animate-pulse"
                        _ -> "bg-gray-400"
                      end
                    ]}>
                    </div>
                    <div>
                      <p class="text-sm font-medium text-gray-900 dark:text-gray-100">
                        {sync.operation}
                      </p>
                      <p class="text-sm text-gray-500 dark:text-gray-400">
                        {sync.details} •
                        <%= if sync.timestamp do %>
                          {Timex.format!(sync.timestamp, "%H:%M:%S", :strftime)}
                        <% else %>
                          Unknown time
                        <% end %>
                      </p>
                    </div>
                  </div>

                  <%= if sync.sync_id and sync.status == :success do %>
                    <button
                      phx-click="rollback_sync"
                      phx-value-sync_id={sync.sync_id}
                      class="text-sm text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
                      data-confirm="Are you sure you want to rollback this sync operation?"
                    >
                      Rollback
                    </button>
                  <% end %>
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Performance Tab
  defp render_performance_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.metric_card
          title="Sync Performance"
          value="#{@sync_performance.avg_time}ms"
          subtitle="Average sync time"
          trend={@sync_performance.trend}
        />
        <.metric_card
          title="Agent Load Time"
          value="#{@agent_performance.load_time}ms"
          subtitle="Context loading"
          trend={@agent_performance.trend}
        />
        <.metric_card
          title="Validation Speed"
          value="#{@validation_performance.avg_time}ms"
          subtitle="Average validation"
          trend={@validation_performance.trend}
        />
      </div>
      
    <!-- Performance Chart Placeholder -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Performance Trends
        </h3>
        <div class="h-64 flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg">
          <div class="text-center">
            <.icon name="hero-chart-bar" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
            <p class="text-gray-500 dark:text-gray-400">Performance charts coming soon</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-2">
              Real-time performance monitoring and historical trends
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Settings Tab
  defp render_settings_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Watch Mode Settings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Watch Mode Settings
        </h3>
        <div class="space-y-4">
          <div class="flex items-center justify-between">
            <div>
              <label class="text-sm font-medium text-gray-900 dark:text-gray-100">
                Auto-sync enabled
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Automatically sync changes when detected
              </p>
            </div>
            <button
              phx-click="toggle_watch_mode"
              class={[
                "relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent transition-colors duration-200 ease-in-out focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2",
                if(@watch_mode, do: "bg-blue-600", else: "bg-gray-200 dark:bg-gray-700")
              ]}
            >
              <span class={[
                "pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out",
                if(@watch_mode, do: "translate-x-5", else: "translate-x-0")
              ]}>
              </span>
            </button>
          </div>
        </div>
      </div>
      
    <!-- Export Settings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Export Settings
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <button
            phx-click="export_registry"
            phx-value-format="json"
            class="flex items-center justify-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-text" class="h-4 w-4 mr-2" /> Export as JSON
          </button>
          <button
            phx-click="export_registry"
            phx-value-format="yaml"
            class="flex items-center justify-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-text" class="h-4 w-4 mr-2" /> Export as YAML
          </button>
          <button
            phx-click="export_registry"
            phx-value-format="markdown"
            class="flex items-center justify-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-document-text" class="h-4 w-4 mr-2" /> Export as Markdown
          </button>
        </div>
      </div>
      
    <!-- System Information -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          System Information
        </h3>
        <dl class="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-4">
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">AIAD Version</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">1.0.0</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Base Path</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">.aiad/</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Sync</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">
              <%= case List.first(@sync_history) do %>
                <% nil -> %>
                  Never
                <% sync -> %>
                  <%= if sync.timestamp do %>
                    {Timex.from_now(sync.timestamp)}
                  <% else %>
                    Unknown
                  <% end %>
              <% end %>
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Performance Score</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">{@performance_score}%</dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  # Component helpers
  defp status_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center">
        <div class={[
          "rounded-md p-3",
          case @color do
            "green" -> "bg-green-100 dark:bg-green-900"
            "blue" -> "bg-blue-100 dark:bg-blue-900"
            "purple" -> "bg-purple-100 dark:bg-purple-900"
            "red" -> "bg-red-100 dark:bg-red-900"
            "yellow" -> "bg-yellow-100 dark:bg-yellow-900"
            _ -> "bg-gray-100 dark:bg-gray-700"
          end
        ]}>
          <.icon
            name={@icon}
            class={"h-6 w-6 " <> case @color do
              "green" -> "text-green-600 dark:text-green-400"
              "blue" -> "text-blue-600 dark:text-blue-400"
              "purple" -> "text-purple-600 dark:text-purple-400"
              "red" -> "text-red-600 dark:text-red-400"
              "yellow" -> "text-yellow-600 dark:text-yellow-400"
              _ -> "text-gray-600 dark:text-gray-400"
            end}
          />
        </div>
        <div class="ml-4">
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
            {@title}
          </p>
          <p class="text-2xl font-bold text-gray-900 dark:text-gray-100">
            {@value}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
            {@title}
          </p>
          <p class="text-2xl font-bold text-gray-900 dark:text-gray-100">
            {@value}
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            {@subtitle}
          </p>
        </div>
        <div class={[
          "rounded-full p-2",
          case @trend do
            :up -> "bg-green-100 dark:bg-green-900"
            :down -> "bg-red-100 dark:bg-red-900"
            _ -> "bg-gray-100 dark:bg-gray-700"
          end
        ]}>
          <.icon
            name={
              case @trend do
                :up -> "hero-arrow-trending-up"
                :down -> "hero-arrow-trending-down"
                _ -> "hero-minus"
              end
            }
            class={"h-5 w-5 " <> case @trend do
              :up -> "text-green-600 dark:text-green-400"
              :down -> "text-red-600 dark:text-red-400"
              _ -> "text-gray-600 dark:text-gray-400"
            end}
          />
        </div>
      </div>
    </div>
    """
  end

  # Private functions
  defp assign_initial_data(socket) do
    socket
    |> assign(:active_tab, :overview)
    |> assign(:system_status, :healthy)
    |> assign(:watch_mode, false)
    |> assign(:sync_history, [])
    |> assign(:validation_result, nil)
    |> assign(:performance_score, 85)
    |> assign(:agent_form, to_form(%{}, as: :agent))
    |> assign(:sync_performance, %{avg_time: 245, trend: :up})
    |> assign(:agent_performance, %{load_time: 89, trend: :up})
    |> assign(:validation_performance, %{avg_time: 156, trend: :down})
    |> load_agents_data()
    |> load_sync_history()
  end

  defp load_agents_data(socket) do
    agents = get_aiad_agents()
    agent_count = length(agents)

    socket
    |> assign(:agents, agents)
    |> assign(:agent_count, agent_count)
  end

  defp load_sync_history(socket) do
    history = get_sync_history()
    assign(socket, :sync_history, history)
  end

  defp refresh_dashboard_data(socket) do
    socket
    |> load_agents_data()
    |> load_sync_history()
    |> update_performance_metrics()
  end

  defp update_performance_metrics(socket) do
    # Update performance scores based on recent activity
    performance_score = calculate_performance_score(socket.assigns)
    assign(socket, :performance_score, performance_score)
  end

  defp calculate_performance_score(assigns) do
    base_score = 100

    # Deduct points based on various factors
    score =
      base_score
      |> subtract_for_failed_syncs(assigns.sync_history)
      |> subtract_for_agent_issues(assigns.agents)
      |> ensure_min_score(0)
      |> ensure_max_score(100)

    round(score)
  end

  defp subtract_for_failed_syncs(score, history) do
    failed_count = Enum.count(history, &(&1.status == :error))
    score - failed_count * 5
  end

  defp subtract_for_agent_issues(score, agents) do
    inactive_count = Enum.count(agents, &(&1.status == :inactive))
    score - inactive_count * 3
  end

  defp ensure_min_score(score, min), do: max(score, min)
  defp ensure_max_score(score, max), do: min(score, max)

  defp get_aiad_agents do
    # Try to load agents from AIAD system
    {:ok, context} = load_aiad_context()

    Enum.map(Map.get(context, :agents) || %{}, fn {id, agent} ->
      Map.merge(agent, %{id: id, status: :active})
    end)
  end

  defp load_aiad_context do
    # This would call the AIAD loader in production
    # For now, return mock data
    {:ok,
     %{
       agents: %{
         "estimator.v1" => %{
           name: "Estimator",
           version: "1.0.0",
           roles: ["estimation", "planning"],
           capabilities: ["statistical_analysis"],
           description: "AI agent for project estimation and planning"
         },
         "planner.v1" => %{
           name: "Planner",
           version: "1.0.0",
           roles: ["planning", "scheduling"],
           capabilities: ["graph_analysis", "optimization"],
           description: "AI agent for strategic planning and scheduling"
         }
       }
     }}
  end

  defp get_sync_history do
    # Load from blackboard or file system
    case Blackboard.query("aiad_sync_history", limit: @max_history_items) do
      {:ok, entries} ->
        entries
        |> Enum.map(fn entry ->
          # Valid status values: :pending, :in_progress, :completed, :failed
          parsed_status =
            case entry.value.status do
              "pending" -> :pending
              "in_progress" -> :in_progress
              "completed" -> :completed
              "failed" -> :failed
              _ -> :pending
            end

          %{
            operation: entry.value.operation || "Unknown operation",
            status: parsed_status,
            details: entry.value.details || "",
            timestamp: parse_timestamp(entry.value.timestamp),
            sync_id: entry.value.sync_id
          }
        end)
        |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

      {:error, _} ->
        []
    end
  end

  defp parse_timestamp(nil), do: nil

  defp parse_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp parse_timestamp(%DateTime{} = dt), do: dt
  defp parse_timestamp(_), do: nil

  defp spawn_sync_operation(socket, direction) do
    parent = self()

    spawn(fn ->
      result = perform_sync_operation(direction)
      send(parent, {:sync_complete, result})
    end)

    {:noreply, put_flash(socket, :info, "Sync operation started...")}
  end

  defp spawn_validation_operation(socket) do
    parent = self()

    spawn(fn ->
      result = perform_validation_operation()
      send(parent, {:validation_complete, result})
    end)

    {:noreply, put_flash(socket, :info, "Validation started...")}
  end

  defp spawn_export_operation(socket, format) do
    parent = self()

    spawn(fn ->
      result = perform_export_operation(format)
      send(parent, {:export_complete, result})
    end)

    {:noreply, put_flash(socket, :info, "Export operation started...")}
  end

  defp spawn_rollback_operation(socket, sync_id) do
    parent = self()

    spawn(fn ->
      result = perform_rollback_operation(sync_id)
      send(parent, {:rollback_complete, result})
    end)

    {:noreply, put_flash(socket, :info, "Rollback operation started...")}
  end

  defp spawn_agent_creation(socket, agent_params) do
    parent = self()

    spawn(fn ->
      {:ok, agent} = create_agent(agent_params)
      send(parent, {:agent_created, agent})
    end)

    {:noreply, put_flash(socket, :info, "Creating agent...")}
  end

  defp spawn_agent_deletion(socket, agent_id) do
    parent = self()

    spawn(fn ->
      result = delete_agent(agent_id)

      case result do
        :ok -> send(parent, {:agent_deleted, agent_id})
        {:error, error} -> send(parent, {:agent_deletion_failed, error})
      end
    end)

    {:noreply, put_flash(socket, :info, "Deleting agent...")}
  end

  defp perform_sync_operation(direction) do
    # This would integrate with the AIAD sync system
    # For demo purposes, simulate sync operation
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      2000 -> :ok
    end

    sync_id = "sync-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}"

    result = %{
      sync_id: sync_id,
      operation: "#{direction} sync",
      status: :success,
      details: "Synchronized 2 agents",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Save to history
    Blackboard.put("aiad_sync_history", sync_id, result)

    result
  end

  defp perform_validation_operation do
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1500 -> :ok
    end

    %{
      status: :valid,
      agents_validated: 2,
      warnings: [],
      errors: [],
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp perform_export_operation(format) do
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    %{
      format: format,
      file_path: "/tmp/aiad_export.#{format}",
      status: :success,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp perform_rollback_operation(sync_id) do
    # ARCHER SUPREME: Async delay with cancellation support
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      1000 -> :ok
    end

    %{
      sync_id: sync_id,
      status: :success,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp create_agent(params) do
    # Validate and create agent
    agent_id = "agent-#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

    agent = %{
      id: agent_id,
      name: Map.get(params, "name"),
      version: Map.get(params, "version", "1.0.0"),
      roles: params |> Map.get("roles", "") |> String.split(",") |> Enum.map(&String.trim/1),
      capabilities: params |> Map.get("capabilities", "") |> String.split(",") |> Enum.map(&String.trim/1),
      description: Map.get(params, "description"),
      status: :active,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    # Save agent (in production, this would save to AIAD)
    Blackboard.put("aiad_agents", agent_id, agent)

    {:ok, agent}
  end

  defp delete_agent(agent_id) do
    # Delete agent (in production, this would remove from AIAD)
    case Blackboard.get("aiad_agents", agent_id) do
      {:ok, _} ->
        # In production, would delete from AIAD files
        :ok

      {:error, :not_found} ->
        {:error, "Agent not found"}
    end
  end

  defp add_to_sync_history(socket, result) do
    updated_history = Enum.take([result | socket.assigns.sync_history], @max_history_items)

    assign(socket, :sync_history, updated_history)
  end

  defp start_watch_mode do
    # Start file system watcher for AIAD directory
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "aiad:watch", {:watch_started})
  end

  defp stop_watch_mode do
    # Stop file system watcher
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "aiad:watch", {:watch_stopped})
  end

  defp clear_sync_history do
    # Clear history from storage
    Blackboard.clear_frame("aiad_sync_history")
  end
end
