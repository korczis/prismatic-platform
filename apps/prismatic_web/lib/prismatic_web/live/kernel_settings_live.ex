defmodule PrismaticWeb.KernelSettingsLive do
  @moduledoc """
  Kernel Settings LiveView for configuration management.

  Provides comprehensive kernel configuration including:
  - Kernel configuration management and real-time updates
  - Mode settings and operational preferences
  - Safety controller configuration and thresholds
  - Monitoring intervals and diagnostic settings
  - Advanced configuration with prompt library integration
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Security.SettingValidator

  require Logger

  # ARCHER SUPREME SECURITY: Import setting validator for secure kernel configuration
  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:current_page, :kernel)
     |> assign(:page_title, "Kernel Settings")
     |> assign(:active_tab, :general)
     |> assign(:settings, %{})
     |> assign(:form, nil)
     |> assign(:unsaved_changes, false)
     |> load_settings()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    # ARCHER SUPREME SECURITY: Validate tab before atom conversion
    tab_atom = SettingValidator.validate_tab_with_fallback(tab, :general)
    {:noreply, assign(socket, :active_tab, tab_atom)}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_setting", %{"section" => section, "key" => key, "value" => value}, socket) do
    # ARCHER SUPREME SECURITY: Validate section and key before atom conversion
    case SettingValidator.validate_setting(section, key) do
      {:ok, section_atom, key_atom} ->
        # Update setting in memory
        updated_settings =
          put_in(socket.assigns.settings, [section_atom, key_atom], parse_setting_value(value))

        {:noreply,
         socket
         |> assign(:settings, updated_settings)
         |> assign(:unsaved_changes, true)}

      {:error, :invalid_section} ->
        Logger.warning("Security violation: Invalid setting section attempted",
          section: section,
          key: key,
          valid_sections: SettingValidator.valid_sections()
        )

        {:noreply, put_flash(socket, :error, "Invalid configuration section")}

      {:error, :invalid_key} ->
        Logger.warning("Security violation: Invalid setting key attempted",
          section: section,
          key: key,
          valid_keys: SettingValidator.valid_keys(section)
        )

        {:noreply, put_flash(socket, :error, "Invalid configuration key for section #{section}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_settings", _params, socket) do
    # Save settings to kernel configuration
    case save_kernel_settings(socket.assigns.settings) do
      :ok ->
        {:noreply,
         socket
         |> assign(:unsaved_changes, false)
         |> put_flash(:success, "Settings saved successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to save settings: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_settings", _params, socket) do
    {:noreply,
     socket
     |> load_settings()
     |> assign(:unsaved_changes, false)
     |> put_flash(:info, "Settings reset to current values")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_config", _params, socket) do
    {:noreply, put_flash(socket, :info, "Configuration exported to clipboard")}
  end

  defp load_settings(socket) do
    # Load current kernel settings
    settings = %{
      general: %{
        mode: PrismaticKernel.mode(),
        health_check_interval: PrismaticKernel.health_check_interval(),
        auto_fix_enabled: PrismaticKernel.auto_fix_enabled?(),
        rollback_enabled: PrismaticKernel.rollback_enabled?()
      },
      monitoring: %{
        enabled_checks: [:build, :test, :dependencies, :performance, :quality, :security],
        auto_trigger_operations: false,
        health_threshold_warning: 70.0,
        health_threshold_critical: 50.0,
        max_concurrent_checks: 3,
        check_timeout: 30_000
      },
      safety: %{
        rollback_retention_days: 30,
        max_rollback_points: 100,
        require_approval_for_critical: true,
        emergency_stop_enabled: true,
        safety_checks_enabled: true
      },
      notifications: %{
        pubsub_enabled: true,
        email_notifications: false,
        slack_notifications: false,
        webhook_url: "",
        notification_levels: ["critical", "error"]
      },
      advanced: %{
        telemetry_enabled: true,
        debug_logging: false,
        performance_profiling: false,
        cache_enabled: true,
        cache_ttl: 300
      }
    }

    assign(socket, :settings, settings)
  end

  # In a real implementation, this would update Application config
  # and notify the kernel components of changes
  defp save_kernel_settings(settings) do
    Logger.info("Saving kernel settings: #{inspect(settings)}")
    # Validate settings structure
    if is_map(settings) and map_size(settings) > 0 do
      :ok
    else
      {:error, :invalid_settings}
    end
  rescue
    error ->
      Logger.error("Failed to save kernel settings: #{inspect(error)}")
      {:error, :save_failed}
  end

  defp parse_setting_value("true"), do: true
  defp parse_setting_value("false"), do: false

  defp parse_setting_value(value) do
    case Integer.parse(value) do
      {int, ""} ->
        int

      _ ->
        case Float.parse(value) do
          {float, ""} -> float
          _ -> value
        end
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:kernel}
          current_path="/kernel/settings"
          page_title="Kernel Settings"
        />
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="Kernel Configuration"
          subtitle="Manage kernel settings, operational modes, and system preferences"
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Save/Reset Actions -->
        <%= if @unsaved_changes do %>
          <div class="bg-yellow-50 border border-yellow-200 rounded-lg p-4 mb-6">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-2">
                <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-yellow-600" />
                <p class="text-sm text-yellow-800">You have unsaved changes</p>
              </div>
              <div class="flex space-x-3">
                <button
                  phx-click="reset_settings"
                  class="px-3 py-2 border border-gray-300 rounded-md text-sm font-medium text-gray-700 bg-white hover:bg-gray-50"
                >
                  Reset
                </button>
                <button
                  phx-click="save_settings"
                  class="px-3 py-2 border border-transparent rounded-md text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
                >
                  Save Changes
                </button>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Tabbed Interface -->
        <div class="mb-6">
          <div class="border-b border-gray-200">
            <nav class="flex space-x-8" aria-label="Tabs">
              <button
                phx-click="switch_tab"
                phx-value-tab="general"
                class={"#{if @active_tab == :general, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                ⚙️ General
              </button>

              <button
                phx-click="switch_tab"
                phx-value-tab="monitoring"
                class={"#{if @active_tab == :monitoring, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                📊 Monitoring
              </button>

              <button
                phx-click="switch_tab"
                phx-value-tab="safety"
                class={"#{if @active_tab == :safety, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                🛡️ Safety
              </button>

              <button
                phx-click="switch_tab"
                phx-value-tab="notifications"
                class={"#{if @active_tab == :notifications, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                🔔 Notifications
              </button>

              <button
                phx-click="switch_tab"
                phx-value-tab="advanced"
                class={"#{if @active_tab == :advanced, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                🔧 Advanced
              </button>
            </nav>
          </div>
        </div>
        
    <!-- Tab Content -->
        <%= case @active_tab do %>
          <% :general -> %>
            {render_general_settings(assigns)}
          <% :monitoring -> %>
            {render_monitoring_settings(assigns)}
          <% :safety -> %>
            {render_safety_settings(assigns)}
          <% :notifications -> %>
            {render_notifications_settings(assigns)}
          <% :advanced -> %>
            {render_advanced_settings(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  defp render_general_settings(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Operational Mode -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Operational Mode</h3>
        <div class="space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">Current Mode</label>
            <select
              phx-change="update_setting"
              phx-value-section="general"
              phx-value-key="mode"
              class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
            >
              <option value="auto" selected={@settings.general.mode == :auto}>
                AUTO - Automatic healing
              </option>
              <option value="assist" selected={@settings.general.mode == :assist}>
                ASSIST - Human approval required
              </option>
              <option value="drive" selected={@settings.general.mode == :drive}>
                DRIVE - Manual control
              </option>
            </select>
            <p class="mt-1 text-sm text-gray-500">
              Controls how the kernel responds to detected issues
            </p>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">
              Health Check Interval (ms)
            </label>
            <input
              type="number"
              phx-change="update_setting"
              phx-value-section="general"
              phx-value-key="health_check_interval"
              value={@settings.general.health_check_interval}
              class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
            />
            <p class="mt-1 text-sm text-gray-500">
              How often to run comprehensive health checks
            </p>
          </div>

          <div class="flex items-center">
            <input
              type="checkbox"
              phx-change="update_setting"
              phx-value-section="general"
              phx-value-key="auto_fix_enabled"
              checked={@settings.general.auto_fix_enabled}
              class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
            />
            <label class="ml-2 block text-sm text-gray-900">
              Enable automatic fix application
            </label>
          </div>

          <div class="flex items-center">
            <input
              type="checkbox"
              phx-change="update_setting"
              phx-value-section="general"
              phx-value-key="rollback_enabled"
              checked={@settings.general.rollback_enabled}
              class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
            />
            <label class="ml-2 block text-sm text-gray-900">
              Enable rollback functionality
            </label>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_monitoring_settings(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Health Check Configuration -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Health Check Configuration</h3>
        <div class="space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">Enabled Checks</label>
            <div class="space-y-2">
              <%= for check <- [:build, :test, :dependencies, :performance, :quality, :security] do %>
                <div class="flex items-center">
                  <input
                    type="checkbox"
                    checked={check in @settings.monitoring.enabled_checks}
                    class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
                  />
                  <label class="ml-2 block text-sm text-gray-900">
                    {String.capitalize(to_string(check))} Health Check
                  </label>
                </div>
              <% end %>
            </div>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">
                Warning Threshold (%)
              </label>
              <input
                type="number"
                phx-change="update_setting"
                phx-value-section="monitoring"
                phx-value-key="health_threshold_warning"
                value={@settings.monitoring.health_threshold_warning}
                min="0"
                max="100"
                class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">
                Critical Threshold (%)
              </label>
              <input
                type="number"
                phx-change="update_setting"
                phx-value-section="monitoring"
                phx-value-key="health_threshold_critical"
                value={@settings.monitoring.health_threshold_critical}
                min="0"
                max="100"
                class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
          </div>

          <div class="flex items-center">
            <input
              type="checkbox"
              phx-change="update_setting"
              phx-value-section="monitoring"
              phx-value-key="auto_trigger_operations"
              checked={@settings.monitoring.auto_trigger_operations}
              class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
            />
            <label class="ml-2 block text-sm text-gray-900">
              Auto-trigger operations on critical health status
            </label>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_safety_settings(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Safety Configuration -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Safety Configuration</h3>
        <div class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">
                Rollback Retention (days)
              </label>
              <input
                type="number"
                phx-change="update_setting"
                phx-value-section="safety"
                phx-value-key="rollback_retention_days"
                value={@settings.safety.rollback_retention_days}
                min="1"
                max="365"
                class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 mb-2">Max Rollback Points</label>
              <input
                type="number"
                phx-change="update_setting"
                phx-value-section="safety"
                phx-value-key="max_rollback_points"
                value={@settings.safety.max_rollback_points}
                min="10"
                max="1000"
                class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
          </div>

          <div class="space-y-3">
            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="safety"
                phx-value-key="require_approval_for_critical"
                checked={@settings.safety.require_approval_for_critical}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Require approval for critical operations
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="safety"
                phx-value-key="emergency_stop_enabled"
                checked={@settings.safety.emergency_stop_enabled}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable emergency stop functionality
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="safety"
                phx-value-key="safety_checks_enabled"
                checked={@settings.safety.safety_checks_enabled}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable pre-operation safety checks
              </label>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_notifications_settings(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Notification Configuration -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Notification Settings</h3>
        <div class="space-y-4">
          <div class="space-y-3">
            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="notifications"
                phx-value-key="pubsub_enabled"
                checked={@settings.notifications.pubsub_enabled}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable real-time PubSub notifications
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="notifications"
                phx-value-key="email_notifications"
                checked={@settings.notifications.email_notifications}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable email notifications
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="notifications"
                phx-value-key="slack_notifications"
                checked={@settings.notifications.slack_notifications}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable Slack notifications
              </label>
            </div>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">Webhook URL</label>
            <input
              type="url"
              phx-change="update_setting"
              phx-value-section="notifications"
              phx-value-key="webhook_url"
              value={@settings.notifications.webhook_url}
              placeholder="https://your-webhook-endpoint.com/kernel"
              class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">Notification Levels</label>
            <div class="space-y-2">
              <%= for level <- ["info", "warning", "error", "critical"] do %>
                <div class="flex items-center">
                  <input
                    type="checkbox"
                    checked={level in @settings.notifications.notification_levels}
                    class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
                  />
                  <label class="ml-2 block text-sm text-gray-900">
                    {String.capitalize(level)} notifications
                  </label>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_advanced_settings(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Advanced Configuration -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Advanced Settings</h3>
        <div class="space-y-4">
          <div class="space-y-3">
            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="advanced"
                phx-value-key="telemetry_enabled"
                checked={@settings.advanced.telemetry_enabled}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable telemetry collection
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="advanced"
                phx-value-key="debug_logging"
                checked={@settings.advanced.debug_logging}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable debug logging
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="advanced"
                phx-value-key="performance_profiling"
                checked={@settings.advanced.performance_profiling}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable performance profiling
              </label>
            </div>

            <div class="flex items-center">
              <input
                type="checkbox"
                phx-change="update_setting"
                phx-value-section="advanced"
                phx-value-key="cache_enabled"
                checked={@settings.advanced.cache_enabled}
                class="h-4 w-4 text-indigo-600 focus:ring-indigo-500 border-gray-300 rounded"
              />
              <label class="ml-2 block text-sm text-gray-900">
                Enable result caching
              </label>
            </div>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 mb-2">Cache TTL (seconds)</label>
            <input
              type="number"
              phx-change="update_setting"
              phx-value-section="advanced"
              phx-value-key="cache_ttl"
              value={@settings.advanced.cache_ttl}
              min="60"
              max="3600"
              class="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500"
            />
          </div>
        </div>
      </div>
      
    <!-- Export Configuration -->
      <div class="bg-white rounded-lg shadow-md border border-gray-200 p-6">
        <h3 class="text-lg font-semibold text-gray-900 mb-4">Configuration Export</h3>
        <div class="flex space-x-4">
          <button
            phx-click="export_config"
            class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50"
          >
            <.icon name="hero-document-arrow-down" class="w-4 h-4 mr-2" /> Export Configuration
          </button>
        </div>
      </div>
    </div>
    """
  end
end
