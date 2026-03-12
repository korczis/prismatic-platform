defmodule PrismaticWeb.InvestigationsDashboardLive do
  @moduledoc """
  Clean, standalone Investigations Dashboard for Prismatic OSINT platform.

  Features:
  - Professional Flowbite table design
  - List all investigations from database
  - Display status, priority, case numbers
  - Show target types and values
  - Filter by status, priority, target type
  - Real-time updates with Phoenix LiveView
  - Detail view for individual investigations

  Routes:
  - `/investigations` - Index (all investigations)
  - `/investigations/:id` - Show (specific investigation)
  """
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  # ARCHER SUPREME SECURITY: Secure investigation workflow validation
  alias PrismaticWeb.Security.InvestigationValidator

  # ============================================================================
  # LiveView Lifecycle
  # ============================================================================

  @impl true
  # Show specific investigation detail
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"investigation_id" => investigation_id}, _session, socket) do
    case Investigations.get_investigation(investigation_id) do
      {:ok, investigation} ->
        socket =
          socket
          |> assign(:page_title, "Investigation: #{investigation.title || investigation.id}")
          |> assign(:view, :show)
          |> assign(:investigation, investigation)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Investigation not found")
          |> push_navigate(to: ~p"/investigations")

        {:ok, socket}

      {:error, _reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to load investigation")
          |> push_navigate(to: ~p"/investigations")

        {:ok, socket}
    end
  rescue
    Ecto.Query.CastError ->
      socket =
        socket
        |> put_flash(:error, "Invalid investigation ID format")
        |> push_navigate(to: ~p"/investigations")

      {:ok, socket}
  end

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # List all investigations
    investigations = inv_load_investigations()
    stats = inv_calculate_stats(investigations)

    # Subscribe to all active investigations for real-time updates
    subscribe_to_investigations(investigations)

    socket =
      socket
      |> assign(:page_title, "Investigations Dashboard")
      |> assign(:view, :index)
      |> assign(:view_mode, :table)
      |> assign(:investigations, investigations)
      |> assign(:filtered_investigations, investigations)
      |> assign(:filter_status, "all")
      |> assign(:filter_priority, "all")
      |> assign(:filter_target_type, "all")
      |> assign(:sort_by, "inserted_at")
      |> assign(:sort_direction, :desc)
      |> assign(:stats, stats)
      |> assign(:source_progress, %{})

    {:ok, socket}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    socket = socket |> assign(:filter_status, status) |> inv_apply_filters()
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    socket = socket |> assign(:filter_priority, priority) |> inv_apply_filters()
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_target_type", %{"target_type" => target_type}, socket) do
    socket = socket |> assign(:filter_target_type, target_type) |> inv_apply_filters()
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort", %{"by" => sort_by}, socket) do
    current_sort = socket.assigns.sort_by
    current_direction = socket.assigns.sort_direction

    # Toggle direction if clicking same column
    direction =
      if current_sort == sort_by do
        if current_direction == :asc, do: :desc, else: :asc
      else
        :desc
      end

    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> assign(:sort_direction, direction)
      |> inv_apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    investigations = inv_load_investigations()
    stats = inv_calculate_stats(investigations)

    socket =
      socket
      |> assign(:investigations, investigations)
      |> assign(:stats, stats)
      |> inv_apply_filters()
      |> put_flash(:info, "Data refreshed")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    # ARCHER SUPREME SECURITY: Validate view mode before atom conversion
    view_mode =
      if Code.ensure_loaded?(InvestigationValidator) &&
           function_exported?(InvestigationValidator, :validate_view_mode_with_fallback, 2) do
        apply(InvestigationValidator, :validate_view_mode_with_fallback, [mode, :list])
      else
        # Fallback to default
        :list
      end

    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  # ============================================================================
  # PubSub Event Handlers (Real-Time Updates)
  # ============================================================================

  @impl true
  def handle_info(%{event: {:investigation_started, investigation_id}}, socket) do
    # Reload investigations to get the new one
    investigations = inv_load_investigations()
    stats = inv_calculate_stats(investigations)

    socket =
      socket
      |> assign(:investigations, investigations)
      |> assign(:stats, stats)
      |> inv_apply_filters()
      |> put_flash(:info, "New investigation started: #{investigation_id}")

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:progress_update, investigation_id, progress, metadata}}, socket) do
    # Update progress for specific investigation
    investigations =
      Enum.map(socket.assigns.investigations, fn inv ->
        if inv.id == investigation_id do
          %{inv | progress: progress, metadata: Map.merge(inv.metadata || %{}, metadata)}
        else
          inv
        end
      end)

    socket =
      socket
      |> assign(:investigations, investigations)
      |> inv_apply_filters()

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:investigation_completed, investigation_id, _results}}, socket) do
    # Reload to get final state
    investigations = inv_load_investigations()
    stats = inv_calculate_stats(investigations)

    socket =
      socket
      |> assign(:investigations, investigations)
      |> assign(:stats, stats)
      |> inv_apply_filters()
      |> put_flash(:success, "Investigation #{investigation_id} completed")

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:investigation_stopped, investigation_id}}, socket) do
    investigations = inv_load_investigations()
    stats = inv_calculate_stats(investigations)

    socket =
      socket
      |> assign(:investigations, investigations)
      |> assign(:stats, stats)
      |> inv_apply_filters()
      |> put_flash(:info, "Investigation #{investigation_id} stopped")

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: {:source_started, investigation_id, source_name}}, socket) do
    # Track source progress
    source_progress =
      socket.assigns.source_progress
      |> Map.put_new(investigation_id, %{})
      |> Map.update!(investigation_id, fn sources ->
        Map.put(sources, source_name, :running)
      end)

    {:noreply, assign(socket, :source_progress, source_progress)}
  end

  @impl true
  def handle_info(%{event: {:source_completed, investigation_id, source_name, _result}}, socket) do
    # Update source progress
    source_progress =
      Map.update(socket.assigns.source_progress, investigation_id, %{}, fn sources ->
        Map.put(sources, source_name, :completed)
      end)

    {:noreply, assign(socket, :source_progress, source_progress)}
  end

  @impl true
  def handle_info(%{event: {:source_failed, investigation_id, source_name, _error}}, socket) do
    # Update source progress
    source_progress =
      Map.update(socket.assigns.source_progress, investigation_id, %{}, fn sources ->
        Map.put(sources, source_name, :failed)
      end)

    {:noreply, assign(socket, :source_progress, source_progress)}
  end

  # Catch-all for unknown PubSub messages
  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Render Functions
  # ============================================================================

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    case assigns.view do
      :index -> render_index(assigns)
      :show -> render_show(assigns)
    end
  end

  defp render_index(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Page Header with Flowbite styling -->
      <div class="mb-8">
        <div class="flex items-center justify-between mb-4">
          <div>
            <h1 class="text-3xl font-bold text-white">Investigations Dashboard</h1>
            <p class="mt-2 text-sm text-gray-600">
              Manage and monitor all OSINT investigations across the platform
            </p>
          </div>
          <button
            phx-click="refresh"
            class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-300"
          >
            <svg class="w-4 h-4 mr-2 inline" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
            Refresh
          </button>
        </div>
        
    <!-- Statistics Cards (Flowbite style) -->
        {inv_render_stats(assigns)}
      </div>
      
    <!-- Filters Section (Flowbite) -->
      {inv_render_filters(assigns)}
      
    <!-- View Mode Toggle -->
      {inv_render_view_mode_toggle(assigns)}
      
    <!-- Investigations Display (Table/List/Grid) -->
      <%= case @view_mode do %>
        <% :table -> %>
          {inv_render_table(assigns)}
        <% :list -> %>
          {inv_render_list(assigns)}
        <% :grid -> %>
          {inv_render_grid(assigns)}
      <% end %>
    </div>
    """
  end

  defp render_show(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Back Navigation -->
      <div class="mb-6">
        <.link
          navigate={~p"/investigations"}
          class="inline-flex items-center text-sm text-indigo-600 hover:text-indigo-800"
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M15 19l-7-7 7-7"
            />
          </svg>
          Back to Investigations
        </.link>
      </div>
      
    <!-- Investigation Header -->
      {inv_render_detail_header(assigns)}
      
    <!-- Metadata -->
      <%= if @investigation.metadata && map_size(@investigation.metadata) > 0 do %>
        <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6 mb-6">
          <h2 class="text-xl font-bold text-white mb-4">Metadata</h2>
          <div class="bg-white/[0.03] rounded-lg p-4 border border-white/5">
            <pre class="text-sm text-gray-300 overflow-x-auto"><%= Jason.encode!(@investigation.metadata, pretty: true) %></pre>
          </div>
        </div>
      <% end %>
      
    <!-- Placeholder for future timeline -->
      <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
        <h2 class="text-xl font-bold text-white mb-4">Investigation Timeline</h2>
        <p class="text-gray-600">Timeline events will appear here as the investigation progresses.</p>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Render Component Functions
  # ============================================================================

  defp inv_render_stats(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
      <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm font-medium text-gray-600">Total Investigations</p>
            <p class="text-2xl font-bold text-white">{@stats.total}</p>
          </div>
          <div class="p-3 bg-indigo-100 rounded-lg">
            <svg class="w-6 h-6 text-indigo-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
          </div>
        </div>
      </div>

      <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm font-medium text-gray-600">In Progress</p>
            <p class="text-2xl font-bold text-blue-600">{@stats.in_progress}</p>
          </div>
          <div class="p-3 bg-blue-100 rounded-lg">
            <svg class="w-6 h-6 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 10V3L4 14h7v7l9-11h-7z"
              />
            </svg>
          </div>
        </div>
      </div>

      <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm font-medium text-gray-600">Completed</p>
            <p class="text-2xl font-bold text-emerald-600">{@stats.completed}</p>
          </div>
          <div class="p-3 bg-emerald-100 rounded-lg">
            <svg
              class="w-6 h-6 text-emerald-600"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>
        </div>
      </div>

      <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm font-medium text-gray-600">Failed</p>
            <p class="text-2xl font-bold text-red-600">{@stats.failed}</p>
          </div>
          <div class="p-3 bg-red-100 rounded-lg">
            <svg class="w-6 h-6 text-red-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp inv_render_filters(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6 mb-6">
      <h3 class="text-lg font-semibold text-white mb-4">Filters</h3>
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <!-- Status Filter -->
        <div>
          <label class="block mb-2 text-sm font-medium text-white">Status</label>
          <select
            phx-change="filter_status"
            name="status"
            class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5"
          >
            <option value="all" selected={@filter_status == "all"}>All Status</option>
            <option value="created" selected={@filter_status == "created"}>Created</option>
            <option value="pending" selected={@filter_status == "pending"}>Pending</option>
            <option value="in_progress" selected={@filter_status == "in_progress"}>
              In Progress
            </option>
            <option value="completed" selected={@filter_status == "completed"}>Completed</option>
            <option value="failed" selected={@filter_status == "failed"}>Failed</option>
            <option value="cancelled" selected={@filter_status == "cancelled"}>Cancelled</option>
          </select>
        </div>
        
    <!-- Priority Filter -->
        <div>
          <label class="block mb-2 text-sm font-medium text-white">Priority</label>
          <select
            phx-change="filter_priority"
            name="priority"
            class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5"
          >
            <option value="all" selected={@filter_priority == "all"}>All Priorities</option>
            <option value="low" selected={@filter_priority == "low"}>Low</option>
            <option value="normal" selected={@filter_priority == "normal"}>Normal</option>
            <option value="high" selected={@filter_priority == "high"}>High</option>
            <option value="critical" selected={@filter_priority == "critical"}>Critical</option>
          </select>
        </div>
        
    <!-- Target Type Filter -->
        <div>
          <label class="block mb-2 text-sm font-medium text-white">Target Type</label>
          <select
            phx-change="filter_target_type"
            name="target_type"
            class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5"
          >
            <option value="all" selected={@filter_target_type == "all"}>All Types</option>
            <option value="email" selected={@filter_target_type == "email"}>Email</option>
            <option value="domain" selected={@filter_target_type == "domain"}>Domain</option>
            <option value="person" selected={@filter_target_type == "person"}>Person</option>
            <option value="company" selected={@filter_target_type == "company"}>Company</option>
            <option value="ip" selected={@filter_target_type == "ip"}>IP Address</option>
            <option value="phone" selected={@filter_target_type == "phone"}>Phone</option>
            <option value="address" selected={@filter_target_type == "address"}>Address</option>
            <option value="social_profile" selected={@filter_target_type == "social_profile"}>
              Social Profile
            </option>
          </select>
        </div>
      </div>
    </div>
    """
  end

  defp inv_render_view_mode_toggle(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-4 mb-6">
      <div class="flex items-center justify-between">
        <h3 class="text-sm font-medium text-gray-300">View Mode</h3>
        <div class="inline-flex rounded-lg border border-white/5 p-1">
          <button
            phx-click="change_view_mode"
            phx-value-mode="table"
            class={"px-4 py-2 text-sm font-medium rounded-lg transition-colors #{if @view_mode == :table, do: "bg-indigo-600 text-white", else: "text-gray-300 hover:bg-white/5"}"}
          >
            <svg class="w-4 h-4 inline mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M3 10h18M3 14h18m-9-4v8m-7 0h14a2 2 0 002-2V8a2 2 0 00-2-2H5a2 2 0 00-2 2v8a2 2 0 002 2z"
              />
            </svg>
            Table
          </button>
          <button
            phx-click="change_view_mode"
            phx-value-mode="list"
            class={"px-4 py-2 text-sm font-medium rounded-lg transition-colors #{if @view_mode == :list, do: "bg-indigo-600 text-white", else: "text-gray-300 hover:bg-white/5"}"}
          >
            <svg class="w-4 h-4 inline mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 6h16M4 10h16M4 14h16M4 18h16"
              />
            </svg>
            List
          </button>
          <button
            phx-click="change_view_mode"
            phx-value-mode="grid"
            class={"px-4 py-2 text-sm font-medium rounded-lg transition-colors #{if @view_mode == :grid, do: "bg-indigo-600 text-white", else: "text-gray-300 hover:bg-white/5"}"}
          >
            <svg class="w-4 h-4 inline mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 5a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1H5a1 1 0 01-1-1V5zM14 5a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1h-4a1 1 0 01-1-1V5zM4 15a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1H5a1 1 0 01-1-1v-4zM14 15a1 1 0 011-1h4a1 1 0 011 1v4a1 1 0 01-1 1h-4a1 1 0 01-1-1v-4z"
              />
            </svg>
            Grid
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp inv_render_table(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 overflow-hidden">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">
          Investigations ({length(@filtered_investigations)})
        </h3>
      </div>

      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500">
          <thead class="text-xs text-gray-300 uppercase bg-white/[0.03] border-b border-white/5">
            <tr>
              <th scope="col" class="px-6 py-3">
                <button
                  phx-click="sort"
                  phx-value-by="case_number"
                  class="flex items-center hover:text-indigo-600"
                >
                  Case Number {inv_sort_icon(@sort_by, "case_number", @sort_direction)}
                </button>
              </th>
              <th scope="col" class="px-6 py-3">
                <button
                  phx-click="sort"
                  phx-value-by="target_type"
                  class="flex items-center hover:text-indigo-600"
                >
                  Target Type {inv_sort_icon(@sort_by, "target_type", @sort_direction)}
                </button>
              </th>
              <th scope="col" class="px-6 py-3">Target Value</th>
              <th scope="col" class="px-6 py-3">
                <button
                  phx-click="sort"
                  phx-value-by="status"
                  class="flex items-center hover:text-indigo-600"
                >
                  Status {inv_sort_icon(@sort_by, "status", @sort_direction)}
                </button>
              </th>
              <th scope="col" class="px-6 py-3">
                <button
                  phx-click="sort"
                  phx-value-by="priority"
                  class="flex items-center hover:text-indigo-600"
                >
                  Priority {inv_sort_icon(@sort_by, "priority", @sort_direction)}
                </button>
              </th>
              <th scope="col" class="px-6 py-3">
                <button
                  phx-click="sort"
                  phx-value-by="inserted_at"
                  class="flex items-center hover:text-indigo-600"
                >
                  Created {inv_sort_icon(@sort_by, "inserted_at", @sort_direction)}
                </button>
              </th>
              <th scope="col" class="px-6 py-3">Progress</th>
              <th scope="col" class="px-6 py-3 text-right">Actions</th>
            </tr>
          </thead>
          <tbody>
            <%= case @filtered_investigations do %>
              <% [] -> %>
                <tr>
                  <td colspan="8" class="px-6 py-8 text-center text-gray-500">
                    <div class="flex flex-col items-center justify-center">
                      <svg
                        class="w-12 h-12 mb-4 text-gray-400"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                        />
                      </svg>
                      <p class="text-lg font-medium">No investigations found</p>
                      <p class="text-sm mt-2">
                        Try adjusting your filters or create a new investigation
                      </p>
                    </div>
                  </td>
                </tr>
              <% [_ | _] -> %>
                <%= for investigation <- @filtered_investigations do %>
                  <tr class="bg-white/[0.03] border-b border-white/5 hover:bg-white/5">
                    <td class="px-6 py-4 font-medium text-white">
                      {investigation.case_number}
                    </td>
                    <td class="px-6 py-4">
                      {inv_format_badge(investigation.target_type, "target_type")}
                    </td>
                    <td class="px-6 py-4 text-white max-w-xs truncate">
                      {investigation.target_value}
                    </td>
                    <td class="px-6 py-4">
                      {inv_format_badge(investigation.status, "status")}
                    </td>
                    <td class="px-6 py-4">
                      {inv_format_badge(investigation.priority, "priority")}
                    </td>
                    <td class="px-6 py-4 text-gray-500">
                      {inv_format_date(investigation.inserted_at)}
                    </td>
                    <td class="px-6 py-4">
                      <%= if investigation.status in ["in_progress", "running", "active"] do %>
                        <div class="w-full">
                          <div class="flex items-center justify-between mb-1">
                            <span class="text-xs text-gray-600">
                              {Map.get(investigation.metadata || %{}, :progress, 0)}%
                            </span>
                            <%= if source_count = get_in(@source_progress, [investigation.id]) do %>
                              <span class="text-xs text-gray-500">
                                {map_size(source_count)} sources active
                              </span>
                            <% end %>
                          </div>
                          <div class="w-full bg-white/10 rounded-full h-2">
                            <div
                              class="bg-indigo-600 h-2 rounded-full transition-all duration-300"
                              style={"width: #{Map.get(investigation.metadata || %{}, :progress, 0)}%"}
                            >
                            </div>
                          </div>
                        </div>
                      <% else %>
                        <span class="text-sm text-gray-500">—</span>
                      <% end %>
                    </td>
                    <td class="px-6 py-4 text-right">
                      <.link
                        navigate={~p"/investigations/#{investigation.id}"}
                        class="font-medium text-indigo-600 hover:text-indigo-800"
                      >
                        View Details
                      </.link>
                    </td>
                  </tr>
                <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp inv_render_list(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 overflow-hidden">
      <div class="px-6 py-4 border-b border-white/5">
        <h3 class="text-lg font-semibold text-white">
          Investigations ({length(@filtered_investigations)})
        </h3>
      </div>

      <div class="divide-y divide-white/5">
        <%= case @filtered_investigations do %>
          <% [] -> %>
            <div class="px-6 py-12 text-center text-gray-500">
              <svg
                class="w-12 h-12 mx-auto mb-4 text-gray-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              <p class="text-lg font-medium">No investigations found</p>
              <p class="text-sm mt-2">Try adjusting your filters or create a new investigation</p>
            </div>
          <% [_ | _] -> %>
            <%= for investigation <- @filtered_investigations do %>
              <div class="px-6 py-4 hover:bg-white/5 transition-colors">
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <div class="flex items-center gap-3 mb-2">
                      <h4 class="text-lg font-semibold text-white">
                        {investigation.case_number}
                      </h4>
                      {inv_format_badge(investigation.status, "status")}
                      {inv_format_badge(investigation.priority, "priority")}
                    </div>
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 mt-3">
                      <div>
                        <span class="text-sm font-medium text-gray-600">Target Type:</span>
                        {inv_format_badge(investigation.target_type, "target_type")}
                      </div>
                      <div>
                        <span class="text-sm font-medium text-gray-600">Target Value:</span>
                        <span class="text-sm text-white">{investigation.target_value}</span>
                      </div>
                      <div>
                        <span class="text-sm font-medium text-gray-600">Created:</span>
                        <span class="text-sm text-gray-500">
                          {inv_format_date(investigation.inserted_at)}
                        </span>
                      </div>
                    </div>
                  </div>
                  <div class="ml-4">
                    <.link
                      navigate={~p"/investigations/#{investigation.id}"}
                      class="px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700"
                    >
                      View Details
                    </.link>
                  </div>
                </div>
              </div>
            <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp inv_render_grid(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6">
      <div class="mb-4">
        <h3 class="text-lg font-semibold text-white">
          Investigations ({length(@filtered_investigations)})
        </h3>
      </div>

      <%= case @filtered_investigations do %>
        <% [] -> %>
          <div class="py-12 text-center text-gray-500">
            <svg
              class="w-12 h-12 mx-auto mb-4 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <p class="text-lg font-medium">No investigations found</p>
            <p class="text-sm mt-2">Try adjusting your filters or create a new investigation</p>
          </div>
        <% [_ | _] -> %>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for investigation <- @filtered_investigations do %>
              <div class="bg-white/[0.03] border border-white/5 rounded-lg p-6 hover:shadow-xl transition-shadow">
                <div class="mb-4">
                  <h4 class="text-lg font-bold text-white mb-2">
                    {investigation.case_number}
                  </h4>
                  <div class="flex flex-wrap gap-2 mb-3">
                    {inv_format_badge(investigation.status, "status")}
                    {inv_format_badge(investigation.priority, "priority")}
                    {inv_format_badge(investigation.target_type, "target_type")}
                  </div>
                </div>

                <div class="space-y-2 mb-4">
                  <div>
                    <span class="text-xs font-medium text-gray-600">Target Value</span>
                    <p class="text-sm text-white truncate">{investigation.target_value}</p>
                  </div>
                  <div>
                    <span class="text-xs font-medium text-gray-600">Created</span>
                    <p class="text-sm text-gray-500">{inv_format_date(investigation.inserted_at)}</p>
                  </div>
                </div>

                <.link
                  navigate={~p"/investigations/#{investigation.id}"}
                  class="block w-full px-4 py-2 text-center text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700"
                >
                  View Details
                </.link>
              </div>
            <% end %>
          </div>
      <% end %>
    </div>
    """
  end

  defp inv_render_detail_header(assigns) do
    ~H"""
    <div class="bg-white/[0.03]-lg rounded-lg border border-white/5 p-6 mb-6">
      <div class="flex items-start justify-between mb-4">
        <div>
          <h1 class="text-3xl font-bold text-white mb-2">
            {@investigation.case_number}
          </h1>
          <div class="flex items-center gap-3">
            {inv_format_badge(@investigation.status, "status")}
            {inv_format_badge(@investigation.priority, "priority")}
            {inv_format_badge(@investigation.target_type, "target_type")}
          </div>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mt-6">
        <div>
          <h3 class="text-sm font-medium text-gray-600 mb-2">Target Value</h3>
          <p class="text-lg font-semibold text-white">{@investigation.target_value}</p>
        </div>

        <div>
          <h3 class="text-sm font-medium text-gray-600 mb-2">Created</h3>
          <p class="text-lg text-white">
            {inv_format_date(@investigation.inserted_at)}
          </p>
        </div>

        <%= if @investigation.completed_at do %>
          <div>
            <h3 class="text-sm font-medium text-gray-600 mb-2">Completed</h3>
            <p class="text-lg text-white">
              {inv_format_date(@investigation.completed_at)}
            </p>
          </div>
        <% end %>

        <%= if @investigation.error_message do %>
          <div class="lg:col-span-2">
            <h3 class="text-sm font-medium text-red-600 mb-2">Error Message</h3>
            <p class="text-sm text-red-800 bg-red-50 p-4 rounded-lg border border-red-200">
              {@investigation.error_message}
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions (All prefixed with `inv_` to avoid conflicts)
  # ============================================================================

  defp inv_load_investigations do
    case Investigations.list_investigations(limit: 1000) do
      {:ok, investigations} -> investigations
      {:error, _reason} -> []
    end
  end

  defp inv_calculate_stats(investigations) do
    %{
      total: length(investigations),
      in_progress: Enum.count(investigations, &(&1.status in ["in_progress", "running", "active"])),
      completed: Enum.count(investigations, &(&1.status == "completed")),
      failed: Enum.count(investigations, &(&1.status == "failed")),
      pending: Enum.count(investigations, &(&1.status == "pending")),
      created: Enum.count(investigations, &(&1.status == "created"))
    }
  end

  defp inv_apply_filters(socket) do
    investigations = socket.assigns.investigations
    filter_status = socket.assigns.filter_status
    filter_priority = socket.assigns.filter_priority
    filter_target_type = socket.assigns.filter_target_type
    sort_by = socket.assigns.sort_by
    sort_direction = socket.assigns.sort_direction

    filtered =
      investigations
      |> inv_filter_by_status(filter_status)
      |> inv_filter_by_priority(filter_priority)
      |> inv_filter_by_target_type(filter_target_type)
      |> inv_sort_investigations(sort_by, sort_direction)

    assign(socket, :filtered_investigations, filtered)
  end

  defp inv_filter_by_status(investigations, "all"), do: investigations

  defp inv_filter_by_status(investigations, status) do
    Enum.filter(investigations, &(&1.status == status))
  end

  defp inv_filter_by_priority(investigations, "all"), do: investigations

  defp inv_filter_by_priority(investigations, priority) do
    Enum.filter(investigations, &(&1.priority == priority))
  end

  defp inv_filter_by_target_type(investigations, "all"), do: investigations

  defp inv_filter_by_target_type(investigations, target_type) do
    Enum.filter(investigations, &(&1.target_type == target_type))
  end

  defp inv_sort_investigations(investigations, sort_by, direction) do
    # ARCHER SUPREME SECURITY: Validate sort field before atom conversion
    sort_field =
      if Code.ensure_loaded?(InvestigationValidator) &&
           function_exported?(InvestigationValidator, :validate_sort_field_with_fallback, 2) do
        apply(InvestigationValidator, :validate_sort_field_with_fallback, [sort_by, :created_at])
      else
        # Fallback to default
        :created_at
      end

    Enum.sort_by(
      investigations,
      fn inv ->
        case Map.get(inv, sort_field) do
          %DateTime{} = dt -> DateTime.to_unix(dt)
          nil -> 0
          val -> val
        end
      end,
      direction
    )
  end

  defp inv_sort_icon(current_sort, column, direction) do
    if current_sort == column do
      case direction do
        :asc ->
          Phoenix.HTML.raw("""
          <svg class="w-3 h-3 ml-1.5" fill="currentColor" viewBox="0 0 20 20">
            <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"/>
          </svg>
          """)

        :desc ->
          Phoenix.HTML.raw("""
          <svg class="w-3 h-3 ml-1.5" fill="currentColor" viewBox="0 0 20 20">
            <path d="M14.707 12.707a1 1 0 01-1.414 0L10 9.414l-3.293 3.293a1 1 0 01-1.414-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 010 1.414z"/>
          </svg>
          """)
      end
    else
      Phoenix.HTML.raw("""
      <svg class="w-3 h-3 ml-1.5 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
        <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"/>
      </svg>
      """)
    end
  end

  defp inv_format_badge(value, type) when is_atom(value) do
    inv_format_badge(Atom.to_string(value), type)
  end

  defp inv_format_badge(value, "status") do
    {color_class, display} =
      case value do
        "created" -> {"bg-gray-500/10 text-gray-300", "Created"}
        "pending" -> {"bg-yellow-500/10 text-yellow-300", "Pending"}
        "in_progress" -> {"bg-blue-500/10 text-blue-300", "In Progress"}
        "completed" -> {"bg-emerald-500/10 text-emerald-300", "Completed"}
        "failed" -> {"bg-red-500/10 text-red-300", "Failed"}
        "cancelled" -> {"bg-gray-500/10 text-gray-300", "Cancelled"}
        _ -> {"bg-gray-500/10 text-gray-300", value}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">#{display}</span>
    """)
  end

  defp inv_format_badge(value, "priority") do
    {color_class, display} =
      case value do
        "low" -> {"bg-gray-500/10 text-gray-300", "Low"}
        "normal" -> {"bg-blue-500/10 text-blue-300", "Normal"}
        "high" -> {"bg-amber-500/10 text-amber-300", "High"}
        "critical" -> {"bg-red-500/10 text-red-300", "Critical"}
        _ -> {"bg-gray-500/10 text-gray-300", value}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">#{display}</span>
    """)
  end

  defp inv_format_badge(value, "target_type") do
    {color_class, display} =
      case value do
        "email" -> {"bg-indigo-500/10 text-indigo-300", "Email"}
        "domain" -> {"bg-purple-500/10 text-purple-300", "Domain"}
        "person" -> {"bg-pink-500/10 text-pink-300", "Person"}
        "company" -> {"bg-cyan-500/10 text-cyan-300", "Company"}
        "ip" -> {"bg-teal-500/10 text-teal-300", "IP Address"}
        "phone" -> {"bg-orange-500/10 text-orange-300", "Phone"}
        "address" -> {"bg-lime-500/10 text-lime-300", "Address"}
        "social_profile" -> {"bg-fuchsia-500/10 text-fuchsia-300", "Social Profile"}
        _ -> {"bg-gray-500/10 text-gray-300", value}
      end

    Phoenix.HTML.raw("""
    <span class="#{color_class} text-xs font-medium px-2.5 py-0.5 rounded">#{display}</span>
    """)
  end

  defp inv_format_date(nil), do: "N/A"

  defp inv_format_date(%DateTime{} = datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp inv_format_date(%NaiveDateTime{} = datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp subscribe_to_investigations(investigations) do
    # Subscribe to PubSub topics for all active investigations
    active_investigations =
      Enum.filter(investigations, fn inv ->
        inv.status in ["created", "pending", "in_progress", "running", "active"]
      end)

    Enum.each(active_investigations, fn inv ->
      topic = "osint:investigation:#{inv.id}"

      if Code.ensure_loaded?(PrismaticWeb.Endpoint) do
        PrismaticWeb.Endpoint.subscribe(topic)
      end
    end)

    # Also subscribe to global investigation topic for new investigations
    if Code.ensure_loaded?(PrismaticWeb.Endpoint) do
      PrismaticWeb.Endpoint.subscribe("osint:investigations:new")
    end
  end
end
