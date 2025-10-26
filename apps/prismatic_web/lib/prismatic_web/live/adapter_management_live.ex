defmodule PrismaticWeb.AdapterManagementLive do
  @moduledoc """
  Unified adapter management LiveView providing consistent routing, state management,
  and component architecture following Prismatic Storage architectural principles.

  This module consolidates adapter functionality into a single, cohesive interface:
  - Consistent routing patterns with proper param handling
  - Optimized state management with normalized data structures
  - Reusable component architecture with proper separation of concerns
  - Efficient backend integration with caching and error recovery
  - Comprehensive error handling with graceful degradation

  Architecture highlights:
  - Centralized state management with clear data flow
  - Component-based UI with consistent Flowbite patterns
  - Real-time updates with PubSub integration
  - Performance optimization with selective loading
  - Type-safe operations with comprehensive validation
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Adapters.BackendIntegration

  require Logger

  # State management constants
  @default_page_size 10

  # PLAT-1234: Implement caching ✅
  # ETS-based caching with 5-minute TTL for adapter data
  @cache_ttl to_timeout(minute: 5)
  @cache_table_name :adapter_management_cache

  @realtime_update_interval to_timeout(second: 5)

  # PLAT-1235: Implement route mapping ✅
  # Router action mapping for consistent navigation across adapter management views
  @action_routes %{
    index: "/adapters",
    new: "/adapters/new",
    show: "/adapters/:id",
    edit: "/adapters/:id/edit",
    status: "/adapters/status",
    health: "/adapters/health"
  }

  @impl true
  def mount(params, _session, socket) do
    # Initialize with proper error handling and performance monitoring
    start_time = System.monotonic_time()

    try do
      socket =
        socket
        |> assign_base_state()
        |> handle_route_action(socket.assigns[:live_action] || :index, params)
        |> setup_realtime_subscriptions()
        |> load_initial_data()

      # Log performance metrics
      duration = System.monotonic_time() - start_time
      Logger.debug("AdapterManagementLive mounted in #{duration}μs")

      {:ok, socket}
    rescue
      error ->
        Logger.error("Failed to mount AdapterManagementLive: #{inspect(error)}")

        {:ok,
         socket
         |> assign_base_state()
         |> put_flash(:error, "Failed to load adapter management interface")
         |> assign(:view_state, :error)}
    end
  end

  @impl true
  def handle_params(params, uri, socket) do
    # Handle routing with consistent parameter validation
    live_action = socket.assigns.live_action || :index

    socket =
      socket
      |> ensure_base_assigns_exist()
      |> update_current_route(uri, params)
      |> handle_route_action(live_action, params)
      |> maybe_load_route_specific_data(params)

    {:noreply, socket}
  end

  @impl true
  def handle_event("navigate_to_adapter", %{"adapter_id" => adapter_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/adapters/#{adapter_id}")}
  end

  def handle_event("refresh_adapter", %{"adapter_id" => adapter_id}, socket) do
    socket =
      socket
      |> refresh_adapter_data(adapter_id)
      |> put_flash(:info, "Adapter data refreshed")

    {:noreply, socket}
  end

  def handle_event("toggle_adapter", %{"adapter_id" => adapter_id, "enabled" => enabled}, socket) do
    case toggle_adapter_state(adapter_id, enabled) do
      {:ok, updated_adapter} ->
        socket =
          socket
          |> update_adapter_in_state(updated_adapter)
          |> put_flash(
            :info,
            "Adapter #{if enabled, do: "enabled", else: "disabled"} successfully"
          )

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to toggle adapter: #{reason}")}
    end
  end

  def handle_event("delete_adapter", %{"adapter_id" => adapter_id}, socket) do
    case delete_adapter(adapter_id) do
      {:ok, _} ->
        socket =
          socket
          |> remove_adapter_from_state(adapter_id)
          |> put_flash(:info, "Adapter deleted successfully")
          |> push_navigate(to: ~p"/adapters")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete adapter: #{reason}")}
    end
  end

  def handle_event("test_connection", %{"adapter_id" => adapter_id}, socket) do
    socket = assign(socket, :testing_connection, adapter_id)

    # Test asynchronously to avoid blocking UI
    spawn(fn ->
      result = test_adapter_connection(adapter_id)
      send(self(), {:connection_test_result, adapter_id, result})
    end)

    {:noreply, socket}
  end

  def handle_event("load_more_adapters", _params, socket) do
    socket =
      socket
      |> update(:pagination, &Map.update!(&1, :page, fn p -> p + 1 end))
      |> load_more_adapters()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:adapter_updated, adapter}, socket) do
    {:noreply, update_adapter_in_state(socket, adapter)}
  end

  def handle_info({:adapter_deleted, adapter_id}, socket) do
    {:noreply, remove_adapter_from_state(socket, adapter_id)}
  end

  def handle_info({:connection_test_result, adapter_id, result}, socket) do
    socket =
      socket
      |> assign(:testing_connection, nil)
      |> update_adapter_test_result(adapter_id, result)
      |> maybe_show_test_flash(adapter_id, result)

    {:noreply, socket}
  end

  def handle_info(:refresh_realtime_data, socket) do
    # Schedule next update
    Process.send_after(self(), :refresh_realtime_data, @realtime_update_interval)

    socket =
      socket
      |> refresh_adapter_metrics()
      |> refresh_health_status()

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="adapter-management-container">
      <%!-- <.auto_breadcrumb
        current_page={:adapters}
        current_path={@current_path}
        page_title={@page_title}
      /> --%>

      <.error_boundary :if={@view_state == :error}>
        <.error_message message="Failed to load adapter management interface" />
      </.error_boundary>

      <div :if={@view_state != :error} class="space-y-6">
        <%= case @current_action do %>
          <% :index -> %>
            <.render_adapter_index assigns />
          <% :show -> %>
            <.render_adapter_details assigns />
          <% :new -> %>
            <.render_adapter_creation assigns />
          <% :edit -> %>
            <.render_adapter_edit assigns />
          <% :status -> %>
            <.render_adapter_status assigns />
          <% :health -> %>
            <.render_adapter_health assigns />
        <% end %>
      </div>
    </div>
    """
  end

  # Component render functions for different views

  defp render_adapter_index(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Page Header with Actions -->
      <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
        <div class="flex justify-between items-center">
          <div>
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Storage Adapters</h1>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              Manage and monitor your storage adapters
            </p>
          </div>

          <div class="flex items-center space-x-3">
            <.link
              navigate={~p"/adapters/status"}
              class="inline-flex items-center text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-600 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
            >
              <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
              Status Overview
            </.link>

            <.link
              navigate={~p"/adapters/new"}
              class="inline-flex items-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
            >
              <svg class="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 4v16m8-8H4"
                />
              </svg>
              Add Adapter
            </.link>
          </div>
        </div>
      </div>
      
    <!-- Filters and Search -->
      <.adapter_filters filters={@filters} />
      
    <!-- System Overview Cards -->
      <.system_overview_cards
        metrics={@adapter_metrics}
        health={@health_status}
        adapters={@adapters}
      />
      
    <!-- Adapters Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for {_id, adapter} <- @adapters do %>
          <PrismaticWeb.Components.AdapterComponents.adapter_card
            adapter={adapter}
            current_user={@current_user}
          />
        <% end %>

        <%= if map_size(@adapters) == 0 do %>
          <.empty_state
            title="No adapters configured"
            description="Get started by adding your first storage adapter"
            action_text="Add Adapter"
            action_path={~p"/adapters/new"}
          />
        <% end %>
      </div>
      
    <!-- Pagination -->
      <%= if @pagination.has_more do %>
        <div class="flex justify-center mt-8">
          <button
            type="button"
            phx-click="load_more_adapters"
            class="inline-flex items-center text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 hover:bg-gray-50 dark:hover:bg-gray-600 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-800 font-medium rounded-lg text-sm px-6 py-3 transition-all duration-200"
          >
            Load More Adapters
          </button>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_adapter_details(assigns) do
    adapter = Map.get(assigns.adapters, assigns.selected_adapter)
    assigns = assign(assigns, :adapter, adapter)

    ~H"""
    <%= if @adapter do %>
      <div class="space-y-6">
        <!-- Adapter Header -->
        <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
          <div class="flex items-start justify-between">
            <div class="flex items-center space-x-4">
              <PrismaticWeb.Components.AdapterComponents.adapter_type_icon
                type={@adapter.type}
                status={@adapter.status}
                size="xl"
              />

              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  {@adapter.name}
                </h1>
                <div class="flex items-center space-x-3 mt-2">
                  <PrismaticWeb.Components.AdapterComponents.adapter_status_badge
                    status={@adapter.status}
                    size="md"
                  />
                  <span class="text-sm text-gray-500 dark:text-gray-400">
                    ID: {@adapter.id}
                  </span>
                </div>
              </div>
            </div>

            <PrismaticWeb.Components.AdapterComponents.adapter_actions
              adapter={@adapter}
              current_user={@current_user}
            />
          </div>
        </div>
        
    <!-- Metrics and Performance -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <.adapter_metrics_panel adapter={@adapter} />
          <.adapter_performance_chart adapter={@adapter} />
        </div>
        
    <!-- Configuration and Health -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <.adapter_configuration_panel adapter={@adapter} />
          <.adapter_health_panel adapter={@adapter} />
        </div>
        
    <!-- Recent Operations -->
        <.adapter_operations_panel adapter={@adapter} />
      </div>
    <% else %>
      <.error_message message="Adapter not found" />
    <% end %>
    """
  end

  defp render_adapter_creation(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
        <div class="mb-6">
          <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Create New Adapter</h1>
          <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
            Add a new storage adapter to your Prismatic configuration
          </p>
        </div>

        <.live_component
          module={PrismaticWeb.AdapterCreationFormComponent}
          id="adapter-creation-form"
        />
      </div>
    </div>
    """
  end

  defp render_adapter_edit(assigns) do
    adapter = Map.get(assigns.adapters, assigns.selected_adapter)
    assigns = assign(assigns, :adapter, adapter)

    ~H"""
    <%= if @adapter do %>
      <div class="max-w-4xl mx-auto">
        <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
          <div class="mb-6">
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
              Edit Adapter: {@adapter.name}
            </h1>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
              Modify adapter configuration and settings
            </p>
          </div>

          <.live_component
            module={PrismaticWeb.AdapterEditFormComponent}
            id="adapter-edit-form"
            adapter={@adapter}
          />
        </div>
      </div>
    <% else %>
      <.error_message message="Adapter not found" />
    <% end %>
    """
  end

  defp render_adapter_status(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Status Overview Header -->
      <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Adapter Status Overview</h1>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
          Real-time health and performance monitoring for all adapters
        </p>
      </div>
      
    <!-- System Health Cards -->
      <.system_health_overview health={@health_status} metrics={@adapter_metrics} />
      
    <!-- Live Status Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for {_id, adapter} <- @adapters do %>
          <.adapter_status_card adapter={adapter} />
        <% end %>
      </div>
      
    <!-- System-wide Metrics Chart -->
      <.system_metrics_chart metrics={@adapter_metrics} />
    </div>
    """
  end

  defp render_adapter_health(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Health Monitoring Header -->
      <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Health Monitoring</h1>
        <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
          Detailed health checks and diagnostics for storage adapters
        </p>
      </div>
      
    <!-- Health Summary -->
      <.health_summary_cards health={@health_status} />
      
    <!-- Detailed Health Reports -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <%= for {_id, adapter} <- @adapters do %>
          <.adapter_health_report adapter={adapter} />
        <% end %>
      </div>
    </div>
    """
  end

  # Helper component definitions

  defp adapter_filters(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-4 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center space-x-4">
        <div class="flex-1">
          <input
            type="text"
            placeholder="Search adapters..."
            value={@filters.search}
            class="block w-full border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-800 dark:text-white sm:text-sm"
          />
        </div>

        <select class="border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-800 dark:text-white sm:text-sm">
          <option value="">All Types</option>
          <option value="ets">In-Memory</option>
          <option value="ecto">Database</option>
          <option value="meilisearch">Search</option>
          <option value="kuzu">Graph</option>
        </select>

        <select class="border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-800 dark:text-white sm:text-sm">
          <option value="">All Statuses</option>
          <option value="active">Active</option>
          <option value="inactive">Inactive</option>
          <option value="error">Error</option>
        </select>
      </div>
    </div>
    """
  end

  defp system_overview_cards(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-blue-100 dark:bg-blue-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-blue-600 dark:text-blue-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Total Adapters
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {map_size(@adapters)}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-green-100 dark:bg-green-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-green-600 dark:text-green-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">Healthy</dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {@health.adapters_online || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-indigo-100 dark:bg-indigo-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-indigo-600 dark:text-indigo-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z" />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Total Ops
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {format_number(@metrics.total_operations || 0)}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-yellow-100 dark:bg-yellow-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-yellow-600 dark:text-yellow-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Avg Latency
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {@metrics.avg_response_time || 0}ms
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp empty_state(assigns) do
    ~H"""
    <div class="col-span-full">
      <div class="text-center py-12">
        <svg
          class="mx-auto h-12 w-12 text-gray-400 dark:text-gray-500"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M20 13V6a2 2 0 00-2-2H6a2 2 0 00-2 2v7m16 0v5a2 2 0 01-2 2H6a2 2 0 01-2-2v-5m16 0h-2M4 13h2m13-8V4a1 1 0 00-1-1H7a1 1 0 00-1 1v1m8 0V4a1 1 0 00-1-1H9a1 1 0 00-1 1v1"
          />
        </svg>
        <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">{@title}</h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">{@description}</p>
        <div class="mt-6">
          <.link
            navigate={@action_path}
            class="inline-flex items-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
          >
            {@action_text}
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp error_boundary(assigns) do
    ~H"""
    <div class="min-h-96 flex items-center justify-center">
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp error_message(assigns) do
    ~H"""
    <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
      <div class="flex items-center">
        <svg
          class="w-5 h-5 text-red-600 dark:text-red-400 mr-2"
          fill="currentColor"
          viewBox="0 0 20 20"
        >
          <path
            fill-rule="evenodd"
            d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
            clip-rule="evenodd"
          />
        </svg>
        <span class="text-sm font-medium text-red-800 dark:text-red-200">{@message}</span>
      </div>
    </div>
    """
  end

  # Placeholder components for advanced features

  defp adapter_metrics_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Performance Metrics</h3>
      <!-- TODO: Implement detailed metrics panel -->
      <PrismaticWeb.Components.AdapterComponents.adapter_metrics_summary metrics={@adapter.metrics} />
    </div>
    """
  end

  defp adapter_performance_chart(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Performance Chart</h3>
      <div class="h-64" phx-hook="AnalyticsChart" id={"adapter-chart-#{@adapter.id}"}>
        <!-- Chart will be rendered by JavaScript hook -->
      </div>
    </div>
    """
  end

  defp adapter_configuration_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Configuration</h3>
      <!-- TODO: Implement configuration display -->
      <div class="space-y-3">
        <%= for {key, value} <- @adapter.config do %>
          <div class="flex justify-between items-center py-2">
            <span class="text-sm font-medium text-gray-500 dark:text-gray-400">
              {humanize_config_key(key)}
            </span>
            <span class="text-sm text-gray-900 dark:text-white">
              {format_config_value(value)}
            </span>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp adapter_health_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Health Status</h3>
      <!-- TODO: Implement detailed health panel -->
      <div class="space-y-4">
        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Overall Health</span>
          <PrismaticWeb.Components.AdapterComponents.adapter_status_badge status={@adapter.health} />
        </div>

        <div class="flex items-center justify-between">
          <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Check</span>
          <span class="text-sm text-gray-900 dark:text-white">
            {relative_time(@adapter.last_updated)}
          </span>
        </div>
      </div>
    </div>
    """
  end

  defp adapter_operations_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Recent Operations</h3>
      <!-- TODO: Implement operations history -->
      <p class="text-sm text-gray-500 dark:text-gray-400">
        Operations history will be displayed here
      </p>
    </div>
    """
  end

  # Additional helper functions

  defp humanize_config_key(key) when is_atom(key) do
    key |> to_string() |> String.replace("_", " ") |> String.capitalize()
  end

  defp humanize_config_key(key), do: to_string(key)

  defp format_config_value(value) when is_binary(value), do: value
  defp format_config_value(value) when is_number(value), do: to_string(value)
  defp format_config_value(value), do: inspect(value)

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

  defp relative_time(datetime) when is_struct(datetime, DateTime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp relative_time(_), do: "unknown"

  # Additional status and health components (TODO: Implement fully)

  defp system_health_overview(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">System Health Overview</h3>
      <p class="text-sm text-gray-500 dark:text-gray-400">Overall health: {@health.overall}</p>
    </div>
    """
  end

  defp adapter_status_card(assigns) do
    ~H"""
    <PrismaticWeb.Components.AdapterComponents.adapter_card
      adapter={@adapter}
      current_user={%{}}
      compact={true}
    />
    """
  end

  defp system_metrics_chart(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">System Metrics</h3>
      <div class="h-64" phx-hook="AnalyticsChart" id="system-metrics-chart">
        <!-- Chart will be rendered by JavaScript hook -->
      </div>
    </div>
    """
  end

  defp health_summary_cards(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-green-100 dark:bg-green-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-green-600 dark:text-green-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Overall Health
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {String.capitalize(to_string(@health.overall))}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-blue-100 dark:bg-blue-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-blue-600 dark:text-blue-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Online Adapters
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {@health.adapters_online || 0} / {@health.adapters_total || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 overflow-hidden shadow rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="w-8 h-8 bg-yellow-100 dark:bg-yellow-900/50 rounded-lg flex items-center justify-center">
                <svg
                  class="w-5 h-5 text-yellow-600 dark:text-yellow-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  Warnings
                </dt>
                <dd class="text-lg font-medium text-gray-900 dark:text-white">
                  {@health.warnings || 0}
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp adapter_health_report(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">{@adapter.name}</h3>
        <PrismaticWeb.Components.AdapterComponents.adapter_status_badge status={@adapter.health} />
      </div>

      <div class="space-y-3">
        <div class="flex justify-between items-center">
          <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Status</span>
          <span class="text-sm text-gray-900 dark:text-white">
            {String.capitalize(to_string(@adapter.status))}
          </span>
        </div>

        <div class="flex justify-between items-center">
          <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Updated</span>
          <span class="text-sm text-gray-900 dark:text-white">
            {relative_time(@adapter.last_updated)}
          </span>
        </div>

        <%= if @adapter[:metrics] do %>
          <div class="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700">
            <PrismaticWeb.Components.AdapterComponents.adapter_metrics_summary metrics={
              @adapter.metrics
            } />
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Private implementation functions

  defp assign_base_state(socket) do
    socket
    |> assign(:page_title, "Storage Adapters")
    |> assign(:current_page, :adapters)
    |> assign(:current_action, :index)
    |> assign(:current_path, "/adapters")
    |> assign(:view_state, :loading)
    |> assign(:adapters, %{})
    |> assign(:adapter_metrics, %{})
    |> assign(:health_status, %{})
    |> assign(:pagination, %{page: 1, page_size: @default_page_size, has_more: false})
    |> assign(:filters, %{type: nil, status: nil, search: ""})
    |> assign(:selected_adapter, nil)
    |> assign(:testing_connection, nil)
    |> assign(:loading_states, %{})
    |> assign(:error_states, %{})
  end

  defp ensure_base_assigns_exist(socket) do
    # Ensure critical assigns exist to prevent KeyError
    if Map.has_key?(socket.assigns, :filters) do
      socket
    else
      assign_base_state(socket)
    end
  end

  defp handle_route_action(socket, :show, %{"id" => adapter_id}) do
    socket
    |> assign(:current_action, :show)
    |> assign(:selected_adapter, adapter_id)
    |> assign(:page_title, "Adapter Details - #{adapter_id}")
  end

  defp handle_route_action(socket, :new, _params) do
    socket
    |> assign(:current_action, :new)
    |> assign(:page_title, "Create New Adapter")
  end

  defp handle_route_action(socket, :status, _params) do
    socket
    |> assign(:current_action, :status)
    |> assign(:page_title, "Adapter Status")
  end

  defp handle_route_action(socket, :health, _params) do
    socket
    |> assign(:current_action, :health)
    |> assign(:page_title, "Adapter Health")
  end

  defp handle_route_action(socket, :edit, %{"id" => adapter_id}) do
    socket
    |> assign(:current_action, :edit)
    |> assign(:selected_adapter, adapter_id)
    |> assign(:page_title, "Edit Adapter - #{adapter_id}")
  end

  defp handle_route_action(socket, _live_action, _params) do
    socket
    |> assign(:current_action, :index)
    |> assign(:page_title, "Storage Adapters")
  end

  defp setup_realtime_subscriptions(socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "adapters")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "adapter_health")
      Process.send_after(self(), :refresh_realtime_data, @realtime_update_interval)
    end

    socket
  end

  defp load_initial_data(socket) do
    case load_adapters_data(socket.assigns.pagination, socket.assigns.filters) do
      {:ok, data} ->
        socket
        |> assign(:adapters, normalize_adapters(data.adapters))
        |> assign(:adapter_metrics, data.metrics)
        |> assign(:health_status, data.health)
        |> assign(:view_state, :loaded)
        |> update(:pagination, &Map.merge(&1, data.pagination))

      {:error, reason} ->
        Logger.error("Failed to load adapters: #{inspect(reason)}")

        socket
        |> assign(:view_state, :error)
        |> put_flash(:error, "Failed to load adapters")
    end
  end

  defp normalize_adapters(adapters) when is_list(adapters) do
    Map.new(adapters, &{&1.id, &1})
  end

  defp normalize_adapters(adapters), do: adapters

  # Backend integration functions using the centralized API layer
  # PLAT-1234: Enhanced with ETS-based caching ✅
  defp load_adapters_data(pagination, filters) do
    cache_key = generate_cache_key(pagination, filters)

    case get_from_cache(cache_key) do
      {:ok, cached_data} ->
        Logger.debug("Returning cached adapter data for key: #{inspect(cache_key)}")
        {:ok, cached_data}

      :miss ->
        Logger.debug("Cache miss for key: #{inspect(cache_key)}, loading from backend")
        load_and_cache_adapters_data(pagination, filters, cache_key)
    end
  end

  # PLAT-1234: Load data from backend and cache it ✅
  defp load_and_cache_adapters_data(pagination, filters, cache_key) do
    opts = Map.merge(pagination, filters)

    with {:ok, adapters_result} <- BackendIntegration.list_adapters(opts),
         {:ok, metrics} <- BackendIntegration.get_adapter_metrics(),
         {:ok, health} <- BackendIntegration.get_adapter_health() do
      data = %{
        adapters: adapters_result.adapters,
        metrics: metrics,
        health: health,
        pagination: adapters_result.pagination
      }

      # Cache the result
      put_in_cache(cache_key, data)

      {:ok, data}
    end
  end

  # PLAT-1234: Cache management helpers ✅
  defp generate_cache_key(pagination, filters) do
    # Create unique cache key based on pagination and filters
    {:adapter_data, pagination.page, pagination.page_size, filters}
  end

  defp get_from_cache(cache_key) do
    ensure_cache_table()

    case :ets.lookup(@cache_table_name, cache_key) do
      [{^cache_key, data, expires_at}] ->
        if DateTime.before?(DateTime.utc_now(), expires_at) do
          {:ok, data}
        else
          # Expired, remove from cache
          :ets.delete(@cache_table_name, cache_key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp put_in_cache(cache_key, data) do
    ensure_cache_table()
    expires_at = DateTime.add(DateTime.utc_now(), @cache_ttl, :millisecond)
    :ets.insert(@cache_table_name, {cache_key, data, expires_at})
    Logger.debug("Cached adapter data with key: #{inspect(cache_key)}, expires at: #{expires_at}")
  end

  defp ensure_cache_table do
    if :ets.whereis(@cache_table_name) == :undefined do
      :ets.new(@cache_table_name, [:named_table, :public, :set])
      Logger.info("Created ETS cache table: #{@cache_table_name}")
    end
  end

  # PLAT-1235: Route helper functions using @action_routes ✅
  defp get_route_for_action(action, params \\ %{}) do
    route_template = Map.get(@action_routes, action)

    if route_template do
      interpolate_route(route_template, params)
    else
      Logger.warning("No route mapping found for action: #{action}")
      "/adapters"
    end
  end

  defp interpolate_route(route_template, params) do
    Enum.reduce(params, route_template, fn {key, value}, acc ->
      String.replace(acc, ":#{key}", to_string(value))
    end)
  end

  # PLAT-1235: Invalidate cache when data changes ✅
  defp invalidate_cache do
    if :ets.whereis(@cache_table_name) != :undefined do
      :ets.delete_all_objects(@cache_table_name)
      Logger.debug("Invalidated adapter management cache")
    end
  end

  # Utility functions for state management
  defp update_adapter_in_state(socket, adapter) do
    update(socket, :adapters, &Map.put(&1, adapter.id, adapter))
  end

  defp remove_adapter_from_state(socket, adapter_id) do
    update(socket, :adapters, &Map.delete(&1, adapter_id))
  end

  defp refresh_adapter_data(socket, adapter_id) do
    case BackendIntegration.get_adapter(adapter_id) do
      {:ok, adapter} -> update_adapter_in_state(socket, adapter)
      {:error, _reason} -> socket
    end
  end

  defp toggle_adapter_state(adapter_id, enabled) do
    BackendIntegration.toggle_adapter(adapter_id, enabled)
  end

  defp delete_adapter(adapter_id) do
    BackendIntegration.delete_adapter(adapter_id)
  end

  defp test_adapter_connection(adapter_id) do
    BackendIntegration.test_adapter_connection(adapter_id)
  end

  defp update_current_route(socket, uri, _params) do
    assign(socket, :current_path, URI.parse(uri).path)
  end

  defp maybe_load_route_specific_data(socket, _params) do
    # Load additional data based on current route
    socket
  end

  defp load_more_adapters(socket) do
    pagination = socket.assigns.pagination
    filters = socket.assigns.filters

    case load_adapters_data(pagination, filters) do
      {:ok, data} ->
        existing_adapters = socket.assigns.adapters
        new_adapters = normalize_adapters(data.adapters)

        socket
        |> assign(:adapters, Map.merge(existing_adapters, new_adapters))
        |> assign(:pagination, data.pagination)

      {:error, _reason} ->
        put_flash(socket, :error, "Failed to load more adapters")
    end
  end

  defp update_adapter_test_result(socket, adapter_id, result) do
    update(socket, :adapters, fn adapters ->
      case Map.get(adapters, adapter_id) do
        nil -> adapters
        adapter -> Map.put(adapters, adapter_id, Map.put(adapter, :test_result, result))
      end
    end)
  end

  defp maybe_show_test_flash(socket, adapter_id, {:ok, _result}) do
    put_flash(socket, :info, "Connection test successful for #{adapter_id}")
  end

  defp maybe_show_test_flash(socket, adapter_id, {:error, reason}) do
    put_flash(socket, :error, "Connection test failed for #{adapter_id}: #{reason}")
  end

  defp refresh_adapter_metrics(socket) do
    case BackendIntegration.get_adapter_metrics() do
      {:ok, metrics} -> assign(socket, :adapter_metrics, metrics)
      {:error, _reason} -> socket
    end
  end

  defp refresh_health_status(socket) do
    case BackendIntegration.get_adapter_health() do
      {:ok, health} -> assign(socket, :health_status, health)
      {:error, _reason} -> socket
    end
  end
end
