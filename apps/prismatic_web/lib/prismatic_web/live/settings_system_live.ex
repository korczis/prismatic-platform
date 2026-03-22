# TACH:EXEMPT - UI settings LiveView, no pure/benchmark logic
defmodule PrismaticWeb.SettingsSystemLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "System Settings")
     |> assign(:settings, get_system_settings())
     |> assign(:active_tab, "general")}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "System Settings")
    |> assign(:page_subtitle, "Configure system-wide settings and preferences")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <div class="p-6">
      <!-- Settings Navigation Tabs -->
      <div class="mb-6">
        <div class="border-b border-white/5">
          <nav class="-mb-px flex space-x-8" aria-label="Tabs">
            <button
              phx-click="switch_tab"
              phx-value-tab="general"
              class={"border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "general", do: "border-blue-500 text-blue-400 border-blue-400", else: "text-gray-500 hover:text-gray-400 hover:text-gray-300"}"}
            >
              General
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="storage"
              class={"border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "storage", do: "border-blue-500 text-blue-400 border-blue-400", else: "text-gray-500 hover:text-gray-400 hover:text-gray-300"}"}
            >
              Storage
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="performance"
              class={"border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "performance", do: "border-blue-500 text-blue-400 border-blue-400", else: "text-gray-500 hover:text-gray-400 hover:text-gray-300"}"}
            >
              Performance
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="logging"
              class={"border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "logging", do: "border-blue-500 text-blue-400 border-blue-400", else: "text-gray-500 hover:text-gray-400 hover:text-gray-300"}"}
            >
              Logging
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Settings Content -->
      <%= case @active_tab do %>
        <% "general" -> %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-white mb-4">General Settings</h3>

            <form phx-submit="save_general_settings" class="space-y-6">
              <div>
                <label
                  for="system_name"
                  class="block text-sm font-medium text-gray-300"
                >
                  System Name
                </label>
                <input
                  type="text"
                  id="system_name"
                  name="system_name"
                  value={@settings.general.system_name}
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div>
                <label
                  for="admin_email"
                  class="block text-sm font-medium text-gray-300"
                >
                  Administrator Email
                </label>
                <input
                  type="email"
                  id="admin_email"
                  name="admin_email"
                  value={@settings.general.admin_email}
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div>
                <label
                  for="timezone"
                  class="block text-sm font-medium text-gray-300"
                >
                  Default Timezone
                </label>
                <select
                  id="timezone"
                  name="timezone"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                >
                  <option value="UTC" selected={@settings.general.timezone == "UTC"}>UTC</option>
                  <option
                    value="America/New_York"
                    selected={@settings.general.timezone == "America/New_York"}
                  >
                    Eastern Time
                  </option>
                  <option
                    value="America/Chicago"
                    selected={@settings.general.timezone == "America/Chicago"}
                  >
                    Central Time
                  </option>
                  <option
                    value="America/Denver"
                    selected={@settings.general.timezone == "America/Denver"}
                  >
                    Mountain Time
                  </option>
                  <option
                    value="America/Los_Angeles"
                    selected={@settings.general.timezone == "America/Los_Angeles"}
                  >
                    Pacific Time
                  </option>
                </select>
              </div>

              <div class="flex items-center">
                <input
                  id="maintenance_mode"
                  name="maintenance_mode"
                  type="checkbox"
                  checked={@settings.general.maintenance_mode}
                  class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-white/10 rounded"
                />
                <label
                  for="maintenance_mode"
                  class="ml-2 block text-sm text-white text-gray-300"
                >
                  Maintenance Mode
                </label>
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save General Settings
              </button>
            </form>
          </div>
        <% "storage" -> %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-white mb-4">Storage Settings</h3>

            <form phx-submit="save_storage_settings" class="space-y-6">
              <div>
                <label
                  for="default_adapter"
                  class="block text-sm font-medium text-gray-300"
                >
                  Default Storage Adapter
                </label>
                <select
                  id="default_adapter"
                  name="default_adapter"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                >
                  <option value="ets" selected={@settings.storage.default_adapter == "ets"}>
                    ETS Cache
                  </option>
                  <option
                    value="postgresql"
                    selected={@settings.storage.default_adapter == "postgresql"}
                  >
                    PostgreSQL
                  </option>
                  <option
                    value="meilisearch"
                    selected={@settings.storage.default_adapter == "meilisearch"}
                  >
                    Meilisearch
                  </option>
                  <option value="kuzudb" selected={@settings.storage.default_adapter == "kuzudb"}>
                    KuzuDB
                  </option>
                </select>
              </div>

              <div>
                <label
                  for="backup_retention"
                  class="block text-sm font-medium text-gray-300"
                >
                  Backup Retention (days)
                </label>
                <input
                  type="number"
                  id="backup_retention"
                  name="backup_retention"
                  value={@settings.storage.backup_retention_days}
                  min="1"
                  max="365"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div class="flex items-center">
                <input
                  id="auto_backup"
                  name="auto_backup"
                  type="checkbox"
                  checked={@settings.storage.auto_backup_enabled}
                  class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-white/10 rounded"
                />
                <label for="auto_backup" class="ml-2 block text-sm text-white text-gray-300">
                  Enable Automatic Backups
                </label>
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save Storage Settings
              </button>
            </form>
          </div>
        <% "performance" -> %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-white mb-4">
              Performance Settings
            </h3>

            <form phx-submit="save_performance_settings" class="space-y-6">
              <div>
                <label
                  for="cache_size"
                  class="block text-sm font-medium text-gray-300"
                >
                  Cache Size (MB)
                </label>
                <input
                  type="number"
                  id="cache_size"
                  name="cache_size"
                  value={@settings.performance.cache_size_mb}
                  min="64"
                  max="8192"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div>
                <label
                  for="connection_pool_size"
                  class="block text-sm font-medium text-gray-300"
                >
                  Connection Pool Size
                </label>
                <input
                  type="number"
                  id="connection_pool_size"
                  name="connection_pool_size"
                  value={@settings.performance.connection_pool_size}
                  min="5"
                  max="100"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div>
                <label
                  for="query_timeout"
                  class="block text-sm font-medium text-gray-300"
                >
                  Query Timeout (seconds)
                </label>
                <input
                  type="number"
                  id="query_timeout"
                  name="query_timeout"
                  value={@settings.performance.query_timeout_seconds}
                  min="1"
                  max="300"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save Performance Settings
              </button>
            </form>
          </div>
        <% "logging" -> %>
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-white mb-4">Logging Settings</h3>

            <form phx-submit="save_logging_settings" class="space-y-6">
              <div>
                <label
                  for="log_level"
                  class="block text-sm font-medium text-gray-300"
                >
                  Log Level
                </label>
                <select
                  id="log_level"
                  name="log_level"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                >
                  <option value="debug" selected={@settings.logging.log_level == "debug"}>
                    Debug
                  </option>
                  <option value="info" selected={@settings.logging.log_level == "info"}>Info</option>
                  <option value="warn" selected={@settings.logging.log_level == "warn"}>
                    Warning
                  </option>
                  <option value="error" selected={@settings.logging.log_level == "error"}>
                    Error
                  </option>
                </select>
              </div>

              <div>
                <label
                  for="log_retention"
                  class="block text-sm font-medium text-gray-300"
                >
                  Log Retention (days)
                </label>
                <input
                  type="number"
                  id="log_retention"
                  name="log_retention"
                  value={@settings.logging.log_retention_days}
                  min="1"
                  max="90"
                  class="mt-1 block w-full px-3 py-2 border border-white/10 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 bg-white/5 border-white/5 text-white"
                />
              </div>

              <div class="flex items-center">
                <input
                  id="enable_audit_log"
                  name="enable_audit_log"
                  type="checkbox"
                  checked={@settings.logging.audit_log_enabled}
                  class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-white/10 rounded"
                />
                <label
                  for="enable_audit_log"
                  class="ml-2 block text-sm text-white text-gray-300"
                >
                  Enable Audit Logging
                </label>
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save Logging Settings
              </button>
            </form>
          </div>
      <% end %>
    </div>
    """
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_general_settings", params, socket) do
    updated =
      Map.merge(socket.assigns.settings.general, %{
        system_name: Map.get(params, "system_name", "Prismatic Platform"),
        admin_email: Map.get(params, "admin_email", "admin@prismatic.local"),
        timezone: Map.get(params, "timezone", "UTC"),
        maintenance_mode: Map.get(params, "maintenance_mode") == "true"
      })

    settings = Map.put(socket.assigns.settings, :general, updated)
    persist_settings(settings)

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> put_flash(:info, "General settings saved successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_storage_settings", params, socket) do
    updated =
      Map.merge(socket.assigns.settings.storage, %{
        default_adapter: Map.get(params, "default_adapter", "ets"),
        backup_retention_days: parse_integer(Map.get(params, "backup_retention", "30"), 30),
        auto_backup_enabled: Map.get(params, "auto_backup") == "true"
      })

    settings = Map.put(socket.assigns.settings, :storage, updated)
    persist_settings(settings)

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> put_flash(:info, "Storage settings saved successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_performance_settings", params, socket) do
    updated =
      Map.merge(socket.assigns.settings.performance, %{
        cache_size_mb: parse_integer(Map.get(params, "cache_size", "512"), 512),
        connection_pool_size: parse_integer(Map.get(params, "connection_pool_size", "20"), 20),
        query_timeout_seconds: parse_integer(Map.get(params, "query_timeout", "30"), 30)
      })

    settings = Map.put(socket.assigns.settings, :performance, updated)
    persist_settings(settings)

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> put_flash(:info, "Performance settings saved successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_logging_settings", params, socket) do
    updated =
      Map.merge(socket.assigns.settings.logging, %{
        log_level: Map.get(params, "log_level", "info"),
        log_retention_days: parse_integer(Map.get(params, "log_retention", "7"), 7),
        audit_log_enabled: Map.get(params, "enable_audit_log") == "true"
      })

    settings = Map.put(socket.assigns.settings, :logging, updated)
    persist_settings(settings)

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> put_flash(:info, "Logging settings saved successfully")}
  end

  @spec parse_integer(binary(), integer()) :: integer()
  defp parse_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> default
    end
  end

  defp parse_integer(_, default), do: default

  @settings_table :prismatic_system_settings

  defp persist_settings(settings) do
    try do
      if :ets.info(@settings_table) == :undefined do
        :ets.new(@settings_table, [:named_table, :public, :set])
      end

      :ets.insert(@settings_table, {:system_settings, settings})
    rescue
      ArgumentError -> :ok
    end
  end

  defp get_system_settings do
    try do
      case :ets.lookup(@settings_table, :system_settings) do
        [{:system_settings, settings}] -> settings
        _ -> default_settings()
      end
    rescue
      ArgumentError -> default_settings()
    end
  end

  defp default_settings do
    %{
      general: %{
        system_name: "Prismatic Platform",
        admin_email: "admin@prismatic.local",
        timezone: "UTC",
        maintenance_mode: false
      },
      storage: %{
        default_adapter: "ets",
        backup_retention_days: 30,
        auto_backup_enabled: true
      },
      performance: %{
        cache_size_mb: 512,
        connection_pool_size: 20,
        query_timeout_seconds: 30
      },
      logging: %{
        log_level: "info",
        log_retention_days: 7,
        audit_log_enabled: true
      }
    }
  end
end
