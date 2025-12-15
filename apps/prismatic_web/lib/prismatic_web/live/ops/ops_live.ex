defmodule PrismaticWeb.Ops.OpsLive do
  @moduledoc """
  Main Operations Dashboard LiveView for the Ops Suite.

  Features:
  - Real-time operations monitoring with Phoenix PubSub
  - Advanced filtering and search capabilities
  - Taxonomy-based operation categorization
  - Classification-level security integration
  - Interactive operation cards with status indicators
  - Comprehensive metrics and analytics
  - RBAC-based access control
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Accounts.Permissions
  alias PrismaticWeb.Components.OpsComponents
  alias PrismaticWeb.Ops
  alias PrismaticWeb.Ops.Operation

  # ARCHER SUPREME SECURITY: Secure operations workflow validation
  alias PrismaticWeb.Security.OperationsValidator

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:operations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:metrics")
    end

    socket =
      socket
      |> assign(:current_page, :ops)
      |> assign(:page_title, "Operations Dashboard")
      |> assign(:loading, true)
      |> assign(:operations, [])
      |> assign(:filtered_operations, [])
      |> assign(:search_query, "")
      |> assign(:selected_taxonomy, :all)
      |> assign(:selected_status, :all)
      |> assign(:selected_priority, :all)
      |> assign(:selected_classification, :all)
      |> assign(:sort_by, :inserted_at)
      |> assign(:sort_order, :desc)
      |> assign(:view_mode, :cards)
      |> assign(:stats, %{})
      |> assign(:user_permissions, get_user_permissions(Map.get(socket.assigns, :current_user)))
      |> load_operations()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    socket =
      socket
      |> apply_url_filters(params)
      |> filter_operations()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> filter_operations()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_taxonomy", %{"taxonomy" => taxonomy}, socket) do
    # ARCHER SUPREME SECURITY: Validate taxonomy before atom conversion
    taxonomy_atom =
      if taxonomy == "all" do
        :all
      else
        case OperationsValidator.validate_taxonomy(taxonomy) do
          {:ok, atom} -> atom
          {:error, :invalid_taxonomy} -> :all
        end
      end

    socket =
      socket
      |> assign(:selected_taxonomy, taxonomy_atom)
      |> filter_operations()
      |> push_patch(to: build_filter_url(socket, %{taxonomy: taxonomy}))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    # ARCHER SUPREME SECURITY: Validate status before atom conversion
    status_atom =
      if status == "all" do
        :all
      else
        case OperationsValidator.validate_status(status) do
          {:ok, atom} -> atom
          {:error, :invalid_status} -> :all
        end
      end

    socket =
      socket
      |> assign(:selected_status, status_atom)
      |> filter_operations()
      |> push_patch(to: build_filter_url(socket, %{status: status}))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    # ARCHER SUPREME SECURITY: Validate priority before atom conversion
    priority_atom =
      if priority == "all" do
        :all
      else
        case OperationsValidator.validate_priority(priority) do
          {:ok, atom} -> atom
          {:error, :invalid_priority} -> :all
        end
      end

    socket =
      socket
      |> assign(:selected_priority, priority_atom)
      |> filter_operations()
      |> push_patch(to: build_filter_url(socket, %{priority: priority}))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_classification", %{"classification" => classification}, socket) do
    # ARCHER SUPREME SECURITY: Validate classification before atom conversion
    classification_atom =
      if classification == "all" do
        :all
      else
        case OperationsValidator.validate_classification(classification) do
          {:ok, atom} -> atom
          {:error, :invalid_classification} -> :all
        end
      end

    socket =
      socket
      |> assign(:selected_classification, classification_atom)
      |> filter_operations()
      |> push_patch(to: build_filter_url(socket, %{classification: classification}))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("sort", %{"field" => field, "order" => order}, socket) do
    # ARCHER SUPREME SECURITY: Validate sort parameters before atom conversion
    # Note: field validation uses a limited whitelist (inserted_at, name, priority, status)
    # For safety, we'll allow only these specific fields
    field_atom =
      case field do
        "inserted_at" -> :inserted_at
        "name" -> :name
        "priority" -> :priority
        "status" -> :status
        _ -> :inserted_at
      end

    order_atom = OperationsValidator.validate_sort_order_with_fallback(order, :desc)

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_order, order_atom)
      |> sort_operations()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    # ARCHER SUPREME SECURITY: Validate view mode before atom conversion
    mode_atom = OperationsValidator.validate_view_mode_with_fallback(mode, :cards)

    socket = assign(socket, :view_mode, mode_atom)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_operation", _params, socket) do
    if can_create_operations?(socket.assigns.current_user) do
      {:noreply, push_navigate(socket, to: ~p"/ops/new")}
    else
      {:noreply, put_flash(socket, :error, "You don't have permission to create operations")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_operations()

    {:noreply, socket}
  end

  # PubSub message handlers
  @impl true
  def handle_info({:operation_created, operation}, socket) do
    if can_view_operation?(socket.assigns.current_user, operation) do
      operations = [operation | socket.assigns.operations]

      _socket =
        socket
        |> assign(:operations, operations)
        |> filter_operations()
        |> update_stats()
    else
      socket
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:operation_updated, operation}, socket) do
    if can_view_operation?(socket.assigns.current_user, operation) do
      operations =
        Enum.map(socket.assigns.operations, fn op ->
          if op.id == operation.id, do: operation, else: op
        end)

      _socket =
        socket
        |> assign(:operations, operations)
        |> filter_operations()
        |> update_stats()
    else
      socket
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:operation_deleted, operation_id}, socket) do
    operations = Enum.reject(socket.assigns.operations, &(&1.id == operation_id))

    socket =
      socket
      |> assign(:operations, operations)
      |> filter_operations()
      |> update_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:metrics_updated, _metrics}, socket) do
    socket = update_stats(socket)
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="space-y-6">
          <!-- Page Header -->
          <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <div class="flex items-center justify-between">
                <div>
                  <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center">
                    <.icon
                      name="hero-shield-check"
                      class="w-8 h-8 mr-3 text-indigo-600 dark:text-indigo-400"
                    /> Operations Dashboard
                  </h1>
                  <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                    Monitor and manage operational tasks across all taxonomy categories
                  </p>
                </div>
                <div class="flex items-center space-x-3">
                  <button
                    phx-click="refresh"
                    class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                  >
                    <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
                  </button>
                  <%= if @user_permissions.can_create do %>
                    <button
                      phx-click="create_operation"
                      class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                    >
                      <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Operation
                    </button>
                  <% end %>
                </div>
              </div>
            </div>
            
    <!-- Stats Overview -->
            <OpsComponents.ops_stats_overview stats={@stats} />
          </div>
          
    <!-- Filters and Search -->
          <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
            <div class="px-6 py-4">
              <OpsComponents.ops_filters_section
                search_query={@search_query}
                selected_taxonomy={@selected_taxonomy}
                selected_status={@selected_status}
                selected_priority={@selected_priority}
                selected_classification={@selected_classification}
                user_permissions={@user_permissions}
              />
            </div>
          </div>
          
    <!-- View Controls -->
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                {length(@filtered_operations)} operations
              </span>
              <%= if @loading do %>
                <div class="flex items-center text-sm text-gray-500 dark:text-gray-400">
                  <.icon name="hero-arrow-path" class="w-4 h-4 mr-2 animate-spin" /> Loading...
                </div>
              <% end %>
            </div>

            <div class="flex items-center space-x-3">
              <!-- View Mode Toggle -->
              <div class="flex rounded-md shadow-sm" role="group">
                <button
                  phx-click="toggle_view"
                  phx-value-mode="cards"
                  class={[
                    "px-3 py-2 text-sm font-medium border rounded-l-md focus:z-10 focus:ring-2 focus:ring-indigo-500",
                    if(@view_mode == :cards,
                      do:
                        "text-indigo-600 bg-indigo-50 border-indigo-200 dark:bg-indigo-900 dark:text-indigo-400 dark:border-indigo-700",
                      else:
                        "text-gray-700 bg-white border-gray-300 hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                    )
                  ]}
                >
                  <.icon name="hero-squares-2x2" class="w-4 h-4" />
                </button>
                <button
                  phx-click="toggle_view"
                  phx-value-mode="table"
                  class={[
                    "px-3 py-2 text-sm font-medium border-t border-b border-r rounded-r-md focus:z-10 focus:ring-2 focus:ring-indigo-500",
                    if(@view_mode == :table,
                      do:
                        "text-indigo-600 bg-indigo-50 border-indigo-200 dark:bg-indigo-900 dark:text-indigo-400 dark:border-indigo-700",
                      else:
                        "text-gray-700 bg-white border-gray-300 hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
                    )
                  ]}
                >
                  <.icon name="hero-list-bullet" class="w-4 h-4" />
                </button>
              </div>
              
    <!-- Sort Controls -->
              <.sort_controls sort_by={@sort_by} sort_order={@sort_order} />
            </div>
          </div>
          
    <!-- Operations Display -->
          <%= if @view_mode == :cards do %>
            <OpsComponents.operations_cards
              operations={@filtered_operations}
              current_user={Map.get(assigns, :current_user)}
            />
          <% else %>
            <OpsComponents.operations_table
              operations={@filtered_operations}
              current_user={Map.get(assigns, :current_user)}
            />
          <% end %>
          
    <!-- Empty State -->
          <%= if Enum.empty?(@filtered_operations) and not @loading do %>
            <OpsComponents.ops_empty_state
              search_query={@search_query}
              has_filters={has_active_filters?(assigns)}
              can_create={@user_permissions.can_create}
            />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp load_operations(socket) do
    user = Map.get(socket.assigns, :current_user)
    operations = if user, do: Ops.list_operations(user), else: []

    socket
    |> assign(:operations, operations)
    |> assign(:loading, false)
    |> filter_operations()
    |> update_stats()
  end

  defp filter_operations(socket) do
    operations = socket.assigns.operations

    filtered =
      operations
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_taxonomy(socket.assigns.selected_taxonomy)
      |> filter_by_status(socket.assigns.selected_status)
      |> filter_by_priority(socket.assigns.selected_priority)
      |> filter_by_classification(socket.assigns.selected_classification)
      |> sort_operations(socket.assigns.sort_by, socket.assigns.sort_order)

    assign(socket, :filtered_operations, filtered)
  end

  defp filter_by_search(operations, ""), do: operations

  defp filter_by_search(operations, query) do
    query_lower = String.downcase(query)

    Enum.filter(operations, fn op ->
      String.contains?(String.downcase(op.name), query_lower) or
        (op.description && String.contains?(String.downcase(op.description), query_lower))
    end)
  end

  defp filter_by_taxonomy(operations, :all), do: operations

  defp filter_by_taxonomy(operations, taxonomy) do
    Enum.filter(operations, &(&1.taxonomy == taxonomy))
  end

  defp filter_by_status(operations, :all), do: operations

  defp filter_by_status(operations, status) do
    Enum.filter(operations, &(&1.status == status))
  end

  defp filter_by_priority(operations, :all), do: operations

  defp filter_by_priority(operations, priority) do
    Enum.filter(operations, &(&1.priority == priority))
  end

  defp filter_by_classification(operations, :all), do: operations

  defp filter_by_classification(operations, classification) do
    Enum.filter(operations, &(&1.classification_level == classification))
  end

  defp sort_operations(operations, sort_by, sort_order) do
    Enum.sort_by(operations, &Map.get(&1, sort_by), sort_order)
  end

  defp sort_operations(socket) do
    filtered =
      sort_operations(
        socket.assigns.filtered_operations,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    assign(socket, :filtered_operations, filtered)
  end

  defp update_stats(socket) do
    operations = socket.assigns.operations

    stats = %{
      total: length(operations),
      active: Enum.count(operations, &(&1.status == :in_progress)),
      completed: Enum.count(operations, &(&1.status == :completed)),
      pending: Enum.count(operations, &(&1.status == :pending)),
      failed: Enum.count(operations, &(&1.status == :failed)),
      by_taxonomy: operations |> Enum.group_by(& &1.taxonomy) |> Map.new(fn {k, v} -> {k, length(v)} end),
      by_priority: operations |> Enum.group_by(& &1.priority) |> Map.new(fn {k, v} -> {k, length(v)} end)
    }

    assign(socket, :stats, stats)
  end

  defp apply_url_filters(socket, params) do
    socket
    |> assign(:selected_taxonomy, parse_filter_param(params["taxonomy"], Operation.taxonomy_values()))
    |> assign(:selected_status, parse_filter_param(params["status"], Operation.status_values()))
    |> assign(:selected_priority, parse_filter_param(params["priority"], Operation.priority_values()))
    |> assign(:selected_classification, parse_filter_param(params["classification"], Operation.classification_levels()))
    |> assign(:search_query, params["q"] || "")
  end

  defp parse_filter_param(nil, _valid_values), do: :all
  defp parse_filter_param("all", _valid_values), do: :all

  # ARCHER SUPREME SECURITY: Validate filter parameter before atom conversion
  # This function validates URL parameter atoms against expected valid values
  # Safe approach: only convert to atom if in whitelist
  defp parse_filter_param(value, valid_values) do
    atom_value = String.to_existing_atom(value)
    if atom_value in valid_values, do: atom_value, else: :all
  rescue
    ArgumentError -> :all
  end

  defp build_filter_url(socket, new_params) do
    current_params = %{
      taxonomy: if(socket.assigns.selected_taxonomy == :all, do: nil, else: socket.assigns.selected_taxonomy),
      status: if(socket.assigns.selected_status == :all, do: nil, else: socket.assigns.selected_status),
      priority: if(socket.assigns.selected_priority == :all, do: nil, else: socket.assigns.selected_priority),
      classification:
        if(socket.assigns.selected_classification == :all, do: nil, else: socket.assigns.selected_classification),
      q: if(socket.assigns.search_query == "", do: nil, else: socket.assigns.search_query)
    }

    params =
      current_params
      |> Map.merge(new_params)
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    ~p"/ops?#{params}"
  end

  defp get_user_permissions(nil) do
    %{
      can_create: false,
      can_execute: false,
      can_manage: false,
      accessible_classifications: [:public],
      accessible_taxonomies: [:white]
    }
  end

  defp get_user_permissions(user) do
    %{
      can_create: can_create_operations?(user),
      can_execute: can_execute_operations?(user),
      can_manage: can_manage_operations?(user),
      accessible_classifications: get_accessible_classifications(user),
      accessible_taxonomies: get_accessible_taxonomies(user)
    }
  end

  defp can_create_operations?(nil), do: false

  defp can_create_operations?(user) do
    Permissions.can_create_ops?(get_user_role(user))
  end

  defp can_execute_operations?(nil), do: false

  defp can_execute_operations?(user) do
    Permissions.can_execute_ops?(get_user_role(user))
  end

  defp can_manage_operations?(nil), do: false

  defp can_manage_operations?(user) do
    Permissions.can_manage_ops?(get_user_role(user))
  end

  defp can_view_operation?(nil, _operation), do: false

  defp can_view_operation?(user, operation) do
    Permissions.can_access_classification?(get_user_role(user), operation.classification_level)
  end

  defp get_user_role(nil), do: :viewer

  defp get_user_role(user) do
    # ARCHER SUPREME SECURITY: Validate role before atom conversion
    # Extract primary role from user - this would integrate with actual RBAC
    case user.role_bindings do
      [%{role: %{name: role_name}} | _] ->
        OperationsValidator.validate_role_with_fallback(role_name, :viewer)

      _ ->
        :viewer
    end
  end

  defp get_accessible_classifications(nil), do: [:public]

  defp get_accessible_classifications(user) do
    role = get_user_role(user)
    Permissions.accessible_classification_levels(role)
  end

  defp get_accessible_taxonomies(nil), do: [:white]

  defp get_accessible_taxonomies(user) do
    role = get_user_role(user)
    Permissions.accessible_taxonomy_categories(role)
  end

  defp has_active_filters?(assigns) do
    assigns.selected_taxonomy != :all or
      assigns.selected_status != :all or
      assigns.selected_priority != :all or
      assigns.selected_classification != :all or
      assigns.search_query != ""
  end

  # Component functions
  defp sort_controls(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <span class="text-sm text-gray-500 dark:text-gray-400">Sort by:</span>
      <select
        phx-change="sort"
        phx-value-field={@sort_by}
        phx-value-order={@sort_order}
        class="text-sm border-gray-300 dark:border-gray-600 rounded-md bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-indigo-500 focus:border-indigo-500"
      >
        <option value="inserted_at" selected={@sort_by == :inserted_at}>Created Date</option>
        <option value="name" selected={@sort_by == :name}>Name</option>
        <option value="priority" selected={@sort_by == :priority}>Priority</option>
        <option value="status" selected={@sort_by == :status}>Status</option>
      </select>
      <button
        phx-click="sort"
        phx-value-field={@sort_by}
        phx-value-order={if @sort_order == :asc, do: "desc", else: "asc"}
        class="p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
      >
        <%= if @sort_order == :asc do %>
          <.icon name="hero-arrow-up" class="w-4 h-4" />
        <% else %>
          <.icon name="hero-arrow-down" class="w-4 h-4" />
        <% end %>
      </button>
    </div>
    """
  end
end
