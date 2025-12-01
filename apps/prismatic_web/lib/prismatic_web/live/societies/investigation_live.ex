defmodule PrismaticWeb.Societies.InvestigationLive do
  @moduledoc """
  Societies Investigation LiveView.

  Provides interface for managing society-based investigations including:
  - Investigation creation and management
  - Society member coordination
  - Investigation progress tracking
  - Result analysis and reporting
  - Resource allocation
  - Performance monitoring
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Helpers.MCPExecution

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => society_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to society investigation events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society_id}:investigations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:#{society_id}:progress")

      # Start periodic updates
      :timer.send_interval(3000, self(), :update_investigation_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Society Investigations")
      |> assign(:current_page, :societies)
      |> assign(:society_id, society_id)
      |> assign(:active_tab, "active")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:show_create_modal, false)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "active"
    investigation_id = params["investigation_id"]

    socket =
      socket
      |> assign(:active_tab, tab)
      |> assign(:selected_investigation_id, investigation_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_investigation", %{"investigation" => investigation_params}, socket) do
    # Use real MCP tool for investigation creation
    result =
      MCPExecution.execute_investigation_tool("investigation.create", %{
        subject: investigation_params["subject"] || investigation_params["title"],
        scope: investigation_params["scope"] || "Investigation for: #{investigation_params["title"]}",
        providers: investigation_params["providers"] || ["ares", "isir", "justice", "cuzk"]
      })

    socket =
      case result do
        {:ok, mcp_result} ->
          # Transform MCP result to UI format
          new_investigation = %{
            id: mcp_result.case_id,
            case_id: mcp_result.case_id,
            society_id: mcp_result.society_id,
            title: investigation_params["title"],
            type: investigation_params["type"],
            priority: investigation_params["priority"],
            status: :active,
            created_at: mcp_result.created_at,
            room_url: mcp_result.room_url,
            assigned_agents: [],
            progress: 0,
            # Flag to indicate this uses MCP backend
            mcp_integration: true
          }

          socket
          |> put_flash(:info, mcp_result.ui_message || "Investigation created: #{mcp_result.case_id}")
          |> assign(:show_create_modal, false)
          |> assign(:mcp_result, mcp_result)
          |> update(:active_investigations, fn investigations -> [new_investigation | investigations] end)

        {:error, reason} ->
          socket
          |> put_flash(:error, "Investigation creation failed: #{reason}")
          |> assign(:mcp_error, reason)

          # Keep modal open for retry
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_investigation", %{"investigation_id" => investigation_id}, socket) do
    {:noreply, push_patch(socket, to: "/societies/#{socket.assigns.society_id}/investigations/#{investigation_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_investigation_metrics, socket) do
    socket =
      socket
      |> update_investigation_progress()
      |> update_society_metrics()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:societies}
          current_path={"/societies/#{@society_id}/investigations"}
          page_title="Society Investigations"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"🔍 Investigations: #{@society_data.name}"}
          subtitle="Manage and monitor society-based investigations"
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <.investigations_content {assigns} />
        <% end %>
      </div>
      
    <!-- Create Investigation Modal -->
      <%= if @show_create_modal do %>
        <.create_investigation_modal {assigns} />
      <% end %>
    </div>
    """
  end

  # Content Components

  defp investigations_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Investigations Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Society Investigations
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Collaborative investigations managed by this society
            </p>
          </div>
          <button
            phx-click="show_create_modal"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Investigation
          </button>
        </div>
        
    <!-- Investigation Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.investigation_stat_card
            title="Active"
            value={@active_investigations_count}
            icon="🔄"
            color="blue"
          />
          <.investigation_stat_card
            title="Completed"
            value={@completed_investigations}
            icon="✅"
            color="green"
          />
          <.investigation_stat_card
            title="Society Members"
            value={@society_members_count}
            icon="👥"
            color="purple"
          />
          <.investigation_stat_card
            title="Success Rate"
            value={"#{@success_rate}%"}
            icon="📈"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Active Investigations -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Active Investigations</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@active_investigations) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No active investigations</p>
                <p class="text-sm">Create a new investigation to get started</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for investigation <- @active_investigations do %>
                <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                  <div class="flex items-center justify-between mb-3">
                    <div>
                      <h5 class="text-sm font-medium text-gray-900 dark:text-white">
                        {investigation.title}
                      </h5>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        ID: {investigation.id} • Type: {investigation.type} • Priority: {investigation.priority}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        Created: {format_timestamp(investigation.created_at)} •
                        Agents: {length(investigation.assigned_agents)}
                      </p>
                    </div>
                    <div class="flex items-center space-x-2">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                        {investigation.status |> to_string() |> String.upcase()}
                      </span>
                      <button
                        phx-click="view_investigation"
                        phx-value-investigation_id={investigation.id}
                        class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400 dark:hover:text-indigo-300 text-sm"
                      >
                        View
                      </button>
                    </div>
                  </div>
                  
    <!-- Progress Bar -->
                  <div class="mb-2">
                    <div class="flex items-center justify-between text-sm mb-1">
                      <span class="text-gray-600 dark:text-gray-400">Progress</span>
                      <span class="font-medium text-gray-900 dark:text-white">
                        {investigation.progress}%
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                      <div
                        class="bg-gradient-to-r from-blue-500 to-indigo-600 h-2 rounded-full transition-all duration-500"
                        style={"width: #{investigation.progress}%"}
                      >
                      </div>
                    </div>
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

  # Modal Components

  defp create_investigation_modal(assigns) do
    ~H"""
    <div
      class="fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          <div class="p-6">
            <div class="flex items-center justify-between mb-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Create New Investigation
              </h3>
              <button
                phx-click="hide_create_modal"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
              </button>
            </div>
            <form phx-submit="create_investigation">
              <div class="space-y-4">
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Investigation Title
                  </label>
                  <input
                    type="text"
                    name="investigation[title]"
                    required
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                    placeholder="e.g., Corporate Network Analysis"
                  />
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Investigation Type
                  </label>
                  <select
                    name="investigation[type]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="osint">OSINT Investigation</option>
                    <option value="financial">Financial Analysis</option>
                    <option value="legal">Legal Research</option>
                    <option value="technical">Technical Analysis</option>
                  </select>
                </div>
                <div>
                  <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Priority
                  </label>
                  <select
                    name="investigation[priority]"
                    class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                  >
                    <option value="low">Low</option>
                    <option value="medium" selected>Medium</option>
                    <option value="high">High</option>
                    <option value="critical">Critical</option>
                  </select>
                </div>
                <div class="flex justify-end space-x-3">
                  <button
                    type="button"
                    phx-click="hide_create_modal"
                    class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
                  >
                    Create Investigation
                  </button>
                </div>
              </div>
            </form>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_society_data()
    |> load_investigations()
    |> load_investigation_metrics()
  end

  defp load_society_data(socket) do
    # Mock society data
    society_data = %{
      id: socket.assigns.society_id,
      name: "OSINT Analysis Society",
      description: "Specialized society for OSINT investigations",
      member_count: 8,
      status: :active
    }

    assign(socket, :society_data, society_data)
  end

  defp load_investigations(socket) do
    active_investigations = [
      %{
        id: "inv_001",
        title: "Corporate Network Analysis",
        type: "osint",
        priority: "high",
        status: :active,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
        assigned_agents: ["agent_001", "agent_002"],
        progress: 65
      },
      %{
        id: "inv_002",
        title: "Financial Due Diligence",
        type: "financial",
        priority: "medium",
        status: :active,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-7200, :second),
        assigned_agents: ["agent_003"],
        progress: 30
      }
    ]

    socket
    |> assign(:active_investigations, active_investigations)
    |> assign(:active_investigations_count, length(active_investigations))
  end

  defp load_investigation_metrics(socket) do
    socket
    |> assign(:completed_investigations, 12)
    |> assign(:society_members_count, 8)
    |> assign(:success_rate, 87.5)
  end

  defp update_investigation_progress(socket) do
    # Update progress for active investigations
    updated_investigations =
      Enum.map(socket.assigns.active_investigations, fn investigation ->
        if investigation.status == :active do
          new_progress = min(100, investigation.progress + :rand.uniform(5))
          %{investigation | progress: new_progress}
        else
          investigation
        end
      end)

    assign(socket, :active_investigations, updated_investigations)
  end

  defp update_society_metrics(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp investigation_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
