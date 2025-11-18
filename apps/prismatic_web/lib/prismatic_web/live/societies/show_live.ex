defmodule PrismaticWeb.Societies.ShowLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias Prismatic.Societies
  alias Prismatic.Societies.Events
  alias PrismaticWeb.Helpers.MCPExecution

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => id}, _session, socket) do
    # Get society with proper error handling
    # Note: Societies.get_society/1 returns {:ok, society} | {:error, :not_found}
    result =
      try do
        Societies.get_society(id)
      rescue
        error ->
          require Logger

          Logger.error("Failed to get society '#{id}': #{inspect(error)}")
          {:error, :database_error}
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while getting society '#{id}': #{inspect(reason)}")
          {:error, :database_error}

        kind, reason ->
          require Logger

          Logger.error("Unexpected error getting society '#{id}': #{inspect(kind)} - #{inspect(reason)}")
          {:error, :database_error}
      end

    case result do
      {:ok, society} ->
        if connected?(socket) do
          Events.subscribe_society(society.id)
        end

        # Load additional data with error handling
        members = safe_load_society_data(fn -> Societies.list_society_members(society.id) end, [])
        tasks = safe_load_society_data(fn -> Societies.list_society_tasks(society.id) end, [])
        runs = safe_load_society_data(fn -> Societies.list_society_runs(society.id) end, [])
        artifacts = safe_load_society_data(fn -> Societies.list_society_artifacts(society.id) end, [])

        socket =
          socket
          |> assign(:society, society)
          |> assign(:members, members)
          |> assign(:tasks, tasks)
          |> assign(:runs, runs)
          |> assign(:artifacts, artifacts)
          |> assign(:active_tab, "overview")
          |> assign(:page_title, "Society: #{society.name}")

        {:ok, socket}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Society not found")
         |> push_navigate(to: ~p"/societies")}

      {:error, :database_error} ->
        {:ok,
         socket
         |> put_flash(:error, "Unable to load society data. Database may not be available.")
         |> push_navigate(to: ~p"/societies")}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_investigation", %{"topic" => topic}, socket) do
    case Societies.start_investigation(socket.assigns.society.id, %{topic: topic}) do
      {:ok, run} ->
        socket =
          socket
          |> assign(:runs, [run | socket.assigns.runs])
          |> put_flash(:info, "Investigation started: #{topic}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start investigation: #{reason}")}
    end
  end

  ## Agent Management Event Handlers (MCP Integration)

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("add_agent", %{"agent" => agent_params}, socket) do
    result =
      MCPExecution.execute_society_tool("society.agents.add", %{
        society_id: socket.assigns.society.id,
        agent_spec: %{
          agent_name: agent_params["name"],
          role: agent_params["role"],
          capabilities: String.split(agent_params["capabilities"] || "", ",")
        }
      })

    socket =
      case result do
        {:ok, mcp_result} ->
          socket
          |> put_flash(:info, mcp_result.message || "Agent added successfully")
          |> assign(:mcp_result, mcp_result)
          |> refresh_agents()

        {:error, reason} ->
          socket
          |> put_flash(:error, "Failed to add agent: #{reason}")
          |> assign(:mcp_error, reason)
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("remove_agent", %{"agent_name" => agent_name}, socket) do
    result =
      MCPExecution.execute_society_tool("society.agents.remove", %{
        society_id: socket.assigns.society.id,
        agent_name: agent_name
      })

    socket =
      case result do
        {:ok, mcp_result} ->
          socket
          |> put_flash(:info, mcp_result.message || "Agent removed successfully")
          |> assign(:mcp_result, mcp_result)
          |> refresh_agents()

        {:error, reason} ->
          socket
          |> put_flash(:error, "Failed to remove agent: #{reason}")
          |> assign(:mcp_error, reason)
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_agents", _params, socket) do
    {:noreply, refresh_agents(socket)}
  end

  @impl true
  def handle_info({:society_event, event}, socket) do
    socket =
      case event.type do
        :member_added ->
          assign(socket, :members, Societies.list_society_members(socket.assigns.society.id))

        :member_removed ->
          assign(socket, :members, Societies.list_society_members(socket.assigns.society.id))

        :investigation_started ->
          assign(socket, :runs, Societies.list_society_runs(socket.assigns.society.id))

        :investigation_completed ->
          socket
          |> assign(:runs, Societies.list_society_runs(socket.assigns.society.id))
          |> assign(:artifacts, Societies.list_society_artifacts(socket.assigns.society.id))

        _ ->
          socket
      end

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
              <.link
                navigate={~p"/societies"}
                class="text-blue-600 hover:text-blue-700 dark:text-blue-400 font-medium mb-2 inline-block"
              >
                ← Back to Societies
              </.link>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                {@society.name}
              </h1>
              <p class="mt-2 text-gray-600 dark:text-gray-300">
                {String.capitalize(to_string(@society.kind))} society • {String.capitalize(to_string(@society.status))}
              </p>
            </div>
            <div class="flex space-x-3">
              <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{status_color(@society.status)}"}>
                {String.capitalize(to_string(@society.status))}
              </span>
              <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{kind_color(@society.kind)}"}>
                {String.capitalize(to_string(@society.kind))}
              </span>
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
              phx-value-tab="members"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "members", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Members ({length(@members)})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="investigations"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "investigations", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Investigations ({length(@runs)})
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="artifacts"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @active_tab == "artifacts", do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"}"}
            >
              Artifacts ({length(@artifacts)})
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab society={@society} members={@members} runs={@runs} />
          <% "members" -> %>
            <.members_tab members={@members} society={@society} />
          <% "investigations" -> %>
            <.investigations_tab runs={@runs} society={@society} />
          <% "artifacts" -> %>
            <.artifacts_tab artifacts={@artifacts} society={@society} />
        <% end %>
      </div>
    </div>
    """
  end

  defp overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Main Info -->
      <div class="lg:col-span-2 space-y-6">
        <!-- Society Details -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Society Details
          </h2>
          <dl class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Name</dt>
              <dd class="text-gray-900 dark:text-white">{@society.name}</dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Slug</dt>
              <dd class="text-gray-900 dark:text-white font-mono">{@society.slug}</dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Kind</dt>
              <dd class="text-gray-900 dark:text-white">
                {String.capitalize(to_string(@society.kind))}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Status</dt>
              <dd class="text-gray-900 dark:text-white">
                {String.capitalize(to_string(@society.status))}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Created</dt>
              <dd class="text-gray-900 dark:text-white">
                {Calendar.strftime(@society.inserted_at, "%Y-%m-%d %H:%M")}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Updated</dt>
              <dd class="text-gray-900 dark:text-white">
                {Calendar.strftime(@society.updated_at, "%Y-%m-%d %H:%M")}
              </dd>
            </div>
          </dl>
        </div>
        
    <!-- Recent Activity -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Recent Activity
          </h2>
          <div class="space-y-3">
            <%= for run <- Enum.take(@runs, 5) do %>
              <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div>
                  <div class="font-medium text-gray-900 dark:text-white">{run.topic}</div>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    {String.capitalize(to_string(run.status))} • {Calendar.strftime(
                      run.inserted_at,
                      "%m/%d %H:%M"
                    )}
                  </div>
                </div>
                <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{run_status_color(run.status)}"}>
                  {String.capitalize(to_string(run.status))}
                </span>
              </div>
            <% end %>
            <%= if @runs == [] do %>
              <div class="text-center text-gray-500 dark:text-gray-400 py-8">
                <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-3 opacity-50" />
                <p>No investigations yet</p>
                <p class="text-sm mt-1">Start your first investigation below</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Sidebar -->
      <div class="space-y-6">
        <!-- Quick Actions -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Quick Actions
          </h3>
          <div class="space-y-3">
            <.form for={%{}} as={:investigation} phx-submit="start_investigation" class="space-y-3">
              <input
                type="text"
                name="topic"
                placeholder="Investigation topic..."
                class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                required
              />
              <button
                type="submit"
                class="w-full bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
              >
                Start Investigation
              </button>
            </.form>
          </div>
        </div>
        
    <!-- Stats -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Statistics
          </h3>
          <div class="space-y-3">
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-300">Members</span>
              <span class="text-sm font-medium text-gray-900 dark:text-white">
                {length(@members)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-300">Investigations</span>
              <span class="text-sm font-medium text-gray-900 dark:text-white">{length(@runs)}</span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-300">Artifacts</span>
              <span class="text-sm font-medium text-gray-900 dark:text-white">
                {length(@artifacts)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-600 dark:text-gray-300">Success Rate</span>
              <span class="text-sm font-medium text-green-600">
                {calculate_success_rate(@runs)}%
              </span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp members_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Add Agent Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Add New Agent (MCP Integration)
        </h2>
        <.form for={%{}} as={:agent} phx-submit="add_agent" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <label
                for="agent_name"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Agent Name
              </label>
              <input
                type="text"
                name="agent[name]"
                id="agent_name"
                placeholder="e.g., Strategic Analyst"
                class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                required
              />
            </div>
            <div>
              <label
                for="agent_role"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Role
              </label>
              <select
                name="agent[role]"
                id="agent_role"
                class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                required
              >
                <option value="">Select Role</option>
                <option value="analyst">OSINT Analyst</option>
                <option value="investigator">Investigator</option>
                <option value="coordinator">Coordinator</option>
                <option value="specialist">Domain Specialist</option>
                <option value="researcher">Researcher</option>
              </select>
            </div>
            <div>
              <label
                for="agent_capabilities"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Capabilities (comma-separated)
              </label>
              <input
                type="text"
                name="agent[capabilities]"
                id="agent_capabilities"
                placeholder="e.g., data_analysis,web_scraping,report_generation"
                class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
          </div>
          <div class="flex justify-end space-x-3">
            <button
              type="button"
              phx-click="refresh_agents"
              class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
            >
              Refresh Agents
            </button>
            <button
              type="submit"
              class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 border border-transparent rounded-md shadow-sm hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
            >
              Add Agent via MCP
            </button>
          </div>
        </.form>
      </div>
      
    <!-- Current Agents List -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Society Agents ({length(@members)})
          </h2>
          <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
            MCP Integrated
          </span>
        </div>

        <%= if Enum.empty?(@members) do %>
          <div class="text-center text-gray-500 dark:text-gray-400 py-8">
            <.icon name="hero-users" class="w-16 h-16 mx-auto mb-4 opacity-50" />
            <h3 class="text-lg font-medium mb-2">No agents assigned</h3>
            <p>Add agents to this society using the form above</p>
          </div>
        <% else %>
          <div class="space-y-3">
            <%= for agent <- @members do %>
              <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div class="flex items-center space-x-4">
                  <div class="w-10 h-10 bg-indigo-100 dark:bg-indigo-900 rounded-full flex items-center justify-center">
                    <.icon name="hero-user" class="w-5 h-5 text-indigo-600 dark:text-indigo-400" />
                  </div>
                  <div>
                    <div class="font-medium text-gray-900 dark:text-white">
                      {agent.agent_name || agent.name}
                    </div>
                    <div class="text-sm text-gray-600 dark:text-gray-300">
                      Role: {agent.role} • Capabilities: {Enum.join(agent.capabilities || [], ", ")}
                    </div>
                    <%= if agent.status do %>
                      <div class="text-xs text-gray-500 dark:text-gray-400">
                        Status: {agent.status} • Health: {agent.health || "unknown"}
                      </div>
                    <% end %>
                  </div>
                </div>
                <div class="flex items-center space-x-2">
                  <%= if agent.mcp_integration do %>
                    <span class="inline-flex items-center px-2 py-1 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                      MCP
                    </span>
                  <% end %>
                  <button
                    phx-click="remove_agent"
                    phx-value-agent-name={agent.agent_name || agent.name}
                    phx-confirm="Are you sure you want to remove this agent?"
                    class="text-red-600 hover:text-red-800 dark:text-red-400 dark:hover:text-red-300"
                  >
                    <.icon name="hero-trash" class="w-4 h-4" />
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp investigations_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
        Investigation Runs
      </h2>
      <div class="space-y-3">
        <%= for run <- @runs do %>
          <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
            <div>
              <div class="font-medium text-gray-900 dark:text-white">{run.topic}</div>
              <div class="text-sm text-gray-600 dark:text-gray-300">
                {String.capitalize(to_string(run.status))} • {Calendar.strftime(
                  run.inserted_at,
                  "%m/%d %H:%M"
                )}
              </div>
            </div>
            <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{run_status_color(run.status)}"}>
              {String.capitalize(to_string(run.status))}
            </span>
          </div>
        <% end %>
        <%= if @runs == [] do %>
          <div class="text-center text-gray-500 dark:text-gray-400 py-8">
            <.icon name="hero-document-magnifying-glass" class="w-16 h-16 mx-auto mb-4 opacity-50" />
            <h3 class="text-lg font-medium mb-2">No investigations yet</h3>
            <p>Start the first investigation for this society</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp artifacts_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
        Investigation Artifacts
      </h2>
      <div class="text-center text-gray-500 dark:text-gray-400 py-8">
        <.icon name="hero-document-arrow-down" class="w-16 h-16 mx-auto mb-4 opacity-50" />
        <h3 class="text-lg font-medium mb-2">No artifacts yet</h3>
        <p>Artifacts will appear here when investigations complete</p>
      </div>
    </div>
    """
  end

  # Helper functions
  defp status_color(:active), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_color(:idle), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
  defp status_color(:error), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp kind_color(:osint), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp kind_color(:threat), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp kind_color(:compliance), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp kind_color(:custom), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp kind_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp run_status_color(:running), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp run_status_color(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp run_status_color(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp run_status_color(:queued), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp run_status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp calculate_success_rate([]), do: 0

  defp calculate_success_rate(runs) do
    completed = Enum.count(runs, &(&1.status == :completed))
    total = length(runs)
    round(completed / total * 100)
  end

  # Helper function to safely load society data with error handling
  defp safe_load_society_data(load_fn, default_value) do
    load_fn.()
  rescue
    error ->
      require Logger

      Logger.error("Failed to load society data: #{inspect(error)}")
      default_value
  catch
    :exit, reason ->
      require Logger

      Logger.error("Database connection failed while loading society data: #{inspect(reason)}")
      default_value

    kind, reason ->
      require Logger

      Logger.error("Unexpected error loading society data: #{inspect(kind)} - #{inspect(reason)}")
      default_value
  end

  # Helper function to refresh agents using MCP tools
  defp refresh_agents(socket) do
    result =
      MCPExecution.execute_society_tool("society.agents.list", %{
        society_id: socket.assigns.society.id
      })

    case result do
      {:ok, mcp_result} ->
        # Transform MCP agent data for UI
        agents =
          Enum.map(mcp_result.agents || [], fn agent ->
            Map.put(agent, :mcp_integration, true)
          end)

        assign(socket, :members, agents)

      {:error, reason} ->
        require Logger

        Logger.warning("Failed to refresh agents via MCP: #{inspect(reason)}")

        # Fall back to local data loading
        members =
          safe_load_society_data(
            fn ->
              Societies.list_society_members(socket.assigns.society.id)
            end,
            []
          )

        assign(socket, :members, members)
    end
  end
end
