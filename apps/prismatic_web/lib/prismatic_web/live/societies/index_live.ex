defmodule PrismaticWeb.Societies.IndexLive do
  @moduledoc """
  LiveView for the Societies index page.

  Displays a comprehensive list of all societies with filtering, search,
  and management capabilities. Provides real-time updates via PubSub
  and allows creating new societies through a modal interface.

  ## Features

  - Real-time society list with live updates
  - Search and filtering by type, status, name
  - Create new society modal with form validation
  - Society cards with status indicators and metrics
  - Quick actions: start/stop runtime, view details
  - Responsive design with Flowbite components

  """

  use PrismaticWeb, :live_view

  alias Prismatic.Societies
  alias Prismatic.Societies.Events
  alias Prismatic.Societies.Schema.Society
  alias PrismaticWeb.Helpers.MCPExecution

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to society events for real-time updates
      Events.subscribe_global()
      Events.subscribe_runtime()
    end

    socket =
      socket
      |> assign(:page_title, "Agent Societies")
      |> assign(:current_page, :societies)
      |> assign(:societies, [])
      |> assign(:filtered_societies, [])
      |> assign(:search_query, "")
      |> assign(:status_filter, "all")
      |> assign(:type_filter, "all")
      |> assign(:show_create_modal, false)
      |> assign(:form, to_form(%{}, as: :society))
      |> assign(:stats, %{})
      |> load_societies()
      |> load_stats()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> filter_societies()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:status_filter, status)
      |> filter_societies()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    socket =
      socket
      |> assign(:type_filter, type)
      |> filter_societies()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_modal", _params, socket) do
    form = to_form(%{}, as: :society)

    socket =
      socket
      |> assign(:show_create_modal, true)
      |> assign(:form, form)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_create_modal, false)
      |> assign(:form, to_form(%{}, as: :society))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_society", %{"society" => society_params}, socket) do
    changeset =
      %Society{}
      |> Society.changeset(society_params)
      |> Map.put(:action, :validate)

    form = to_form(changeset, as: :society)

    {:noreply, assign(socket, :form, form)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_society", %{"society" => society_params}, socket) do
    # Generate unique case ID for the society
    case_id = PrismaticStorage.Core.DeterministicIds.case_id(society_params)

    # Use real MCP tool for society creation
    result =
      MCPExecution.execute_society_tool("society.create", %{
        case_id: case_id,
        name: society_params["name"],
        type: society_params["type"] || "osint",
        # Will be added later via agent management UI
        agents: [],
        configuration: society_params
      })

    socket =
      case result do
        {:ok, mcp_result} ->
          # MCP tool succeeded - also create local database record for UI
          fallback_result =
            Societies.create_society(
              Map.merge(society_params, %{
                "case_id" => mcp_result.case_id,
                "society_id" => mcp_result.society_id,
                "room_url" => mcp_result.room_url,
                "mcp_integration" => true
              })
            )

          case fallback_result do
            {:ok, _society} ->
              socket
              |> assign(:show_create_modal, false)
              |> assign(:form, to_form(%{}, as: :society))
              |> assign(:mcp_result, mcp_result)
              |> put_flash(:info, mcp_result.ui_message || "Society '#{society_params["name"]}' created successfully")
              |> load_societies()
              |> load_stats()

            {:error, changeset} ->
              # Local DB creation failed but MCP succeeded - show warning
              form = to_form(changeset, as: :society)

              socket
              |> assign(:form, form)
              |> put_flash(:warning, "Society created in backend but local sync failed. Please refresh.")
          end

        {:error, reason} ->
          # MCP tool failed - fall back to direct creation for backward compatibility
          case Societies.create_society(society_params) do
            {:ok, society} ->
              socket
              |> assign(:show_create_modal, false)
              |> assign(:form, to_form(%{}, as: :society))
              |> put_flash(:info, "Society '#{society.name}' created successfully (local mode)")
              |> load_societies()
              |> load_stats()

            {:error, changeset} ->
              form = to_form(changeset, as: :society)

              socket
              |> assign(:form, form)
              |> put_flash(:error, "Society creation failed: #{reason}")
          end
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_runtime", %{"society-id" => society_id}, socket) do
    case Societies.start_runtime(society_id) do
      {:ok, _pid} ->
        socket =
          socket
          |> put_flash(:info, "Runtime started for society")
          |> load_societies()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to start runtime: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_runtime", %{"society-id" => society_id}, socket) do
    Societies.stop_runtime(society_id)

    socket =
      socket
      |> put_flash(:info, "Runtime stopped for society")
      |> load_societies()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> load_societies()
      |> load_stats()
      |> put_flash(:info, "Societies refreshed")

    {:noreply, socket}
  end

  ## PubSub Event Handlers

  @impl true
  def handle_info({:society_created, _society}, socket) do
    socket =
      socket
      |> load_societies()
      |> load_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_updated, _society}, socket) do
    socket =
      socket
      |> load_societies()
      |> load_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:society_deleted, _society}, socket) do
    socket =
      socket
      |> load_societies()
      |> load_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:coordinator_started, _society_id, _pid}, socket) do
    {:noreply, load_societies(socket)}
  end

  @impl true
  def handle_info({:coordinator_stopped, _society_id}, socket) do
    {:noreply, load_societies(socket)}
  end

  ## Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <%!-- Breadcrumbs --%>
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:societies}
          current_path="/societies"
          page_title="Agent Societies"
        /> --%>
      </div>

      <%!-- Page Header --%>
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <div class="min-w-0 flex-1">
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              🤝 Agent Societies
            </h1>
            <p class="mt-2 text-gray-600 dark:text-gray-400">
              Coordinate multi-agent operations and collaborative intelligence workflows
            </p>
          </div>
          <div class="mt-4 flex md:ml-4 md:mt-0 space-x-3">
            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
            </button>
            <button
              phx-click="show_create_modal"
              class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
            >
              <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Society
            </button>
          </div>
        </div>
      </div>
      
    <!-- Statistics Cards -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-8">
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-user-group" class="h-6 w-6 text-gray-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Total Societies
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {Map.get(@stats, :total_societies, 0)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-play" class="h-6 w-6 text-green-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Active Societies
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {Map.get(@stats, :active_societies, 0)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-clipboard-document-list" class="h-6 w-6 text-blue-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Total Tasks
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {get_in(@stats, [:task_stats, :total]) || 0}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-users" class="h-6 w-6 text-purple-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Total Members
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {get_in(@stats, [:member_stats, :total]) || 0}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Filters and Search -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <!-- Search -->
            <div>
              <label
                for="search"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Search Societies
              </label>
              <form phx-change="search" id="search-form">
                <input
                  name="search[query]"
                  type="text"
                  placeholder="Search by name or description..."
                  value={@search_query}
                  class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </form>
            </div>
            
    <!-- Status Filter -->
            <div>
              <label
                for="status-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Status
              </label>
              <select
                id="status-filter"
                phx-change="filter_status"
                class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="all" selected={@status_filter == "all"}>All Status</option>
                <option value="active" selected={@status_filter == "active"}>Active</option>
                <option value="idle" selected={@status_filter == "idle"}>Idle</option>
                <option value="created" selected={@status_filter == "created"}>Created</option>
                <option value="paused" selected={@status_filter == "paused"}>Paused</option>
              </select>
            </div>
            
    <!-- Type Filter -->
            <div>
              <label
                for="type-filter"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                Type
              </label>
              <select
                id="type-filter"
                phx-change="filter_type"
                class="w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="all" selected={@type_filter == "all"}>All Types</option>
                <option value="osint" selected={@type_filter == "osint"}>OSINT</option>
                <option value="threat" selected={@type_filter == "threat"}>Threat Analysis</option>
                <option value="compliance" selected={@type_filter == "compliance"}>Compliance</option>
                <option value="custom" selected={@type_filter == "custom"}>Custom</option>
              </select>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Societies Grid -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <%= if Enum.empty?(@filtered_societies) do %>
          <div class="text-center py-12">
            <.icon name="hero-user-group" class="mx-auto h-12 w-12 text-gray-400" />
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">No societies found</h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              <%= if @search_query != "" or @status_filter != "all" or @type_filter != "all" do %>
                Try adjusting your filters or search query.
              <% else %>
                Get started by creating your first society.
              <% end %>
            </p>
            <%= if @search_query == "" and @status_filter == "all" and @type_filter == "all" do %>
              <div class="mt-6">
                <button
                  phx-click="show_create_modal"
                  class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                >
                  <.icon name="hero-plus" class="w-4 h-4 mr-2" /> Create Society
                </button>
              </div>
            <% end %>
          </div>
        <% else %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for society <- @filtered_societies do %>
              <.society_card society={society} />
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Create Society Modal -->
      <%= if @show_create_modal do %>
        <div
          class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50"
          phx-click="hide_create_modal"
        >
          <div
            class="relative top-20 mx-auto p-5 border w-96 shadow-lg rounded-md bg-white dark:bg-gray-800"
            phx-click-away="hide_create_modal"
          >
            <div class="mt-3">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Create New Society</h3>
                <button
                  phx-click="hide_create_modal"
                  class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                >
                  <.icon name="hero-x-mark" class="w-6 h-6" />
                </button>
              </div>

              <.form
                for={@form}
                phx-submit="create_society"
                phx-change="validate_society"
                id="create-society-form"
                class="space-y-4"
              >
                <div>
                  <.input
                    field={@form[:name]}
                    type="text"
                    label="Society Name"
                    placeholder="e.g., OSINT Alpha Team"
                    required
                  />
                </div>

                <div>
                  <.input
                    field={@form[:type]}
                    type="select"
                    label="Society Type"
                    options={[
                      {"OSINT Investigation", "osint"},
                      {"Threat Analysis", "threat"},
                      {"Compliance Monitoring", "compliance"},
                      {"Custom", "custom"}
                    ]}
                    required
                  />
                </div>

                <div>
                  <.input
                    field={@form[:description]}
                    type="textarea"
                    label="Description"
                    placeholder="Describe the society's purpose and goals..."
                    rows="3"
                  />
                </div>

                <div class="flex justify-end space-x-3 pt-4">
                  <button
                    type="button"
                    phx-click="hide_create_modal"
                    class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md shadow-sm hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 border border-transparent rounded-md shadow-sm hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                  >
                    Create Society
                  </button>
                </div>
              </.form>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  ## Society Card Component

  defp society_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg hover:shadow-lg transition-shadow duration-200">
      <div class="p-6">
        <div class="flex items-center justify-between mb-4">
          <div class="flex items-center">
            <div class={[
              "flex-shrink-0 w-10 h-10 rounded-lg flex items-center justify-center",
              society_type_bg_class(@society.type)
            ]}>
              <span class="text-lg">{society_type_icon(@society.type)}</span>
            </div>
            <div class="ml-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                {@society.name}
              </h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                {String.capitalize(to_string(@society.type))} Society
              </p>
            </div>
          </div>
          <.society_status_badge status={@society.status} />
        </div>

        <%= if @society.description do %>
          <p class="text-sm text-gray-600 dark:text-gray-300 mb-4 line-clamp-2">
            {@society.description}
          </p>
        <% end %>
        
    <!-- Metrics -->
        <div class="grid grid-cols-3 gap-4 mb-4">
          <div class="text-center">
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {@society.total_tasks}
            </div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Tasks</div>
          </div>
          <div class="text-center">
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {get_member_count(@society)}
            </div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Members</div>
          </div>
          <div class="text-center">
            <div class="text-lg font-semibold text-gray-900 dark:text-white">
              {@society.completed_tasks}
            </div>
            <div class="text-xs text-gray-500 dark:text-gray-400">Completed</div>
          </div>
        </div>
        
    <!-- Actions -->
        <div class="flex space-x-2">
          <.link
            navigate={~p"/societies/#{@society.id}"}
            class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-gray-300 shadow-sm text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
          >
            <.icon name="hero-eye" class="w-4 h-4 mr-1" /> View
          </.link>

          <%= if runtime_running?(@society.id) do %>
            <button
              phx-click="stop_runtime"
              phx-value-society-id={@society.id}
              class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-red-300 shadow-sm text-sm font-medium rounded-md text-red-700 bg-red-50 hover:bg-red-100 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500 dark:bg-red-900 dark:text-red-300 dark:border-red-700 dark:hover:bg-red-800"
            >
              <.icon name="hero-stop" class="w-4 h-4 mr-1" /> Stop
            </button>
          <% else %>
            <button
              phx-click="start_runtime"
              phx-value-society-id={@society.id}
              class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-green-300 shadow-sm text-sm font-medium rounded-md text-green-700 bg-green-50 hover:bg-green-100 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500 dark:bg-green-900 dark:text-green-300 dark:border-green-700 dark:hover:bg-green-800"
            >
              <.icon name="hero-play" class="w-4 h-4 mr-1" /> Start
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  ## Private Helpers

  defp load_societies(socket) do
    societies =
      try do
        Societies.list_societies()
      rescue
        error ->
          require Logger

          Logger.error("Failed to load societies: #{inspect(error)}")
          []
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while loading societies: #{inspect(reason)}")
          []

        kind, reason ->
          require Logger

          Logger.error("Unexpected error loading societies: #{inspect(kind)} - #{inspect(reason)}")
          []
      end

    socket = assign(socket, :societies, societies)

    socket =
      if Enum.empty?(societies) do
        put_flash(socket, :error, "Unable to load societies. Database tables may not be initialized.")
      else
        socket
      end

    filter_societies(socket)
  end

  defp load_stats(socket) do
    stats =
      try do
        Societies.get_stats()
      rescue
        error ->
          require Logger

          Logger.error("Failed to load societies stats: #{inspect(error)}")

          %{
            total_societies: 0,
            active_societies: 0,
            task_stats: %{total: 0},
            member_stats: %{total: 0}
          }
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while loading societies stats: #{inspect(reason)}")

          %{
            total_societies: 0,
            active_societies: 0,
            task_stats: %{total: 0},
            member_stats: %{total: 0}
          }

        kind, reason ->
          require Logger

          Logger.error("Unexpected error loading societies stats: #{inspect(kind)} - #{inspect(reason)}")

          %{
            total_societies: 0,
            active_societies: 0,
            task_stats: %{total: 0},
            member_stats: %{total: 0}
          }
      end

    assign(socket, :stats, stats)
  end

  defp filter_societies(socket) do
    filtered =
      socket.assigns.societies
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_status(socket.assigns.status_filter)
      |> filter_by_type(socket.assigns.type_filter)

    assign(socket, :filtered_societies, filtered)
  end

  defp filter_by_search(societies, ""), do: societies

  defp filter_by_search(societies, query) do
    query_lower = String.downcase(query)

    Enum.filter(societies, fn society ->
      String.contains?(String.downcase(society.name), query_lower) or
        String.contains?(String.downcase(society.description || ""), query_lower)
    end)
  end

  defp filter_by_status(societies, "all"), do: societies

  defp filter_by_status(societies, status) do
    Enum.filter(societies, &(to_string(&1.status) == status))
  end

  defp filter_by_type(societies, "all"), do: societies

  defp filter_by_type(societies, type) do
    Enum.filter(societies, &(to_string(&1.type) == type))
  end

  defp society_type_icon(:osint), do: "🔍"
  defp society_type_icon(:threat), do: "🛡️"
  defp society_type_icon(:compliance), do: "📋"
  defp society_type_icon(:custom), do: "⚙️"
  defp society_type_icon(_), do: "🤝"

  defp society_type_bg_class(:osint), do: "bg-blue-100 dark:bg-blue-900"
  defp society_type_bg_class(:threat), do: "bg-red-100 dark:bg-red-900"
  defp society_type_bg_class(:compliance), do: "bg-green-100 dark:bg-green-900"
  defp society_type_bg_class(:custom), do: "bg-purple-100 dark:bg-purple-900"
  defp society_type_bg_class(_), do: "bg-gray-100 dark:bg-gray-700"

  defp society_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      status_badge_class(@status)
    ]}>
      <span class={[
        "w-1.5 h-1.5 mr-1.5 rounded-full",
        status_dot_class(@status)
      ]}>
      </span>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

  defp status_badge_class(:active), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp status_badge_class(:idle), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp status_badge_class(:created), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp status_badge_class(:paused), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
  defp status_badge_class(:archived), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_dot_class(:active), do: "bg-green-400"
  defp status_dot_class(:idle), do: "bg-yellow-400"
  defp status_dot_class(:created), do: "bg-blue-400"
  defp status_dot_class(:paused), do: "bg-gray-400"
  defp status_dot_class(:archived), do: "bg-red-400"
  defp status_dot_class(_), do: "bg-gray-400"

  defp get_member_count(society) do
    # Get member count for society
    case Societies.list_members(society) do
      members when is_list(members) -> length(members)
      _ -> 0
    end
  rescue
    _ -> 0
  end

  defp runtime_running?(society_id) do
    # Check if runtime is running for this society
    if Prismatic.Societies.Runtime.SocietyRegistry.society_running?(society_id) do
      true
    else
      false
    end
  rescue
    # Registry might not be available
    _ -> false
  end
end
