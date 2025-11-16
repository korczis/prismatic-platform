defmodule PrismaticWeb.Ops.NavigationLive do
  @moduledoc """
  Operations Navigation interface for browsing and executing operational tasks.

  Provides centralized navigation hub for all ops categories with quick access
  to common operations and operation type filtering.

  ## Features

  - Browse operations by category (White, Black, Gray, etc.)
  - Search operations by name or description
  - Quick execute common operations
  - Operation type filtering
  - Recent operations history
  - Favorites management

  ## Examples

      # Navigate to specific operation type
      live "/ops/navigation/white"

      # Execute operation from navigation
      live "/ops/navigation?execute=reconnaissance"

  """

  use PrismaticWeb, :live_view

  @operation_categories [
    %{
      id: "white",
      name: "White Ops",
      icon: "hero-sun",
      color: "blue",
      description: "Ethical intelligence operations within legal frameworks",
      route: "/ops/white"
    },
    %{
      id: "black",
      name: "Black Ops",
      icon: "hero-moon",
      color: "gray",
      description: "Covert intelligence operations requiring special authorization",
      route: "/ops/black"
    },
    %{
      id: "gray",
      name: "Gray Ops",
      icon: "hero-cloud",
      color: "slate",
      description: "Hybrid operations balancing ethics and effectiveness",
      route: "/ops/gray"
    },
    %{
      id: "tactical",
      name: "Tactical Ops",
      icon: "hero-bolt",
      color: "yellow",
      description: "Real-time operational execution and rapid response",
      route: "/ops/tactical"
    },
    %{
      id: "strategic",
      name: "Strategic Ops",
      icon: "hero-puzzle-piece",
      color: "purple",
      description: "Long-term planning and strategic intelligence coordination",
      route: "/ops/strategic"
    },
    %{
      id: "psychological",
      name: "Psychological Ops",
      icon: "hero-face-smile",
      color: "pink",
      description: "Cognitive influence and behavioral analysis operations",
      route: "/ops/psychological"
    },
    %{
      id: "cognitive",
      name: "Cognitive Ops",
      icon: "hero-light-bulb",
      color: "cyan",
      description: "AI-enhanced cognition and decision support systems",
      route: "/ops/cognitive"
    },
    %{
      id: "defensive",
      name: "Defensive Ops",
      icon: "hero-shield-check",
      color: "green",
      description: "Security hardening and threat mitigation operations",
      route: "/ops/defensive"
    },
    %{
      id: "recon",
      name: "Recon Ops",
      icon: "hero-magnifying-glass",
      color: "indigo",
      description: "Intelligence gathering and reconnaissance operations",
      route: "/ops/recon"
    },
    %{
      id: "synthesis",
      name: "Synthesis Ops",
      icon: "hero-sparkles",
      color: "orange",
      description: "Multi-source intelligence fusion and analysis",
      route: "/ops/synthesis"
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:categories, @operation_categories)
     |> assign(:selected_category, nil)
     |> assign(:search_query, "")
     |> assign(:favorites, load_favorites())
     |> assign(:recent_operations, load_recent_operations())}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"operation_type" => operation_type}, _url, socket) do
    category = Enum.find(@operation_categories, &(&1.id == operation_type))
    {:noreply, assign(socket, :selected_category, category)}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, assign(socket, :search_query, query)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_category", %{"category_id" => category_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ops/navigation/#{category_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_favorite", %{"category_id" => category_id}, socket) do
    favorites = toggle_favorite(socket.assigns.favorites, category_id)
    save_favorites(favorites)
    {:noreply, assign(socket, :favorites, favorites)}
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
            <div class="flex items-center space-x-4">
              <.link
                navigate="/ops"
                class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
              >
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                  <.icon name="hero-map" class="h-6 w-6" />
                  <span>Operations Navigator</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Browse and execute operational tasks across all categories
                </p>
              </div>
            </div>
            
    <!-- Search -->
            <div class="w-64">
              <form phx-submit="search">
                <input
                  type="text"
                  name="query"
                  value={@search_query}
                  placeholder="Search operations..."
                  class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
                />
              </form>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-8">
          <!-- Sidebar -->
          <div class="lg:col-span-1">
            <!-- Favorites -->
            <%= if length(@favorites) > 0 do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 mb-4">
                <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  Favorites
                </h2>
                <div class="space-y-2">
                  <%= for category_id <- @favorites do %>
                    <% category = Enum.find(@categories, &(&1.id == category_id)) %>
                    <%= if category do %>
                      <.link
                        navigate={category.route}
                        class="block p-2 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700"
                      >
                        <div class="flex items-center space-x-2">
                          <.icon name={category.icon} class="h-4 w-4" />
                          <span class="text-sm text-gray-700 dark:text-gray-300">
                            {category.name}
                          </span>
                        </div>
                      </.link>
                    <% end %>
                  <% end %>
                </div>
              </div>
            <% end %>
            <!-- Recent Operations -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Recent
              </h2>
              <div class="space-y-2">
                <%= if length(@recent_operations) == 0 do %>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    No recent operations
                  </p>
                <% else %>
                  <%= for op <- @recent_operations do %>
                    <div class="p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
                      <div class="text-sm text-gray-700 dark:text-gray-300">
                        {op.name}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400">
                        {format_timestamp(op.timestamp)}
                      </div>
                    </div>
                  <% end %>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Categories Grid -->
          <div class="lg:col-span-3">
            <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
              <%= for category <- filter_categories(@categories, @search_query) do %>
                <div class="bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow">
                  <div class="p-6">
                    <div class="flex items-start justify-between mb-4">
                      <div class="flex items-center space-x-3">
                        <div class={"p-3 rounded-lg bg-#{category.color}-100 dark:bg-#{category.color}-900"}>
                          <.icon
                            name={category.icon}
                            class={"h-6 w-6 text-#{category.color}-600 dark:text-#{category.color}-400"}
                          />
                        </div>
                        <div>
                          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                            {category.name}
                          </h3>
                        </div>
                      </div>

                      <button
                        phx-click="toggle_favorite"
                        phx-value-category_id={category.id}
                        class="text-gray-400 hover:text-yellow-500 dark:hover:text-yellow-400"
                      >
                        <.icon
                          name={if category.id in @favorites, do: "hero-star-solid", else: "hero-star"}
                          class="h-5 w-5"
                        />
                      </button>
                    </div>

                    <p class="text-sm text-gray-600 dark:text-gray-300 mb-4">
                      {category.description}
                    </p>

                    <.link
                      navigate={category.route}
                      class={"inline-flex items-center px-4 py-2 rounded-lg bg-#{category.color}-600 text-white hover:bg-#{category.color}-700 transition-colors"}
                    >
                      <span>Open {category.name}</span>
                      <.icon name="hero-arrow-right" class="h-4 w-4 ml-2" />
                    </.link>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp filter_categories(categories, ""), do: categories

  defp filter_categories(categories, query) do
    query_lower = String.downcase(query)

    Enum.filter(categories, fn category ->
      String.contains?(String.downcase(category.name), query_lower) ||
        String.contains?(String.downcase(category.description), query_lower)
    end)
  end

  defp load_favorites do
    # Load favorites from ETS (session-local storage)
    # In a full implementation, this would load from user preferences in database
    case :ets.whereis(:ops_navigation_favorites) do
      :undefined ->
        :ets.new(:ops_navigation_favorites, [:set, :public, :named_table])
        []

      _table ->
        case :ets.lookup(:ops_navigation_favorites, :user_favorites) do
          [{:user_favorites, favorites}] -> favorites
          [] -> []
        end
    end
  end

  defp save_favorites(favorites) when is_list(favorites) do
    # Save favorites to ETS (session-local storage)
    # In a full implementation, this would persist to user preferences in database
    case :ets.whereis(:ops_navigation_favorites) do
      :undefined ->
        :ets.new(:ops_navigation_favorites, [:set, :public, :named_table])

      _table ->
        :ok
    end

    :ets.insert(:ops_navigation_favorites, {:user_favorites, favorites})
    :ok
  end

  defp toggle_favorite(favorites, category_id) do
    if category_id in favorites do
      List.delete(favorites, category_id)
    else
      [category_id | favorites]
    end
  end

  defp load_recent_operations do
    # Load recent 5 operations from any category for navigation history
    # Uses ETS cache for session-local storage (in full implementation, would use user-specific data)
    case :ets.whereis(:ops_navigation_recent) do
      :undefined ->
        :ets.new(:ops_navigation_recent, [:set, :public, :named_table])
        []

      _table ->
        case :ets.lookup(:ops_navigation_recent, :recent_operations) do
          [{:recent_operations, operations}] ->
            # Return most recent 5 operations with timestamps
            Enum.take(operations, 5)

          [] ->
            []
        end
    end
  end

  defp format_timestamp(timestamp) do
    Calendar.strftime(timestamp, "%Y-%m-%d %H:%M")
  end
end
