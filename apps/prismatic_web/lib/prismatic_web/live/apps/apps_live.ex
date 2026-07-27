defmodule PrismaticWeb.Apps.AppsLive do
  @moduledoc """
  Main Apps Catalog LiveView for the Apps Registry.

  Features:
  - Real-time app monitoring with Phoenix PubSub
  - Advanced filtering and search capabilities
  - Capability-based app categorization
  - Classification-level security integration
  - Interactive app cards with status indicators
  - Comprehensive metrics and analytics
  - RBAC-based access control
  - Launch buttons that redirect to app routes
  - Memory-safe filter handling with whitelisted values
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Apps
  alias PrismaticWeb.Components.AppsComponents

  require Logger

  # Whitelisted filter values for memory safety
  @valid_capabilities ~w(all data_processing analysis reporting integration monitoring automation security compliance visualization storage)a
  @valid_statuses ~w(all active inactive maintenance deprecated beta)a
  @valid_classifications ~w(all public internal confidential restricted top_secret)a
  @valid_health ~w(all healthy degraded unhealthy unknown)a
  @valid_sort_fields ~w(name status health capability classification updated_at created_at)a
  @valid_sort_orders ~w(asc desc)a
  @valid_view_modes ~w(cards table compact)a

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:registry")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:metrics")
    end

    socket =
      socket
      |> assign(:current_page, :apps)
      |> assign(:page_title, "Apps Catalog")
      |> assign(:loading, true)
      |> assign(:apps, [])
      |> assign(:filtered_apps, [])
      |> assign(:search_query, "")
      |> assign(:selected_capability, :all)
      |> assign(:selected_status, :all)
      |> assign(:selected_classification, :all)
      |> assign(:selected_health, :all)
      |> assign(:sort_by, :name)
      |> assign(:sort_order, :asc)
      |> assign(:view_mode, :cards)
      |> assign(:stats, %{})
      |> assign(:error_message, nil)
      |> assign(:error_details, nil)
      |> assign(:retry_count, 0)
      |> assign(:user_permissions, get_user_permissions(Map.get(socket.assigns, :current_user)))
      |> load_apps_safely()

    {:ok, socket}
  rescue
    # ZERO:RESCUE_OK - LiveView mount boundary; must survive arbitrary init failures
    # (PubSub subscribe, Apps context, permission lookups) without crashing the process.
    error ->
      Logger.error("Critical error during LiveView mount: #{inspect(error)}")

      socket =
        socket
        |> assign(:current_page, :apps)
        |> assign(:page_title, "Apps Catalog - Error")
        |> assign(:loading, false)
        |> assign(:apps, [])
        |> assign(:filtered_apps, [])
        |> assign(:error_message, "Failed to initialize the application catalog")
        |> assign(:error_details, "Please refresh the page or contact support if the issue persists")
        |> assign(:retry_count, 0)
        |> put_flash(:error, "There was an error loading the apps catalog. Please try refreshing the page.")

      {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    socket =
      socket
      |> apply_url_filters(params)
      |> filter_apps()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> filter_apps()

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary filter/search
    # failures without crashing the socket.
    error ->
      Logger.error("Search event failed: #{inspect(error)}")

      socket =
        socket
        |> put_flash(:error, "Search operation failed. Please try again.")
        |> assign(:error_message, "Search functionality temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_capability", %{"capability" => capability}, socket) do
    capability_atom = safe_string_to_atom(capability, @valid_capabilities, :all)

    socket =
      socket
      |> assign(:selected_capability, capability_atom)
      |> filter_apps()
      |> push_patch(to: build_filter_url(socket, %{capability: capability}))

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary filter
    # failures without crashing the socket.
    error ->
      Logger.error("Filter capability event failed: #{inspect(error)}")

      socket =
        socket
        |> put_flash(:error, "Filter operation failed. Please try again.")
        |> assign(:error_message, "Filtering functionality temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    status_atom = safe_string_to_atom(status, @valid_statuses, :all)

    socket =
      socket
      |> assign(:selected_status, status_atom)
      |> filter_apps()
      |> push_patch(to: build_filter_url(socket, %{status: status}))

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary filter
    # failures without crashing the socket.
    error ->
      Logger.error("Filter status event failed: #{inspect(error)}")

      socket = put_flash(socket, :error, "Status filter operation failed. Please try again.")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_classification", %{"classification" => classification}, socket) do
    classification_atom = safe_string_to_atom(classification, @valid_classifications, :all)

    socket =
      socket
      |> assign(:selected_classification, classification_atom)
      |> filter_apps()
      |> push_patch(to: build_filter_url(socket, %{classification: classification}))

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary filter
    # failures without crashing the socket.
    error ->
      Logger.error("Filter classification event failed: #{inspect(error)}")

      socket = put_flash(socket, :error, "Classification filter operation failed. Please try again.")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_health", %{"health" => health}, socket) do
    health_atom = safe_string_to_atom(health, @valid_health, :all)

    socket =
      socket
      |> assign(:selected_health, health_atom)
      |> filter_apps()
      |> push_patch(to: build_filter_url(socket, %{health: health}))

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary filter
    # failures without crashing the socket.
    error ->
      Logger.error("Filter health event failed: #{inspect(error)}")

      socket = put_flash(socket, :error, "Health filter operation failed. Please try again.")

      {:noreply, socket}
  end

  @impl true

  def handle_event("sort", %{"field" => field, "order" => order}, socket) do
    field_atom = safe_string_to_atom(field, @valid_sort_fields, :name)
    order_atom = safe_string_to_atom(order, @valid_sort_orders, :asc)

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_order, order_atom)
      |> sort_apps()

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary sort
    # failures without crashing the socket.
    error ->
      Logger.error("Sort event failed: #{inspect(error)}")

      socket = put_flash(socket, :error, "Sort operation failed. Please try again.")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    mode_atom = safe_string_to_atom(mode, @valid_view_modes, :cards)

    socket = assign(socket, :view_mode, mode_atom)
    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary view-toggle
    # failures without crashing the socket.
    error ->
      Logger.error("Toggle view event failed: #{inspect(error)}")

      socket = put_flash(socket, :error, "View toggle operation failed. Please try again.")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("launch_app", %{"app_id" => app_id}, socket) do
    user = Map.get(socket.assigns, :current_user)

    # Use mock user if no authenticated user
    effective_user =
      if user do
        user
      else
        alias PrismaticWeb.Accounts.User

        %User{
          id: nil,
          email: "guest@example.com",
          role_bindings: []
        }
      end

    case Apps.get_app(effective_user, app_id) do
      {:ok, app} ->
        # Record usage only if we have a real user
        if user do
          try do
            Apps.record_app_usage(user, app)
            # Apps.record_app_usage/2 goes through Repo.update/1 (Ecto) - these are the
            # documented failure modes for this Repo boundary elsewhere in this module
            # (see get_user_friendly_error_message/1).
          rescue
            usage_error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
              Logger.warning("Failed to record app usage: #{inspect(usage_error)}")
              # Continue with launch even if usage recording fails
          end
        end

        # Redirect to app route
        {:noreply, push_navigate(socket, to: app.route)}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "App not found")}

      {:error, :unauthorized} ->
        {:noreply, put_flash(socket, :error, "You don't have permission to access this app")}

      {:error, reason} ->
        Logger.error("Failed to launch app #{app_id}: #{inspect(reason)}")
        {:noreply, put_flash(socket, :error, "Unable to launch app. Please try again.")}
    end
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary launch
    # failures without crashing the socket.
    error ->
      Logger.error("Launch app event failed for app_id #{app_id}: #{inspect(error)}")

      socket =
        socket
        |> put_flash(:error, "App launch failed. Please try again.")
        |> assign(:error_message, "App launch functionality temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> assign(:error_message, nil)
      |> assign(:error_details, nil)
      |> load_apps_with_retry()

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - handle_event boundary; must survive arbitrary refresh/reload
    # failures without crashing the socket.
    error ->
      Logger.error("Refresh event failed: #{inspect(error)}")

      socket =
        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Failed to refresh apps. Please try again.")
        |> assign(:error_message, "Refresh functionality temporarily unavailable")

      {:noreply, socket}
  end

  # PubSub message handlers with error boundaries
  @impl true
  def handle_info({:app_registered, app}, socket) do
    socket =
      if can_view_app?(Map.get(socket.assigns, :current_user), app) do
        apps = [app | socket.assigns.apps]

        socket
        |> assign(:apps, apps)
        |> filter_apps()
        |> update_stats()
      else
        socket
      end

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - PubSub handle_info boundary; must survive arbitrary message
    # handling failures without crashing the LiveView process.
    error ->
      Logger.error("Failed to handle app_registered message: #{inspect(error)}")

      socket =
        socket
        |> assign(:error_message, "Real-time updates temporarily unavailable")
        |> put_flash(:info, "App registry updated, but some features may be temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  def handle_info({:app_updated, app}, socket) do
    socket =
      if can_view_app?(Map.get(socket.assigns, :current_user), app) do
        apps =
          Enum.map(socket.assigns.apps, fn existing_app ->
            if existing_app.id == app.id, do: app, else: existing_app
          end)

        socket
        |> assign(:apps, apps)
        |> filter_apps()
        |> update_stats()
      else
        socket
      end

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - PubSub handle_info boundary; must survive arbitrary message
    # handling failures without crashing the LiveView process.
    error ->
      Logger.error("Failed to handle app_updated message: #{inspect(error)}")

      socket =
        socket
        |> assign(:error_message, "Real-time updates temporarily unavailable")
        |> put_flash(:info, "App updated, but display may not reflect latest changes")

      {:noreply, socket}
  end

  @impl true
  def handle_info({:app_deleted, app_id}, socket) do
    apps = Enum.reject(socket.assigns.apps, &(&1.id == app_id))

    socket =
      socket
      |> assign(:apps, apps)
      |> filter_apps()
      |> update_stats()

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - PubSub handle_info boundary; must survive arbitrary message
    # handling failures without crashing the LiveView process.
    error ->
      Logger.error("Failed to handle app_deleted message: #{inspect(error)}")

      socket =
        socket
        |> assign(:error_message, "Real-time updates temporarily unavailable")
        |> put_flash(:info, "App may have been removed, please refresh to see current state")

      {:noreply, socket}
  end

  @impl true
  def handle_info({:health_status_changed, app}, socket) do
    socket =
      if can_view_app?(Map.get(socket.assigns, :current_user), app) do
        apps =
          Enum.map(socket.assigns.apps, fn existing_app ->
            if existing_app.id == app.id, do: app, else: existing_app
          end)

        socket
        |> assign(:apps, apps)
        |> filter_apps()
      else
        socket
      end

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - PubSub handle_info boundary; must survive arbitrary message
    # handling failures without crashing the LiveView process.
    error ->
      Logger.error("Failed to handle health_status_changed message: #{inspect(error)}")

      socket = assign(socket, :error_message, "Real-time health updates temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  def handle_info({:metrics_updated, app}, socket) do
    socket =
      if can_view_app?(Map.get(socket.assigns, :current_user), app) do
        apps =
          Enum.map(socket.assigns.apps, fn existing_app ->
            if existing_app.id == app.id, do: app, else: existing_app
          end)

        socket
        |> assign(:apps, apps)
        |> filter_apps()
        |> update_stats()
      else
        socket
      end

    {:noreply, socket}
  rescue
    # ZERO:RESCUE_OK - PubSub handle_info boundary; must survive arbitrary message
    # handling failures without crashing the LiveView process.
    error ->
      Logger.error("Failed to handle metrics_updated message: #{inspect(error)}")

      socket = assign(socket, :error_message, "Real-time metrics updates temporarily unavailable")

      {:noreply, socket}
  end

  @impl true
  def handle_info({:retry_load_apps, attempt}, socket) when attempt <= 3 do
    Logger.info("Retrying to load apps (attempt #{attempt})")

    try do
      socket =
        socket
        |> assign(:loading, true)
        |> load_apps()

      case socket.assigns.apps do
        [] ->
          # Retry after exponential backoff
          Process.send_after(self(), {:retry_load_apps, attempt + 1}, to_timeout(second: attempt * 2))
          {:noreply, socket}

        [_ | _] ->
          {:noreply, assign(socket, :retry_count, 0)}
      end
    rescue
      # ZERO:RESCUE_OK - handle_info retry boundary; must survive arbitrary load_apps
      # failures so the exponential-backoff retry loop keeps running.
      error ->
        Logger.error("Retry load apps failed (attempt #{attempt}): #{inspect(error)}")
        Process.send_after(self(), {:retry_load_apps, attempt + 1}, to_timeout(second: attempt * 2))
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:retry_load_apps, attempt}, socket) when attempt > 3 do
    Logger.error("Failed to load apps after #{attempt - 1} retry attempts")

    socket =
      socket
      |> assign(:loading, false)
      |> assign(:error_message, "Unable to load applications after multiple attempts")
      |> assign(:error_details, "Please check your connection and try refreshing the page")
      |> put_flash(:error, "Unable to load applications. Please try refreshing the page or contact support.")

    {:noreply, socket}
  end

  @impl true
  def handle_info(_message, socket) do
    # Catch-all for unexpected messages to prevent crashes
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="space-y-6">
          <!-- Page Header -->
          <div class="bg-white/5 shadow-sm rounded-lg border border-white/5">
            <div class="px-6 py-4 border-b border-white/5">
              <div class="flex items-center justify-between">
                <div>
                  <h1 class="text-2xl font-bold text-white flex items-center">
                    <.icon
                      name="hero-squares-2x2"
                      class="w-8 h-8 mr-3 text-indigo-400"
                    /> Apps Catalog
                  </h1>
                  <p class="mt-1 text-sm text-gray-400">
                    Discover and launch applications across all capability categories
                  </p>
                </div>
                <div class="flex items-center space-x-3">
                  <button
                    phx-click="refresh"
                    class="inline-flex items-center px-3 py-2 border border-white/10 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-300 bg-white/5 hover:bg-white/5 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500"
                  >
                    <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
                  </button>
                </div>
              </div>
            </div>
            
    <!-- Stats Overview -->
            <AppsComponents.apps_stats_overview stats={@stats} />
          </div>
          
    <!-- Filters and Search -->
          <div class="bg-white/5 shadow-sm rounded-lg border border-white/5">
            <div class="px-6 py-4">
              <AppsComponents.apps_filters_section
                search_query={@search_query}
                selected_capability={@selected_capability}
                selected_status={@selected_status}
                selected_classification={@selected_classification}
                selected_health={@selected_health}
                user_permissions={@user_permissions}
              />
            </div>
          </div>
          
    <!-- View Controls -->
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <span class="text-sm font-medium text-gray-300">
                {length(@filtered_apps)} apps
              </span>
              <%= if @loading do %>
                <div class="flex items-center text-sm text-gray-400">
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
                    "px-3 py-2 text-sm font-medium border rounded-l-md focus:z-10 focus:ring-4 focus:ring-indigo-500",
                    if(@view_mode == :cards,
                      do:
                        "text-indigo-600 bg-indigo-50 border-indigo-200 bg-indigo-500/10 text-indigo-400 border-indigo-700",
                      else:
                        "text-gray-300 bg-white/5 border-white/10 hover:bg-white/5 text-gray-300 border-white/5 hover:bg-white/5"
                    )
                  ]}
                >
                  <.icon name="hero-squares-2x2" class="w-4 h-4" />
                </button>
                <button
                  phx-click="toggle_view"
                  phx-value-mode="table"
                  class={[
                    "px-3 py-2 text-sm font-medium border-t border-b border-r rounded-r-md focus:z-10 focus:ring-4 focus:ring-indigo-500",
                    if(@view_mode == :table,
                      do:
                        "text-indigo-600 bg-indigo-50 border-indigo-200 bg-indigo-500/10 text-indigo-400 border-indigo-700",
                      else:
                        "text-gray-300 bg-white/5 border-white/10 hover:bg-white/5 text-gray-300 border-white/5 hover:bg-white/5"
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
          
    <!-- Apps Display -->
          <%= if @view_mode == :cards do %>
            <AppsComponents.apps_cards apps={@filtered_apps} current_user={Map.get(assigns, :current_user)} />
          <% else %>
            <AppsComponents.apps_table apps={@filtered_apps} current_user={Map.get(assigns, :current_user)} />
          <% end %>
          
    <!-- Empty State -->
          <%= if @filtered_apps == [] && not @loading do %>
            <AppsComponents.apps_empty_state
              search_query={@search_query}
              has_filters={has_active_filters?(assigns)}
            />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp load_apps(socket) do
    user = Map.get(socket.assigns, :current_user)

    # For now, create a mock user if none exists to allow viewing public apps
    apps =
      try do
        if user do
          Apps.list_apps(user)
        else
          # Create a minimal mock user struct for public app access
          alias PrismaticWeb.Accounts.User

          mock_user = %User{
            id: nil,
            email: "guest@example.com",
            role_bindings: []
          }

          Apps.list_apps(mock_user)
        end

        # Apps.list_apps/3 goes through Repo.all/1 (Ecto) - these are the documented
        # failure modes for this Repo boundary elsewhere in this module (see
        # get_user_friendly_error_message/1).
      rescue
        error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
          require Logger

          Logger.error("Failed to load apps: #{inspect(error)}")
          # Return empty apps list and show error message
          []
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while loading apps: #{inspect(reason)}")
          []

        kind, reason ->
          require Logger

          Logger.error("Unexpected error loading apps: #{inspect(kind)} - #{inspect(reason)}")
          []
      end

    socket =
      socket
      |> assign(:apps, apps)
      |> assign(:loading, false)

    socket =
      if apps == [] and is_nil(Map.get(socket.assigns, :current_user)) do
        put_flash(socket, :error, "Unable to load applications. Database tables may not be initialized.")
      else
        socket
      end

    socket
    |> filter_apps()
    |> update_stats()
  end

  # Memory-safe string to atom conversion with whitelist validation
  defp safe_string_to_atom(string, whitelist, default) when is_binary(string) do
    # Try to convert to existing atom first
    existing_atom = String.to_existing_atom(string)

    # Check if it's in the whitelist
    if existing_atom in whitelist do
      existing_atom
    else
      default
    end
  rescue
    ArgumentError ->
      # Atom doesn't exist - return default instead of creating new atom
      default
  end

  defp safe_string_to_atom(_string, _whitelist, default), do: default

  # Enhanced error-handling helper functions
  defp load_apps_safely(socket) do
    load_apps(socket)
  rescue
    # ZERO:RESCUE_OK - mount-time safety net wrapping load_apps/1 (filter/stats pipeline
    # over arbitrary app data); must survive to keep the initial socket render alive.
    error ->
      Logger.error("Failed to load apps: #{inspect(error)}")

      socket
      |> assign(:loading, false)
      |> assign(:apps, [])
      |> assign(:error_message, "Unable to load applications")
      |> assign(:error_details, get_user_friendly_error_message(error))
      |> put_flash(:error, "Unable to load applications. Please try refreshing the page.")
  end

  defp get_user_friendly_error_message(%Postgrex.Error{}),
    do: "Database connection issue. Please try again in a moment."

  defp get_user_friendly_error_message(%DBConnection.ConnectionError{}),
    do: "Database connection issue. Please try again in a moment."

  defp get_user_friendly_error_message(_error),
    do: "An unexpected error occurred. Please contact support if the issue persists."

  # Load apps with retry mechanism
  defp load_apps_with_retry(socket) do
    load_apps(socket)
  rescue
    # ZERO:RESCUE_OK - refresh-event safety net wrapping load_apps/1; must survive to
    # keep the socket alive and schedule the retry/backoff path.
    error ->
      Logger.error("Failed to load apps, initiating retry mechanism: #{inspect(error)}")

      retry_count = Map.get(socket.assigns, :retry_count, 0)

      if retry_count < 3 do
        # Start retry process
        Process.send_after(self(), {:retry_load_apps, 1}, to_timeout(second: 2))

        socket
        |> assign(:retry_count, retry_count + 1)
        |> assign(:error_message, "Loading applications, please wait...")
        |> assign(:error_details, "Attempting to reconnect...")
      else
        socket
        |> assign(:loading, false)
        |> assign(:error_message, "Unable to load applications")
        |> assign(:error_details, get_user_friendly_error_message(error))
        |> put_flash(:error, "Unable to load applications. Please try refreshing the page.")
      end
  end

  defp filter_apps(socket) do
    apps = socket.assigns.apps

    filtered =
      apps
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_capability(socket.assigns.selected_capability)
      |> filter_by_status(socket.assigns.selected_status)
      |> filter_by_classification(socket.assigns.selected_classification)
      |> filter_by_health(socket.assigns.selected_health)
      |> sort_apps(socket.assigns.sort_by, socket.assigns.sort_order)

    assign(socket, :filtered_apps, filtered)
  end

  defp filter_by_search(apps, ""), do: apps

  defp filter_by_search(apps, query) do
    query_lower = String.downcase(query)

    Enum.filter(apps, fn app ->
      String.contains?(String.downcase(app.name), query_lower) or
        (app.summary && String.contains?(String.downcase(app.summary), query_lower)) or
        Enum.any?(app.tags, &String.contains?(String.downcase(&1), query_lower))
    end)
  end

  defp filter_by_capability(apps, :all), do: apps

  defp filter_by_capability(apps, capability) do
    capability_str = to_string(capability)
    Enum.filter(apps, &(capability_str in &1.capabilities))
  end

  defp filter_by_status(apps, :all), do: apps

  defp filter_by_status(apps, status) do
    Enum.filter(apps, &(&1.status == to_string(status)))
  end

  defp filter_by_classification(apps, :all), do: apps

  defp filter_by_classification(apps, classification) do
    Enum.filter(apps, &(&1.classification_level == to_string(classification)))
  end

  defp filter_by_health(apps, :all), do: apps

  defp filter_by_health(apps, health) do
    Enum.filter(apps, &(&1.health_status == to_string(health)))
  end

  defp sort_apps(apps, sort_by, sort_order) do
    Enum.sort_by(apps, &Map.get(&1, sort_by), sort_order)
  end

  defp sort_apps(socket) do
    filtered =
      sort_apps(
        socket.assigns.filtered_apps,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    assign(socket, :filtered_apps, filtered)
  end

  defp update_stats(socket) do
    apps = socket.assigns.apps

    stats = %{
      total: length(apps),
      active: Enum.count(apps, &(&1.status == "active")),
      healthy: Enum.count(apps, &(&1.health_status == "healthy")),
      featured: Enum.count(apps, &(&1.is_featured == true)),
      by_capability:
        Enum.reduce(apps, %{}, fn app, acc ->
          Enum.reduce(app.capabilities, acc, fn capability, inner_acc ->
            Map.update(inner_acc, capability, 1, &(&1 + 1))
          end)
        end),
      by_classification: apps |> Enum.group_by(& &1.classification_level) |> Map.new(fn {k, v} -> {k, length(v)} end)
    }

    assign(socket, :stats, stats)
  end

  defp apply_url_filters(socket, params) do
    valid_capabilities = [
      "ops",
      "osint",
      "lean",
      "smalltalk",
      "analytics",
      "monitoring",
      "coordination",
      "intelligence"
    ]

    valid_statuses = ["active", "maintenance", "deprecated", "disabled"]
    valid_classifications = ["public", "internal", "confidential", "secret", "top_secret"]
    valid_health_statuses = ["healthy", "degraded", "unhealthy", "unknown"]

    socket
    |> assign(:selected_capability, parse_filter_param(params["capability"], valid_capabilities))
    |> assign(:selected_status, parse_filter_param(params["status"], valid_statuses))
    |> assign(:selected_classification, parse_filter_param(params["classification"], valid_classifications))
    |> assign(:selected_health, parse_filter_param(params["health"], valid_health_statuses))
    |> assign(:search_query, params["q"] || "")
  end

  defp parse_filter_param(nil, _valid_values), do: :all
  defp parse_filter_param("all", _valid_values), do: :all

  defp parse_filter_param(value, valid_values) do
    if value in valid_values, do: String.to_existing_atom(value), else: :all
  rescue
    ArgumentError -> :all
  end

  defp build_filter_url(socket, new_params) do
    current_params = %{
      capability: if(socket.assigns.selected_capability != :all, do: socket.assigns.selected_capability),
      status: if(socket.assigns.selected_status != :all, do: socket.assigns.selected_status),
      classification: if(socket.assigns.selected_classification != :all, do: socket.assigns.selected_classification),
      health: if(socket.assigns.selected_health != :all, do: socket.assigns.selected_health),
      q: if(socket.assigns.search_query != "", do: socket.assigns.search_query)
    }

    params =
      current_params
      |> Map.merge(new_params)
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    ~p"/apps?#{params}"
  end

  defp get_user_permissions(nil) do
    %{
      accessible_classifications: ["public"],
      accessible_capabilities: [
        "ops",
        "osint",
        "lean",
        "smalltalk",
        "analytics",
        "monitoring",
        "coordination",
        "intelligence"
      ]
    }
  end

  defp get_user_permissions(user) do
    %{
      accessible_classifications: get_accessible_classifications(user),
      accessible_capabilities: [
        "ops",
        "osint",
        "lean",
        "smalltalk",
        "analytics",
        "monitoring",
        "coordination",
        "intelligence"
      ]
    }
  end

  defp get_accessible_classifications(nil), do: ["public"]

  defp get_accessible_classifications(user) do
    # This would integrate with actual RBAC system
    case get_user_role(user) do
      :admin -> ["public", "internal", "confidential", "secret", "top_secret"]
      :analyst -> ["public", "internal", "confidential", "secret"]
      :agent -> ["public", "internal", "confidential"]
      _ -> ["public", "internal"]
    end
  end

  defp get_user_role(nil), do: :viewer

  defp get_user_role(user) do
    # Extract primary role from user - this would integrate with actual RBAC
    case user.role_bindings do
      [%{role: %{name: role_name}} | _] -> String.to_existing_atom(role_name)
      _ -> :viewer
    end

    # String.to_existing_atom/1 raises ArgumentError when the atom doesn't already exist.
  rescue
    _ in [ArgumentError] -> :viewer
  end

  defp can_view_app?(nil, _app), do: false

  defp can_view_app?(user, app) do
    accessible_levels = get_accessible_classifications(user)
    app.classification_level in accessible_levels
  end

  defp has_active_filters?(assigns) do
    assigns.selected_capability != :all or
      assigns.selected_status != :all or
      assigns.selected_classification != :all or
      assigns.selected_health != :all or
      assigns.search_query != ""
  end

  # Component functions
  defp sort_controls(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <span class="text-sm text-gray-400">Sort by:</span>
      <select
        phx-change="sort"
        phx-value-field={@sort_by}
        phx-value-order={@sort_order}
        class="text-sm border-white/10 rounded-md bg-white/5 text-white focus:ring-indigo-500 focus:border-indigo-500"
      >
        <option value="name" selected={@sort_by == :name}>Name</option>
        <option value="usage_count" selected={@sort_by == :usage_count}>Usage Count</option>
        <option value="user_rating" selected={@sort_by == :user_rating}>Rating</option>
        <option value="inserted_at" selected={@sort_by == :inserted_at}>Created Date</option>
      </select>
      <button
        phx-click="sort"
        phx-value-field={@sort_by}
        phx-value-order={if @sort_order == :asc, do: "desc", else: "asc"}
        class="p-1 text-gray-400 hover:text-gray-600 hover:text-gray-300"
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
