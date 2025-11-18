defmodule PrismaticWeb.Apps.SettingsLive do
  @moduledoc """
  Apps Settings LiveView.

  Provides interface for managing application settings including:
  - Application configuration
  - Environment variables
  - Feature flags
  - Security settings
  - Integration configurations
  - Deployment settings
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => app_id}, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "App Settings")
      |> assign(:current_page, :apps)
      |> assign(:app_id, app_id)
      |> assign(:active_tab, "general")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "general"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_settings", %{"settings" => settings_params}, socket) do
    socket =
      socket
      |> put_flash(:success, "Settings saved successfully")
      |> update(:app_settings, fn settings -> Map.merge(settings, settings_params) end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:apps}
          current_path={"/apps/#{@app_id}/settings"}
          page_title="App Settings"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"⚙️ Settings: #{@app_data.name}"}
          subtitle="Configure application settings and preferences"
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <.settings_content {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Content Components

  defp settings_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- General Settings -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          General Settings
        </h3>
        <form phx-submit="save_settings">
          <div class="space-y-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Application Name
              </label>
              <input
                type="text"
                name="settings[name]"
                value={@app_data.name}
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Description
              </label>
              <textarea
                name="settings[description]"
                rows="3"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              >{@app_data.description}</textarea>
            </div>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                  Environment
                </label>
                <select
                  name="settings[environment]"
                  class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                >
                  <option value="development">Development</option>
                  <option value="staging">Staging</option>
                  <option value="production" selected>Production</option>
                </select>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                  Log Level
                </label>
                <select
                  name="settings[log_level]"
                  class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
                >
                  <option value="debug">Debug</option>
                  <option value="info" selected>Info</option>
                  <option value="warning">Warning</option>
                  <option value="error">Error</option>
                </select>
              </div>
            </div>
            <div class="flex justify-end">
              <button
                type="submit"
                class="px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700"
              >
                Save Settings
              </button>
            </div>
          </div>
        </form>
      </div>
      
    <!-- Feature Flags -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Feature Flags
        </h3>
        <div class="space-y-4">
          <%= for flag <- @feature_flags do %>
            <div class="flex items-center justify-between">
              <div>
                <h4 class="text-sm font-medium text-gray-900 dark:text-white">
                  {flag.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  {flag.description}
                </p>
              </div>
              <label class="relative inline-flex items-center cursor-pointer">
                <input type="checkbox" checked={flag.enabled} class="sr-only peer" />
                <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-300 dark:peer-focus:ring-blue-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-blue-600">
                </div>
              </label>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Environment Variables -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Environment Variables
        </h3>
        <div class="text-center py-8">
          <div class="text-gray-500 dark:text-gray-400">
            <p class="text-lg mb-2">Environment configuration coming soon</p>
            <p class="text-sm">Environment variable management will be available here</p>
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
    |> load_app_data()
    |> load_app_settings()
    |> load_feature_flags()
  end

  defp load_app_data(socket) do
    # Mock app data
    app_data = %{
      id: socket.assigns.app_id,
      name: "OSINT Intelligence Platform",
      description: "Production cognitive application for OSINT analysis",
      type: "cognitive_app",
      version: "v2.1.3",
      status: :running
    }

    assign(socket, :app_data, app_data)
  end

  defp load_app_settings(socket) do
    settings = %{
      environment: "production",
      log_level: "info",
      debug_mode: false,
      cache_enabled: true
    }

    assign(socket, :app_settings, settings)
  end

  defp load_feature_flags(socket) do
    flags = [
      %{name: "Advanced Analytics", description: "Enable advanced analytics features", enabled: true},
      %{name: "Real-time Updates", description: "Enable real-time data updates", enabled: true},
      %{name: "Beta Features", description: "Enable experimental beta features", enabled: false},
      %{name: "Debug Mode", description: "Enable debug logging and tools", enabled: false}
    ]

    assign(socket, :feature_flags, flags)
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
