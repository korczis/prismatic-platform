defmodule PrismaticWeb.Ops.OperationsNavigatorLive do
  @moduledoc """
  Operations Navigator LiveView - Unified interface for 90 operational capabilities.

  Features:
  - Unified Ops Launcher with grid layout showing all 90 operations
  - Command Palette with fuzzy search (Ctrl+K / Cmd+K)
  - Favorites/Shortcuts Management with drag-and-drop reordering
  - Historical Operations Viewer (last 10 runs)
  - Real-time status indicators and PubSub updates
  - RBAC integration with security classification badges
  - Mobile responsive design with Flowbite components
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Ops

  # Define valid categories at compile time to ensure atoms exist
  @valid_categories ~w(navigation dashboard white_ops gray_ops tactical_ops strategic_ops cognitive_ops psychological_ops black_ops)a

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to operation updates for real-time status
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:operations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:executions")

      # Start periodic refresh for real-time updates
      schedule_periodic_refresh()
    end

    # Test user (following BlackOpsLive pattern)
    user = %{
      id: "test_user_id",
      email: "test@example.com",
      name: "Tomas Korcak",
      role: "admin",
      clearance_level: "top_secret"
    }

    socket =
      socket
      |> assign(:current_user, user)
      |> assign(:page_title, "Operations Navigator")
      |> assign(:search_query, "")
      |> assign(:search_results, [])
      |> assign(:show_command_palette, false)
      |> assign(:favorite_operations, get_user_favorites(user))
      |> assign(:recent_operations, get_recent_operations(user))
      |> assign(:selected_category, :all)
      |> assign(:view_mode, :grid)
      |> assign(:loading, false)
      |> load_operations_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    category =
      case Map.get(params, "category") do
        nil ->
          :all

        cat ->
          # Use String.to_existing_atom with safe fallback
          # @valid_categories ensures the atoms exist at compile time
          try do
            category_atom = String.to_existing_atom(cat)

            if category_atom in @valid_categories do
              category_atom
            else
              :all
            end
          rescue
            ArgumentError -> :all
          end
      end

    socket = assign(socket, :selected_category, category)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_command_palette", _params, socket) do
    {:noreply, assign(socket, :show_command_palette, !socket.assigns.show_command_palette)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_command_palette", _params, socket) do
    socket =
      socket
      |> assign(:show_command_palette, false)
      |> assign(:search_query, "")
      |> assign(:search_results, [])

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_operations", %{"query" => query}, socket) do
    search_results =
      if String.length(query) >= 2 do
        search_operations_fuzzy(socket.assigns.current_user, query)
      else
        []
      end

    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:search_results, search_results)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", %{"operation_id" => operation_id}, socket) do
    case Ops.execute_operation(socket.assigns.current_user, operation_id) do
      {:ok, execution, _result} ->
        # Add to recent operations
        recent_ops = [execution | Enum.take(socket.assigns.recent_operations, 9)]

        socket =
          socket
          |> assign(:recent_operations, recent_ops)
          |> assign(:show_command_palette, false)
          |> assign(:search_query, "")
          |> put_flash(:info, "🚀 Operation executed successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Operation failed: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("add_favorite", %{"operation_id" => operation_id}, socket) do
    current_favorites = socket.assigns.favorite_operations

    if operation_id in current_favorites do
      {:noreply, put_flash(socket, :info, "Already in favorites")}
    else
      updated_favorites = Enum.take([operation_id | current_favorites], 10)

      socket =
        socket
        |> assign(:favorite_operations, updated_favorites)
        |> put_flash(:info, "⭐ Added to favorites")

      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("remove_favorite", %{"operation_id" => operation_id}, socket) do
    updated_favorites = List.delete(socket.assigns.favorite_operations, operation_id)

    socket =
      socket
      |> assign(:favorite_operations, updated_favorites)
      |> put_flash(:info, "Removed from favorites")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("reorder_favorites", %{"old_index" => old_idx, "new_index" => new_idx}, socket) do
    favorites = socket.assigns.favorite_operations
    {item, remaining} = List.pop_at(favorites, old_idx)
    reordered = List.insert_at(remaining, new_idx, item)

    {:noreply, assign(socket, :favorite_operations, reordered)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_category", %{"category" => category}, socket) do
    # Valid categories whitelist for memory safety
    category_atom =
      case category do
        "navigation" -> :navigation
        "dashboard" -> :dashboard
        "white_ops" -> :white_ops
        "gray_ops" -> :gray_ops
        "tactical_ops" -> :tactical_ops
        "strategic_ops" -> :strategic_ops
        "cognitive_ops" -> :cognitive_ops
        "psychological_ops" -> :psychological_ops
        "black_ops" -> :black_ops
        "all" -> :all
        _ -> :all
      end

    {:noreply, assign(socket, :selected_category, category_atom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view_mode", _params, socket) do
    new_mode = if socket.assigns.view_mode == :grid, do: :list, else: :grid
    {:noreply, assign(socket, :view_mode, new_mode)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("retry_operation", %{"execution_id" => execution_id}, socket) do
    # Find the execution and retry it
    case find_execution_by_id(socket.assigns.recent_operations, execution_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Execution not found")}

      execution ->
        handle_event("execute_operation", %{"operation_id" => execution.operation_id}, socket)
    end
  end

  # Real-time updates via PubSub
  @impl true
  def handle_info({:operation_completed, execution}, socket) do
    # Update recent operations list
    recent_ops = [execution | Enum.take(socket.assigns.recent_operations, 9)]

    socket =
      socket
      |> assign(:recent_operations, recent_ops)
      |> maybe_show_completion_notification(execution)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:metric_recorded, _metric}, socket) do
    # Update real-time metrics if needed
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    schedule_periodic_refresh()
    {:noreply, load_operations_data(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]} current_user={@current_user}>
      <div class="min-h-screen bg-gradient-to-br from-indigo-50 to-white dark:from-gray-900 dark:to-indigo-900">
        <!-- Header with Search -->
        <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between h-16">
              <div class="flex items-center space-x-4">
                <.link
                  navigate="/ops"
                  class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                >
                  <.icon name="hero-arrow-left" class="h-5 w-5" />
                </.link>
                <div class="flex items-center space-x-2">
                  <.icon
                    name="hero-command-line"
                    class="h-8 w-8 text-indigo-600 dark:text-indigo-400"
                  />
                  <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                    Operations Navigator
                  </h1>
                </div>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-200">
                  90 Operations Available
                </span>
              </div>
              
    <!-- Search & Actions -->
              <div class="flex items-center space-x-4">
                <button
                  phx-click="toggle_command_palette"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-gray-700 bg-gray-100 hover:bg-gray-200 dark:bg-gray-700 dark:text-gray-300 dark:hover:bg-gray-600"
                >
                  <.icon name="hero-magnifying-glass" class="h-4 w-4 mr-2" /> Quick Search
                  <kbd class="ml-2 text-xs bg-gray-200 dark:bg-gray-600 px-1 py-0.5 rounded">⌘K</kbd>
                </button>

                <button
                  phx-click="toggle_view_mode"
                  class="p-2 text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
                >
                  <.icon
                    name={if @view_mode == :grid, do: "hero-list-bullet", else: "hero-squares-2x2"}
                    class="h-5 w-5"
                  />
                </button>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Command Palette Modal -->
        <%= if @show_command_palette do %>
          <div class="fixed inset-0 z-50 overflow-hidden">
            <div class="absolute inset-0 bg-black bg-opacity-50" phx-click="close_command_palette"></div>
            <div class="relative mx-auto mt-24 max-w-2xl">
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-xl border border-gray-200 dark:border-gray-700">
                <div class="p-4 border-b border-gray-200 dark:border-gray-700">
                  <input
                    type="text"
                    value={@search_query}
                    phx-keyup="search_operations"
                    phx-debounce="300"
                    phx-hook="CommandPalette"
                    id="command-search"
                    placeholder="Search operations... (type at least 2 characters)"
                    class="w-full px-4 py-3 text-lg border-0 focus:ring-0 bg-transparent placeholder-gray-500 dark:placeholder-gray-400 dark:text-white"
                    autofocus
                  />
                </div>

                <%= if length(@search_results) > 0 do %>
                  <div class="max-h-96 overflow-y-auto">
                    <%= for {category, operations} <- group_operations_by_category(@search_results) do %>
                      <div class="p-2">
                        <h4 class="text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase px-4 py-2">
                          {format_category_name(category)}
                        </h4>
                        <%= for operation <- operations do %>
                          <button
                            phx-click="execute_operation"
                            phx-value-operation_id={operation.id}
                            class="w-full text-left px-4 py-3 hover:bg-gray-50 dark:hover:bg-gray-700 border-l-4 border-transparent hover:border-indigo-500"
                          >
                            <div class="flex items-start space-x-3">
                              <.icon
                                name={operation.icon}
                                class="h-5 w-5 text-indigo-600 dark:text-indigo-400 mt-0.5"
                              />
                              <div class="flex-1 min-w-0">
                                <div class="font-medium text-gray-900 dark:text-white text-sm">
                                  {operation.name}
                                </div>
                                <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                                  {operation.description}
                                </div>
                              </div>
                            </div>
                          </button>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                <% else %>
                  <%= if String.length(@search_query) >= 2 do %>
                    <div class="p-8 text-center">
                      <.icon
                        name="hero-magnifying-glass"
                        class="h-12 w-12 text-gray-400 mx-auto mb-4"
                      />
                      <p class="text-gray-500 dark:text-gray-400">
                        No operations found matching "{@search_query}"
                      </p>
                    </div>
                  <% else %>
                    <div class="p-8 text-center">
                      <.icon name="hero-command-line" class="h-12 w-12 text-indigo-400 mx-auto mb-4" />
                      <p class="text-gray-500 dark:text-gray-400">
                        Type to search through 90 operations
                      </p>
                    </div>
                  <% end %>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>

        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div class="grid grid-cols-1 lg:grid-cols-4 gap-8">
            <!-- Left Sidebar - Categories & Favorites -->
            <div class="lg:col-span-1 space-y-6">
              <!-- Categories Filter -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Categories</h3>
                <div class="space-y-2">
                  <%= for {category, count} <- get_category_counts() do %>
                    <button
                      phx-click="select_category"
                      phx-value-category={to_string(category)}
                      class={[
                        "w-full text-left px-3 py-2 rounded-lg text-sm transition-all duration-200",
                        if(@selected_category == category,
                          do: "bg-indigo-100 text-indigo-900 dark:bg-indigo-900 dark:text-indigo-100",
                          else: "text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700"
                        )
                      ]}
                    >
                      <div class="flex items-center justify-between">
                        <span>{format_category_name(category)}</span>
                        <span class="text-xs bg-gray-200 dark:bg-gray-600 px-2 py-0.5 rounded-full">
                          {count}
                        </span>
                      </div>
                    </button>
                  <% end %>
                </div>
              </div>
              
    <!-- Favorites Panel -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  Quick Access
                  <span class="text-sm text-gray-500 dark:text-gray-400 font-normal">
                    ({length(@favorite_operations)}/10)
                  </span>
                </h3>

                <%= if length(@favorite_operations) > 0 do %>
                  <div class="space-y-2" phx-hook="FavoritesManager" id="favorites-list">
                    <%= for {operation_id, index} <- Enum.with_index(@favorite_operations) do %>
                      <% operation = get_operation_by_id(operation_id) %>
                      <%= if operation do %>
                        <div
                          class="flex items-center space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg group"
                          data-operation-id={operation_id}
                          data-index={index}
                        >
                          <kbd class="text-xs bg-gray-200 dark:bg-gray-600 px-2 py-1 rounded">
                            {if index < 9, do: index + 1, else: ""}
                          </kbd>
                          <div class="flex-1 min-w-0">
                            <div class="font-medium text-gray-900 dark:text-white text-sm truncate">
                              {operation.name}
                            </div>
                          </div>
                          <button
                            phx-click="execute_operation"
                            phx-value-operation_id={operation_id}
                            class="opacity-0 group-hover:opacity-100 p-1 text-indigo-600 hover:text-indigo-700 dark:text-indigo-400"
                            title="Execute"
                          >
                            <.icon name="hero-play" class="h-4 w-4" />
                          </button>
                          <button
                            phx-click="remove_favorite"
                            phx-value-operation_id={operation_id}
                            class="opacity-0 group-hover:opacity-100 p-1 text-red-600 hover:text-red-700 dark:text-red-400"
                            title="Remove"
                          >
                            <.icon name="hero-x-mark" class="h-4 w-4" />
                          </button>
                        </div>
                      <% end %>
                    <% end %>
                  </div>
                <% else %>
                  <div class="text-center py-8">
                    <.icon
                      name="hero-heart"
                      class="h-12 w-12 text-gray-300 dark:text-gray-600 mx-auto mb-2"
                    />
                    <p class="text-sm text-gray-500 dark:text-gray-400">No favorites yet</p>
                    <p class="text-xs text-gray-400 dark:text-gray-500 mt-1">
                      Star operations to add them here
                    </p>
                  </div>
                <% end %>
              </div>
              
    <!-- Recent Operations -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  Recent Operations
                </h3>

                <%= if length(@recent_operations) > 0 do %>
                  <div class="space-y-3">
                    <%= for execution <- Enum.take(@recent_operations, 10) do %>
                      <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                        <div class="flex items-center space-x-3 flex-1 min-w-0">
                          <.execution_status_badge status={execution.status} />
                          <div class="min-w-0">
                            <div class="font-medium text-gray-900 dark:text-white text-sm truncate">
                              {get_operation_name_by_id(execution.operation_id)}
                            </div>
                            <div class="text-xs text-gray-500 dark:text-gray-400">
                              {format_datetime(execution.inserted_at)}
                            </div>
                          </div>
                        </div>
                        <button
                          phx-click="retry_operation"
                          phx-value-execution_id={execution.id}
                          class="p-1 text-indigo-600 hover:text-indigo-700 dark:text-indigo-400"
                          title="Retry"
                        >
                          <.icon name="hero-arrow-path" class="h-4 w-4" />
                        </button>
                      </div>
                    <% end %>
                  </div>
                <% else %>
                  <div class="text-center py-8">
                    <.icon
                      name="hero-clock"
                      class="h-12 w-12 text-gray-300 dark:text-gray-600 mx-auto mb-2"
                    />
                    <p class="text-sm text-gray-500 dark:text-gray-400">No recent operations</p>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Main Content - Operations Grid -->
            <div class="lg:col-span-3">
              <.operations_grid
                operations={get_filtered_operations(@selected_category)}
                view_mode={@view_mode}
                favorite_operations={@favorite_operations}
                current_user={@current_user}
              />
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  # Helper functions

  defp load_operations_data(socket) do
    assign(socket, :operations, Ops.get_all_operation_definitions())
  end

  defp get_user_favorites(_user) do
    # Mock favorites for now - in real implementation, load from database
    ["nav_001", "dash_001", "black_001"]
  end

  defp get_recent_operations(_user) do
    # Mock recent operations - in real implementation, load from database
    [
      %{
        id: "exec_1",
        operation_id: "nav_001",
        status: :completed,
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      },
      %{
        id: "exec_2",
        operation_id: "dash_001",
        status: :in_progress,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-300, :second)
      }
    ]
  end

  defp search_operations_fuzzy(_user, query) do
    all_ops = get_all_operations_flat()

    # Simple fuzzy search implementation
    query_lower = String.downcase(query)

    all_ops
    |> Enum.filter(fn op ->
      name_lower = String.downcase(op.name)
      desc_lower = String.downcase(op.description)

      String.contains?(name_lower, query_lower) ||
        String.contains?(desc_lower, query_lower) ||
        similar_strings?(name_lower, query_lower)
    end)
    |> Enum.take(20)
  end

  defp similar_strings?(str1, str2) do
    # Basic similarity check using Jaro distance approximation
    String.jaro_distance(str1, str2) > 0.6
  end

  defp get_all_operations_flat do
    Enum.flat_map(Ops.get_all_operation_definitions(), fn {_category, operations} -> operations end)
  end

  defp get_operation_by_id(operation_id) do
    Enum.find(get_all_operations_flat(), &(&1.id == operation_id))
  end

  defp get_operation_name_by_id(operation_id) do
    case get_operation_by_id(operation_id) do
      nil -> "Unknown Operation"
      operation -> operation.name
    end
  end

  defp group_operations_by_category(operations) do
    operations
    |> Enum.group_by(& &1.category)
    |> Enum.sort_by(fn {category, _} -> category end)
  end

  defp get_category_counts do
    all_ops = Ops.get_all_operation_definitions()

    counts =
      Enum.map(all_ops, fn {category, operations} ->
        {category, length(operations)}
      end)

    total = Enum.sum(Enum.map(counts, fn {_, count} -> count end))
    [{:all, total} | counts]
  end

  defp get_filtered_operations(:all) do
    Ops.get_all_operation_definitions()
  end

  defp get_filtered_operations(category) do
    case Ops.get_all_operation_definitions()[category] do
      nil -> []
      operations -> [{category, operations}]
    end
  end

  defp format_category_name(:all), do: "All Operations"

  defp format_category_name(category) do
    category
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp schedule_periodic_refresh do
    # Refresh every 30 seconds
    Process.send_after(self(), :refresh_data, 30_000)
  end

  defp maybe_show_completion_notification(socket, execution) do
    if execution.status == :completed do
      put_flash(socket, :info, "✅ Operation completed successfully")
    else
      socket
    end
  end

  defp find_execution_by_id(executions, execution_id) do
    Enum.find(executions, &(&1.id == execution_id))
  end

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.slice(0, 19)
    |> String.replace("T", " ")
  end

  # Component helpers

  defp execution_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium",
      case @status do
        :completed -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        :in_progress -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
      end
    ]}>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

  defp operations_grid(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6 border-b border-gray-200 dark:border-gray-700">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
          {if @view_mode == :grid, do: "Operations Grid", else: "Operations List"}
        </h2>
      </div>

      <div class="p-6">
        <%= if @view_mode == :grid do %>
          <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
            <%= for {category, operations} <- @operations do %>
              <%= for operation <- operations do %>
                <.operation_card
                  operation={operation}
                  is_favorite={operation.id in @favorite_operations}
                  current_user={@current_user}
                />
              <% end %>
            <% end %>
          </div>
        <% else %>
          <div class="space-y-2">
            <%= for {category, operations} <- @operations do %>
              <div class="mb-6">
                <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-3">
                  {format_category_name(category)}
                </h3>
                <%= for operation <- operations do %>
                  <.operation_list_item
                    operation={operation}
                    is_favorite={operation.id in @favorite_operations}
                    current_user={@current_user}
                  />
                <% end %>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp operation_card(assigns) do
    ~H"""
    <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4 hover:shadow-md transition-all duration-200 hover:border-indigo-300 dark:hover:border-indigo-500">
      <div class="flex items-start justify-between mb-3">
        <.icon name={@operation.icon} class="h-8 w-8 text-indigo-600 dark:text-indigo-400" />
        <div class="flex items-center space-x-2">
          <button
            phx-click="add_favorite"
            phx-value-operation_id={@operation.id}
            class={[
              "p-1.5 rounded-full transition-colors",
              if(@is_favorite,
                do: "text-yellow-500 hover:text-yellow-600",
                else: "text-gray-400 hover:text-yellow-500"
              )
            ]}
            title={if @is_favorite, do: "Remove from favorites", else: "Add to favorites"}
          >
            <.icon name={if @is_favorite, do: "hero-star", else: "hero-star"} class="h-4 w-4" />
          </button>
          <%= if Map.get(@operation, :requires_approval, false) do %>
            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
              <.icon name="hero-lock-closed" class="h-3 w-3 mr-1" /> Auth Required
            </span>
          <% end %>
        </div>
      </div>

      <h3 class="font-medium text-gray-900 dark:text-white text-sm mb-2">
        {@operation.name}
      </h3>

      <p class="text-xs text-gray-600 dark:text-gray-400 mb-4 line-clamp-2">
        {@operation.description}
      </p>

      <div class="flex items-center justify-between">
        <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-200">
          {format_category_name(@operation.category)}
        </span>

        <button
          phx-click="execute_operation"
          phx-value-operation_id={@operation.id}
          class="inline-flex items-center px-3 py-1.5 border border-transparent text-xs font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-2 focus:ring-indigo-500 transition-colors"
        >
          <.icon name="hero-play" class="h-3 w-3 mr-1" /> Execute
        </button>
      </div>
    </div>
    """
  end

  defp operation_list_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors">
      <div class="flex items-center space-x-4 flex-1 min-w-0">
        <.icon name={@operation.icon} class="h-6 w-6 text-indigo-600 dark:text-indigo-400" />
        <div class="flex-1 min-w-0">
          <div class="flex items-center space-x-2">
            <h3 class="font-medium text-gray-900 dark:text-white text-sm truncate">
              {@operation.name}
            </h3>
            <%= if Map.get(@operation, :requires_approval, false) do %>
              <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200">
                <.icon name="hero-lock-closed" class="h-3 w-3 mr-1" /> Auth
              </span>
            <% end %>
          </div>
          <p class="text-xs text-gray-600 dark:text-gray-400 mt-1 truncate">
            {@operation.description}
          </p>
        </div>
      </div>

      <div class="flex items-center space-x-2">
        <button
          phx-click="add_favorite"
          phx-value-operation_id={@operation.id}
          class={[
            "p-1.5 rounded-full transition-colors",
            if(@is_favorite,
              do: "text-yellow-500 hover:text-yellow-600",
              else: "text-gray-400 hover:text-yellow-500"
            )
          ]}
          title={if @is_favorite, do: "Remove from favorites", else: "Add to favorites"}
        >
          <.icon name="hero-star" class="h-4 w-4" />
        </button>

        <button
          phx-click="execute_operation"
          phx-value-operation_id={@operation.id}
          class="inline-flex items-center px-3 py-1.5 border border-transparent text-xs font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 transition-colors"
        >
          <.icon name="hero-play" class="h-3 w-3 mr-1" /> Execute
        </button>
      </div>
    </div>
    """
  end
end
