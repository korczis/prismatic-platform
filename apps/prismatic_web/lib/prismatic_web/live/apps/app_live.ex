defmodule PrismaticWeb.Apps.AppLive do
  @moduledoc """
  Individual App Detail LiveView for the Apps Registry.

  Features:
  - Detailed app information display
  - Real-time health and metrics updates
  - Launch functionality with usage tracking
  - Integration requirements and dependencies
  - Usage metrics visualization
  - Classification-based access control
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Apps
  alias PrismaticWeb.Components.AppsComponents

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"slug" => slug}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:registry")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:metrics")
    end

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

    result =
      try do
        Apps.get_app_by_slug(effective_user, slug)
      rescue
        error ->
          require Logger

          Logger.error("Failed to get app by slug '#{slug}': #{inspect(error)}")
          {:error, :database_error}
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while getting app '#{slug}': #{inspect(reason)}")
          {:error, :database_error}

        kind, reason ->
          require Logger

          Logger.error("Unexpected error getting app '#{slug}': #{inspect(kind)} - #{inspect(reason)}")
          {:error, :database_error}
      end

    case result do
      {:ok, app} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:app:#{app.id}")
        end

        socket =
          socket
          |> assign(:current_page, :apps)
          |> assign(:page_title, app.name)
          |> assign(:app, app)
          |> assign(:loading, false)
          |> assign(:user_permissions, get_user_permissions(user))

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "App not found")
          |> push_navigate(to: ~p"/apps")

        {:ok, socket}

      {:error, :unauthorized} ->
        socket =
          socket
          |> put_flash(:error, "You don't have permission to view this app")
          |> push_navigate(to: ~p"/apps")

        {:ok, socket}

      {:error, :database_error} ->
        socket =
          socket
          |> put_flash(:error, "Unable to load app data. Database may not be available.")
          |> push_navigate(to: ~p"/apps")

        {:ok, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("launch_app", _params, socket) do
    user = Map.get(socket.assigns, :current_user)
    app = socket.assigns.app

    # Record usage only if we have a real user
    result =
      if user do
        Apps.record_app_usage(user, app)
      else
        {:ok, app}
      end

    case result do
      {:ok, updated_app} ->
        socket =
          socket
          |> assign(:app, updated_app)
          |> put_flash(:info, "Launching #{app.name}...")
          |> push_navigate(to: app.route)

        {:noreply, socket}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to launch app")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    user = Map.get(socket.assigns, :current_user)
    app = socket.assigns.app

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

    result =
      try do
        Apps.get_app_by_slug(effective_user, app.slug)
      rescue
        error ->
          require Logger

          Logger.error("Failed to refresh app '#{app.slug}': #{inspect(error)}")
          {:error, :database_error}
      catch
        :exit, reason ->
          require Logger

          Logger.error("Database connection failed while refreshing app '#{app.slug}': #{inspect(reason)}")
          {:error, :database_error}

        kind, reason ->
          require Logger

          Logger.error("Unexpected error refreshing app '#{app.slug}': #{inspect(kind)} - #{inspect(reason)}")
          {:error, :database_error}
      end

    case result do
      {:ok, updated_app} ->
        socket = assign(socket, :app, updated_app)
        {:noreply, socket}

      {:error, :database_error} ->
        {:noreply, put_flash(socket, :error, "Unable to refresh app data. Database may not be available.")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to refresh app data")}
    end
  end

  # PubSub message handlers
  @impl true
  def handle_info({:app_updated, updated_app}, socket) do
    if socket.assigns.app.id == updated_app.id do
      socket = assign(socket, :app, updated_app)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:app_deleted, app_id}, socket) do
    if socket.assigns.app.id == app_id do
      socket =
        socket
        |> put_flash(:info, "This app has been removed")
        |> push_navigate(to: ~p"/apps")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:health_status_changed, updated_app}, socket) do
    if socket.assigns.app.id == updated_app.id do
      socket = assign(socket, :app, updated_app)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:metrics_updated, updated_app}, socket) do
    if socket.assigns.app.id == updated_app.id do
      socket = assign(socket, :app, updated_app)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:usage_recorded, updated_app}, socket) do
    if socket.assigns.app.id == updated_app.id do
      socket = assign(socket, :app, updated_app)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="space-y-6">
          <!-- Breadcrumb Navigation -->
          <nav class="flex" aria-label="Breadcrumb">
            <ol class="inline-flex items-center space-x-1 md:space-x-3">
              <li class="inline-flex items-center">
                <.link
                  navigate={~p"/"}
                  class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-indigo-600 dark:text-gray-400 dark:hover:text-white"
                >
                  <.icon name="hero-home" class="w-3 h-3 mr-2.5" /> Home
                </.link>
              </li>
              <li>
                <div class="flex items-center">
                  <.icon name="hero-chevron-right" class="w-3 h-3 text-gray-400 mx-1" />
                  <.link
                    navigate={~p"/apps"}
                    class="ml-1 text-sm font-medium text-gray-700 hover:text-indigo-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                  >
                    Apps
                  </.link>
                </div>
              </li>
              <li aria-current="page">
                <div class="flex items-center">
                  <.icon name="hero-chevron-right" class="w-3 h-3 text-gray-400 mx-1" />
                  <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                    {@app.name}
                  </span>
                </div>
              </li>
            </ol>
          </nav>
          
    <!-- App Header -->
          <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
            <div class="px-6 py-6">
              <div class="flex items-start justify-between">
                <div class="flex-1">
                  <div class="flex items-center space-x-3 mb-4">
                    <%= if @app.icon do %>
                      <div class="w-16 h-16 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-xl flex items-center justify-center text-white text-2xl font-bold shadow-lg">
                        {@app.icon}
                      </div>
                    <% else %>
                      <div class="w-16 h-16 bg-gradient-to-br from-indigo-500 to-purple-600 rounded-xl flex items-center justify-center text-white shadow-lg">
                        <.icon name="hero-squares-2x2" class="w-8 h-8" />
                      </div>
                    <% end %>
                    <div>
                      <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                        {@app.name}
                      </h1>
                      <%= if @app.summary do %>
                        <p class="text-lg text-gray-600 dark:text-gray-400 mt-1">
                          {@app.summary}
                        </p>
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Badges -->
                  <div class="flex flex-wrap gap-2 mb-4">
                    <AppsComponents.app_status_badge status={@app.status} />
                    <AppsComponents.health_status_badge health_status={@app.health_status} />
                    <AppsComponents.classification_badge classification={@app.classification_level} />
                    <%= if @app.is_featured do %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200">
                        ⭐ Featured
                      </span>
                    <% end %>
                    <%= if @app.is_beta do %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200">
                        🚧 Beta
                      </span>
                    <% end %>
                  </div>
                  
    <!-- Capabilities -->
                  <div class="flex flex-wrap gap-2">
                    <%= for capability <- @app.capabilities do %>
                      <AppsComponents.capability_badge capability={capability} />
                    <% end %>
                  </div>
                </div>
                
    <!-- Action Buttons -->
                <div class="flex flex-col space-y-3">
                  <button
                    phx-click="launch_app"
                    class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-colors duration-200"
                  >
                    <.icon name="hero-rocket-launch" class="w-5 h-5 mr-2" /> Launch App
                  </button>
                  <button
                    phx-click="refresh"
                    class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                  >
                    <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
                  </button>
                </div>
              </div>
            </div>
          </div>
          
    <!-- App Details Grid -->
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
            <!-- Main Content -->
            <div class="lg:col-span-2 space-y-6">
              <!-- Description -->
              <%= if @app.description do %>
                <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                    <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Description</h2>
                  </div>
                  <div class="px-6 py-4">
                    <p class="text-gray-700 dark:text-gray-300 leading-relaxed">
                      {@app.description}
                    </p>
                  </div>
                </div>
              <% end %>
              
    <!-- Usage Metrics -->
              <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Usage Metrics</h2>
                </div>
                <div class="px-6 py-4">
                  <AppsComponents.app_metrics_display app={@app} />
                </div>
              </div>
              
    <!-- Tags -->
              <%= if @app.tags && length(@app.tags) > 0 do %>
                <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                    <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Tags</h2>
                  </div>
                  <div class="px-6 py-4">
                    <div class="flex flex-wrap gap-2">
                      <%= for tag <- @app.tags do %>
                        <span class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                          {tag}
                        </span>
                      <% end %>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Sidebar -->
            <div class="space-y-6">
              <!-- App Information -->
              <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Information</h2>
                </div>
                <div class="px-6 py-4 space-y-4">
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Version</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">{@app.version}</dd>
                  </div>
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Route</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white font-mono">{@app.route}</dd>
                  </div>
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Created</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_datetime(@app.inserted_at)}
                    </dd>
                  </div>
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Updated</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_datetime(@app.updated_at)}
                    </dd>
                  </div>
                  <%= if @app.last_health_check_at do %>
                    <div>
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                        Last Health Check
                      </dt>
                      <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                        {format_datetime(@app.last_health_check_at)}
                      </dd>
                    </div>
                  <% end %>
                </div>
              </div>
              
    <!-- Requirements -->
              <%= if @app.requires_auth do %>
                <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                    <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Requirements</h2>
                  </div>
                  <div class="px-6 py-4">
                    <div class="flex items-center text-sm text-gray-700 dark:text-gray-300">
                      <.icon name="hero-lock-closed" class="w-4 h-4 mr-2 text-amber-500" /> Authentication required
                    </div>
                  </div>
                </div>
              <% end %>
              
    <!-- Configuration -->
              <%= if @app.config && map_size(@app.config) > 0 do %>
                <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700">
                  <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                    <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Configuration</h2>
                  </div>
                  <div class="px-6 py-4">
                    <AppsComponents.app_config_display config={@app.config} />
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

  # Private helper functions

  defp get_user_permissions(nil) do
    %{
      can_launch: false,
      accessible_classifications: ["public"]
    }
  end

  defp get_user_permissions(user) do
    %{
      can_launch: true,
      accessible_classifications: get_accessible_classifications(user)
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
  rescue
    _ -> :viewer
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end
end
