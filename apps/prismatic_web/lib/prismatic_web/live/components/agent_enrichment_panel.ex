defmodule PrismaticWeb.Live.Components.AgentEnrichmentPanel do
  @moduledoc """
  LiveView component for agent enrichment panel in Due Diligence investigations.

  Provides a sidebar interface for:
  * Agent discovery and recommendation based on case context
  * Real-time agent execution progress tracking
  * Agent status indicators and results integration
  * Interactive agent selection and parameter customization
  * Always-dark theme with bg-gray-950 matching promo site

  ## Usage

      <.live_component
        module={PrismaticWeb.Live.Components.AgentEnrichmentPanel}
        id="agent-enrichment-panel"
        investigation_id={@investigation_id}
        case_data={@case_data}
        panel_open?={@agent_panel_open}
      />

  ## Features

  - Agent discovery using PrismaticWeb.AgentDiscovery
  - Real-time progress tracking via Phoenix.PubSub
  - Category-based agent organization (Financial, OSINT, Risk, Coordination)
  - Status indicators: idle, running, completed, failed
  - Agent parameter customization before execution
  - Results integration with main investigation view
  """

  use PrismaticWeb, :live_component

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.AgentDiscovery
  alias PrismaticWeb.Contexts.AgentExecutionTracker

  # ============================================================================
  # LiveView Component Lifecycle
  # ============================================================================

  @impl true
  @spec render(assigns :: term()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "agent-enrichment-panel h-full transition-all duration-300",
        if(@panel_open?, do: "translate-x-0", else: "translate-x-full")
      ]}
    >
      <!-- Panel Header -->
      <div class="flex items-center justify-between p-4 bg-gray-900 border-b border-gray-800">
        <h3 class="text-lg font-semibold text-white">Agent Enrichment</h3>
        <button
          type="button"
          phx-click="toggle_agent_panel"
          phx-target={@myself}
          class="p-2 text-gray-400 hover:text-white hover:bg-gray-800 rounded-lg transition-colors"
        >
          <.icon name="hero-x-mark" class="w-5 h-5" />
        </button>
      </div>
      
    <!-- Case Summary -->
      <div class="p-4 bg-gray-950 border-b border-gray-800">
        <div class="text-sm text-gray-400 mb-2">Investigation Context</div>
        <div class="space-y-1">
          <div class="text-sm">
            <span class="text-gray-500">Type:</span>
            <span class="text-white ml-2">{@case_data.investigation_type || "General"}</span>
          </div>
          <div class="text-sm">
            <span class="text-gray-500">Subject:</span>
            <span class="text-white ml-2">{@case_data.subject_type || "Unknown"}</span>
          </div>
          <div class="text-sm">
            <span class="text-gray-500">Keywords:</span>
            <span class="text-gray-300 ml-2">{Enum.join(@case_data.keywords || [], ", ")}</span>
          </div>
        </div>
      </div>
      
    <!-- Recommended Agents -->
      <div class="flex-1 overflow-y-auto bg-gray-950">
        <div class="p-4">
          <div class="flex items-center justify-between mb-3">
            <h4 class="text-sm font-medium text-gray-300">Recommended Agents</h4>
            <button
              type="button"
              phx-click="refresh_recommendations"
              phx-target={@myself}
              class="p-1 text-gray-400 hover:text-white hover:bg-gray-800 rounded transition-colors"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          </div>

          <%= for category <- @agent_categories do %>
            <div :if={length(category.agents) > 0} class="mb-6">
              <div class="flex items-center mb-2">
                <div class="w-2 h-2 rounded-full mr-2" style={"background-color: #{category.color}"}></div>
                <h5 class="text-xs font-medium text-gray-400 uppercase tracking-wide">
                  {category.name}
                </h5>
                <span class="ml-auto text-xs text-gray-500">
                  {length(category.agents)}
                </span>
              </div>

              <div class="space-y-2">
                <%= for agent <- category.agents do %>
                  <div class="agent-card bg-gray-900 border border-gray-800 rounded-lg p-3 hover:border-gray-700 transition-colors">
                    <div class="flex items-start justify-between mb-2">
                      <div class="flex-1">
                        <div class="flex items-center mb-1">
                          <h6 class="text-sm font-medium text-white">{agent.name}</h6>
                          <div class={[
                            "ml-2 w-2 h-2 rounded-full",
                            agent_status_color(agent.status)
                          ]}>
                          </div>
                        </div>
                        <p class="text-xs text-gray-400 leading-relaxed">
                          {agent.description}
                        </p>
                      </div>
                    </div>
                    
    <!-- Relevance Score -->
                    <div class="flex items-center justify-between mb-2">
                      <div class="flex items-center space-x-1">
                        <span class="text-xs text-gray-500">Relevance:</span>
                        <div class="flex">
                          <% star_count = round(agent.relevance_score * 5) %>
                          <%= for i <- 1..5 do %>
                            <.icon
                              name="hero-star-solid"
                              class={"w-3 h-3 #{if i <= star_count, do: "text-yellow-400", else: "text-gray-600"}"}
                            />
                          <% end %>
                        </div>
                        <span class="text-xs text-gray-400">
                          ({round(agent.relevance_score * 100)}%)
                        </span>
                      </div>
                    </div>
                    
    <!-- Agent Actions -->
                    <div class="flex space-x-2">
                      <button
                        type="button"
                        phx-click="run_agent"
                        phx-value-agent={agent.id}
                        phx-target={@myself}
                        disabled={agent.status == :running}
                        class={[
                          "flex-1 px-3 py-1.5 text-xs font-medium rounded transition-colors",
                          agent_button_classes(agent.status)
                        ]}
                      >
                        {agent_button_text(agent.status)}
                      </button>

                      <button
                        type="button"
                        phx-click="configure_agent"
                        phx-value-agent={agent.id}
                        phx-target={@myself}
                        class="px-2 py-1.5 text-gray-400 hover:text-white hover:bg-gray-800 rounded transition-colors"
                      >
                        <.icon name="hero-cog-6-tooth" class="w-3 h-3" />
                      </button>
                    </div>
                    
    <!-- Progress Bar (for running agents) -->
                    <div :if={agent.status == :running} class="mt-2">
                      <div class="w-full bg-gray-800 rounded-full h-1.5">
                        <div
                          class="bg-blue-500 h-1.5 rounded-full transition-all duration-500"
                          style={"width: #{agent.progress || 0}%"}
                        >
                        </div>
                      </div>
                      <div class="flex items-center justify-between mt-1">
                        <span class="text-xs text-gray-400">
                          {agent.status_message || "Processing..."}
                        </span>
                        <span class="text-xs text-blue-400 font-medium">
                          {agent.progress || 0}%
                        </span>
                      </div>
                    </div>
                    
    <!-- Results Summary (for completed agents) -->
                    <div :if={agent.status == :completed && agent.results_count} class="mt-2">
                      <div class="flex items-center text-xs text-green-400">
                        <.icon name="hero-check-circle" class="w-3 h-3 mr-1" />
                        {agent.results_count} findings generated
                      </div>
                    </div>
                    
    <!-- Error Message (for failed agents) -->
                    <div :if={agent.status == :failed} class="mt-2">
                      <div class="flex items-center text-xs text-red-400">
                        <.icon name="hero-x-circle" class="w-3 h-3 mr-1" />
                        {agent.error_message || "Agent execution failed"}
                      </div>
                    </div>
                    
    <!-- Execution Log (expandable) -->
                    <% agent_log_entries = Map.get(@agent_logs, agent.id, []) %>
                    <div
                      :if={agent.status in [:running, :completed, :failed] and length(agent_log_entries) > 0}
                      class="mt-2"
                    >
                      <button
                        type="button"
                        phx-click="toggle_agent_log"
                        phx-value-agent={agent.id}
                        phx-target={@myself}
                        class="flex items-center text-xs text-gray-500 hover:text-gray-300 transition-colors"
                      >
                        <.icon
                          name={if @expanded_log == agent.id, do: "hero-chevron-down", else: "hero-chevron-right"}
                          class="w-3 h-3 mr-1"
                        /> Log ({length(agent_log_entries)} entries)
                      </button>

                      <div
                        :if={@expanded_log == agent.id}
                        class="mt-1 max-h-32 overflow-y-auto bg-gray-950 rounded border border-gray-800 p-2"
                      >
                        <%= for entry <- Enum.reverse(agent_log_entries) do %>
                          <div class="flex items-start gap-1.5 py-0.5 text-xs font-mono">
                            <span class={"flex-shrink-0 #{log_level_color(entry.level)}"}>
                              {log_level_icon(entry.level)}
                            </span>
                            <span class="text-gray-600 flex-shrink-0">
                              {Calendar.strftime(entry.timestamp, "%H:%M:%S")}
                            </span>
                            <span class="text-gray-300">
                              {entry.message}
                            </span>
                          </div>
                        <% end %>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Panel Footer -->
      <div class="p-4 bg-gray-900 border-t border-gray-800">
        <div class="flex items-center justify-between text-xs text-gray-400">
          <span>
            {@active_agents_count} active • {@completed_agents_count} completed
          </span>
          <button
            type="button"
            phx-click="clear_completed"
            phx-target={@myself}
            class="text-gray-400 hover:text-white transition-colors"
          >
            Clear completed
          </button>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  @spec update(assigns :: term(), socket :: Socket.t()) ::
          {:ok, Socket.t()}
  def update(%{agent_update: {:progress, agent_id, progress, message}} = _assigns, socket) do
    socket =
      socket
      |> update_agent_status(agent_id, :running, %{progress: progress, status_message: message})
      |> calculate_agent_counts()

    {:ok, socket}
  end

  def update(%{agent_update: {:completed, agent_id, results_count}} = _assigns, socket) do
    socket =
      socket
      |> update_agent_status(agent_id, :completed, %{results_count: results_count})
      |> calculate_agent_counts()

    {:ok, socket}
  end

  def update(%{agent_update: {:failed, agent_id, error_message}} = _assigns, socket) do
    socket =
      socket
      |> update_agent_status(agent_id, :failed, %{error_message: error_message})
      |> calculate_agent_counts()

    {:ok, socket}
  end

  def update(%{agent_update: {:log, agent_id, log_entry}} = _assigns, socket) do
    socket = append_agent_log(socket, agent_id, log_entry)
    {:ok, socket}
  end

  def update(assigns, socket) do
    socket =
      socket
      |> assign(assigns)
      |> assign_new(:panel_open?, fn -> false end)
      |> assign_new(:case_data, fn -> %{investigation_type: nil, subject_type: nil, keywords: []} end)
      |> assign_new(:active_agents, fn -> %{} end)
      |> assign_new(:agent_logs, fn -> %{} end)
      |> assign_new(:expanded_log, fn -> nil end)
      |> update_agent_recommendations()
      |> calculate_agent_counts()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(event :: String.t(), params :: map(), socket :: Socket.t()) ::
          {:noreply, Socket.t()}

  def handle_event("toggle_agent_panel", _params, socket) do
    {:noreply, assign(socket, :panel_open?, !socket.assigns.panel_open?)}
  end

  def handle_event("refresh_recommendations", _params, socket) do
    socket =
      socket
      |> update_agent_recommendations()
      |> calculate_agent_counts()

    {:noreply, socket}
  end

  def handle_event("run_agent", %{"agent" => agent_id}, socket) do
    # Start agent execution
    case start_agent_execution(socket.assigns.investigation_id, agent_id, socket.assigns.case_data) do
      {:ok, _execution_id} ->
        socket =
          socket
          |> update_agent_status(agent_id, :running, %{progress: 0})
          |> calculate_agent_counts()

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> update_agent_status(agent_id, :failed, %{error_message: to_string(reason)})
          |> calculate_agent_counts()

        {:noreply, socket}
    end
  end

  def handle_event("configure_agent", %{"agent" => agent_id}, socket) do
    # Send configuration event to parent LiveView
    send(self(), {:configure_agent, agent_id})
    {:noreply, socket}
  end

  def handle_event("toggle_agent_log", %{"agent" => agent_id}, socket) do
    expanded = if socket.assigns.expanded_log == agent_id, do: nil, else: agent_id
    {:noreply, assign(socket, :expanded_log, expanded)}
  end

  def handle_event("clear_completed", _params, socket) do
    socket =
      socket
      |> clear_completed_agents()
      |> update_agent_recommendations()
      |> calculate_agent_counts()

    {:noreply, socket}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp update_agent_recommendations(socket) do
    case_data = socket.assigns.case_data

    # Build investigation map matching AgentDiscovery.recommend_agents/2 API
    investigation = %{
      subject: Map.get(case_data, :subject, ""),
      subject_type: Map.get(case_data, :subject_type, :organization),
      type: Map.get(case_data, :investigation_type, "due_diligence"),
      findings: Map.get(case_data, :findings, []),
      priority: Map.get(case_data, :priority, :normal)
    }

    recommended_agents = AgentDiscovery.recommend_agents(investigation, limit: 15)

    # Normalize agent maps to have :id field (alias for :agent_id)
    recommended_agents =
      Enum.map(recommended_agents, fn agent ->
        Map.put_new(agent, :id, agent.agent_id)
      end)

    # Group agents by category
    agent_categories = [
      %{
        name: "Financial Intelligence",
        color: "#10B981",
        agents: Enum.filter(recommended_agents, &(&1.category == :financial))
      },
      %{
        name: "OSINT Collection",
        color: "#3B82F6",
        agents: Enum.filter(recommended_agents, &(&1.category == :osint))
      },
      %{
        name: "Investigation",
        color: "#6366F1",
        agents: Enum.filter(recommended_agents, &(&1.category == :investigation))
      },
      %{
        name: "Risk Assessment",
        color: "#EF4444",
        agents: Enum.filter(recommended_agents, &(&1.category == :risk))
      },
      %{
        name: "Security",
        color: "#DC2626",
        agents: Enum.filter(recommended_agents, &(&1.category == :security))
      },
      %{
        name: "Legal & Compliance",
        color: "#F59E0B",
        agents: Enum.filter(recommended_agents, &(&1.category == :legal))
      },
      %{
        name: "Technical Analysis",
        color: "#06B6D4",
        agents: Enum.filter(recommended_agents, &(&1.category == :technical))
      },
      %{
        name: "Coordination",
        color: "#8B5CF6",
        agents: Enum.filter(recommended_agents, &(&1.category == :coordination))
      }
    ]

    # Merge with current agent states
    agent_categories =
      Enum.map(agent_categories, fn category ->
        agents =
          Enum.map(category.agents, fn agent ->
            current_state = socket.assigns.active_agents[agent.id] || %{}

            Map.merge(agent, %{
              status: Map.get(current_state, :status, :idle),
              progress: Map.get(current_state, :progress),
              status_message: Map.get(current_state, :status_message),
              error_message: Map.get(current_state, :error_message),
              results_count: Map.get(current_state, :results_count)
            })
          end)

        Map.put(category, :agents, agents)
      end)

    assign(socket, :agent_categories, agent_categories)
  end

  defp calculate_agent_counts(socket) do
    all_agents = Enum.flat_map(socket.assigns.agent_categories, & &1.agents)

    active_count = Enum.count(all_agents, &(&1.status == :running))
    completed_count = Enum.count(all_agents, &(&1.status == :completed))

    socket
    |> assign(:active_agents_count, active_count)
    |> assign(:completed_agents_count, completed_count)
  end

  defp update_agent_status(socket, agent_id, status, additional_data) do
    current_state = socket.assigns.active_agents[agent_id] || %{}
    new_state = Map.merge(current_state, Map.put(additional_data, :status, status))

    active_agents = Map.put(socket.assigns.active_agents, agent_id, new_state)

    socket
    |> assign(:active_agents, active_agents)
    |> update_agent_recommendations()
  end

  defp append_agent_log(socket, agent_id, log_entry) do
    current_logs = socket.assigns.agent_logs[agent_id] || []
    # Keep last 20 log entries per agent
    updated_logs = Enum.take([log_entry | current_logs], 20)
    agent_logs = Map.put(socket.assigns.agent_logs, agent_id, updated_logs)
    assign(socket, :agent_logs, agent_logs)
  end

  defp clear_completed_agents(socket) do
    active_agents =
      socket.assigns.active_agents
      |> Enum.reject(fn {_id, state} -> Map.get(state, :status) == :completed end)
      |> Map.new()

    assign(socket, :active_agents, active_agents)
  end

  @spec start_agent_execution(String.t(), String.t(), map()) ::
          {:ok, String.t()} | {:error, String.t()}
  defp start_agent_execution(investigation_id, agent_id, case_data) do
    AgentExecutionTracker.execute(investigation_id, agent_id, case_data)
  end

  defp agent_status_color(:idle), do: "bg-gray-500"
  defp agent_status_color(:running), do: "bg-blue-500 animate-pulse"
  defp agent_status_color(:completed), do: "bg-green-500"
  defp agent_status_color(:failed), do: "bg-red-500"

  defp agent_button_classes(:idle) do
    "bg-blue-600 hover:bg-blue-700 text-white"
  end

  defp agent_button_classes(:running) do
    "bg-gray-600 text-gray-400 cursor-not-allowed"
  end

  defp agent_button_classes(:completed) do
    "bg-green-600 hover:bg-green-700 text-white"
  end

  defp agent_button_classes(:failed) do
    "bg-red-600 hover:bg-red-700 text-white"
  end

  defp agent_button_text(:idle), do: "Run Agent"
  defp agent_button_text(:running), do: "Running..."
  defp agent_button_text(:completed), do: "View Results"
  defp agent_button_text(:failed), do: "Retry"

  defp log_level_color(:info), do: "text-blue-400"
  defp log_level_color(:warning), do: "text-yellow-400"
  defp log_level_color(:error), do: "text-red-400"
  defp log_level_color(:success), do: "text-green-400"
  defp log_level_color(_), do: "text-gray-400"

  defp log_level_icon(:info), do: "i"
  defp log_level_icon(:warning), do: "!"
  defp log_level_icon(:error), do: "x"
  defp log_level_icon(:success), do: "+"
  defp log_level_icon(_), do: "-"
end
