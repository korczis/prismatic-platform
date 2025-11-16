defmodule PrismaticWeb.SettingsSecurityLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Security Settings")
     |> assign(:security_settings, get_security_settings())
     |> assign(:active_tab, "authentication")}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Security Settings")
    |> assign(:page_subtitle, "Configure security policies and access controls")
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.page_header title={@page_title} subtitle={@page_subtitle} />

    <div class="p-6">
      <!-- Security Status Cards -->
      <div class="grid gap-6 mb-8 md:grid-cols-2 xl:grid-cols-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Security Score
              </p>
              <p class="text-lg font-semibold text-green-700 dark:text-green-400">
                95/100
              </p>
            </div>
            <div class="p-3 mr-4 text-green-500 bg-green-100 rounded-full dark:text-green-400 dark:bg-green-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Failed Logins
              </p>
              <p class="text-lg font-semibold text-red-700 dark:text-red-400">
                3
              </p>
            </div>
            <div class="p-3 mr-4 text-red-500 bg-red-100 rounded-full dark:text-red-400 dark:bg-red-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Active Sessions
              </p>
              <p class="text-lg font-semibold text-blue-700 dark:text-blue-400">
                12
              </p>
            </div>
            <div class="p-3 mr-4 text-blue-500 bg-blue-100 rounded-full dark:text-blue-400 dark:bg-blue-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" />
              </svg>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="mb-2 text-sm font-medium text-gray-600 dark:text-gray-400">
                Last Audit
              </p>
              <p class="text-lg font-semibold text-gray-700 dark:text-gray-200">
                2h ago
              </p>
            </div>
            <div class="p-3 mr-4 text-gray-500 bg-gray-100 rounded-full dark:text-gray-400 dark:bg-gray-500 dark:bg-opacity-10">
              <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Security Settings Tabs -->
      <div class="mb-6">
        <div class="border-b border-gray-200 dark:border-gray-700">
          <nav class="-mb-px flex space-x-8" aria-label="Tabs">
            <button
              phx-click="switch_tab"
              phx-value-tab="authentication"
              class={"border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "authentication", do: "border-blue-500 text-blue-600 dark:text-blue-400 dark:border-blue-400", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
            >
              Authentication
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="permissions"
              class={"border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "permissions", do: "border-blue-500 text-blue-600 dark:text-blue-400 dark:border-blue-400", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
            >
              Permissions
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="encryption"
              class={"border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "encryption", do: "border-blue-500 text-blue-600 dark:text-blue-400 dark:border-blue-400", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
            >
              Encryption
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="audit"
              class={"border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 whitespace-nowrap py-2 px-1 border-b-2 font-medium text-sm #{if @active_tab == "audit", do: "border-blue-500 text-blue-600 dark:text-blue-400 dark:border-blue-400", else: "text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"}"}
            >
              Audit & Monitoring
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <%= case @active_tab do %>
        <% "authentication" -> %>
          <div class="space-y-6">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Authentication Policies
              </h3>

              <form phx-submit="save_authentication_settings" class="space-y-6">
                <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                  <div>
                    <label
                      for="session_timeout"
                      class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                    >
                      Session Timeout (minutes)
                    </label>
                    <input
                      type="number"
                      id="session_timeout"
                      name="session_timeout"
                      value={@security_settings.authentication.session_timeout_minutes}
                      min="5"
                      max="1440"
                      class="mt-1 block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                    />
                  </div>

                  <div>
                    <label
                      for="max_login_attempts"
                      class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                    >
                      Max Login Attempts
                    </label>
                    <input
                      type="number"
                      id="max_login_attempts"
                      name="max_login_attempts"
                      value={@security_settings.authentication.max_login_attempts}
                      min="3"
                      max="10"
                      class="mt-1 block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                    />
                  </div>
                </div>

                <div class="space-y-4">
                  <div class="flex items-center">
                    <input
                      id="require_2fa"
                      name="require_2fa"
                      type="checkbox"
                      checked={@security_settings.authentication.require_2fa}
                      class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                    />
                    <label
                      for="require_2fa"
                      class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                    >
                      Require Two-Factor Authentication
                    </label>
                  </div>

                  <div class="flex items-center">
                    <input
                      id="force_password_change"
                      name="force_password_change"
                      type="checkbox"
                      checked={@security_settings.authentication.force_password_change}
                      class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                    />
                    <label
                      for="force_password_change"
                      class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                    >
                      Force Password Change on First Login
                    </label>
                  </div>

                  <div class="flex items-center">
                    <input
                      id="remember_me_enabled"
                      name="remember_me_enabled"
                      type="checkbox"
                      checked={@security_settings.authentication.remember_me_enabled}
                      class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                    />
                    <label
                      for="remember_me_enabled"
                      class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                    >
                      Enable "Remember Me" Option
                    </label>
                  </div>
                </div>

                <button
                  type="submit"
                  class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                >
                  Save Authentication Settings
                </button>
              </form>
            </div>
          </div>
        <% "permissions" -> %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Role-Based Access Control
            </h3>

            <div class="overflow-x-auto">
              <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
                <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                  <tr>
                    <th scope="col" class="px-6 py-3">Permission</th>
                    <th scope="col" class="px-6 py-3">Administrator</th>
                    <th scope="col" class="px-6 py-3">Manager</th>
                    <th scope="col" class="px-6 py-3">User</th>
                    <th scope="col" class="px-6 py-3">Viewer</th>
                  </tr>
                </thead>
                <tbody>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      System Administration
                    </td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                  </tr>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      User Management
                    </td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                  </tr>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">Data Access</td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                  </tr>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      Data Modification
                    </td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" checked class="text-blue-600" /></td>
                    <td class="px-6 py-4"><input type="checkbox" class="text-blue-600" /></td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        <% "encryption" -> %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Encryption Settings
            </h3>

            <form phx-submit="save_encryption_settings" class="space-y-6">
              <div>
                <label
                  for="encryption_algorithm"
                  class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                >
                  Encryption Algorithm
                </label>
                <select
                  id="encryption_algorithm"
                  name="encryption_algorithm"
                  class="mt-1 block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                >
                  <option
                    value="aes-256"
                    selected={@security_settings.encryption.algorithm == "aes-256"}
                  >
                    AES-256
                  </option>
                  <option
                    value="aes-128"
                    selected={@security_settings.encryption.algorithm == "aes-128"}
                  >
                    AES-128
                  </option>
                  <option
                    value="chacha20"
                    selected={@security_settings.encryption.algorithm == "chacha20"}
                  >
                    ChaCha20
                  </option>
                </select>
              </div>

              <div class="space-y-4">
                <div class="flex items-center">
                  <input
                    id="encrypt_at_rest"
                    name="encrypt_at_rest"
                    type="checkbox"
                    checked={@security_settings.encryption.encrypt_at_rest}
                    class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                  />
                  <label
                    for="encrypt_at_rest"
                    class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                  >
                    Enable Encryption at Rest
                  </label>
                </div>

                <div class="flex items-center">
                  <input
                    id="encrypt_in_transit"
                    name="encrypt_in_transit"
                    type="checkbox"
                    checked={@security_settings.encryption.encrypt_in_transit}
                    class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                  />
                  <label
                    for="encrypt_in_transit"
                    class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                  >
                    Enable Encryption in Transit (TLS)
                  </label>
                </div>
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save Encryption Settings
              </button>
            </form>
          </div>
        <% "audit" -> %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Audit & Monitoring</h3>

            <form phx-submit="save_audit_settings" class="space-y-6">
              <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div>
                  <label
                    for="audit_retention_days"
                    class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                  >
                    Audit Log Retention (days)
                  </label>
                  <input
                    type="number"
                    id="audit_retention_days"
                    name="audit_retention_days"
                    value={@security_settings.audit.retention_days}
                    min="30"
                    max="2555"
                    class="mt-1 block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  />
                </div>

                <div>
                  <label
                    for="alert_threshold"
                    class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                  >
                    Security Alert Threshold
                  </label>
                  <select
                    id="alert_threshold"
                    name="alert_threshold"
                    class="mt-1 block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  >
                    <option value="low" selected={@security_settings.audit.alert_threshold == "low"}>
                      Low
                    </option>
                    <option
                      value="medium"
                      selected={@security_settings.audit.alert_threshold == "medium"}
                    >
                      Medium
                    </option>
                    <option value="high" selected={@security_settings.audit.alert_threshold == "high"}>
                      High
                    </option>
                    <option
                      value="critical"
                      selected={@security_settings.audit.alert_threshold == "critical"}
                    >
                      Critical Only
                    </option>
                  </select>
                </div>
              </div>

              <div class="space-y-4">
                <div class="flex items-center">
                  <input
                    id="enable_real_time_monitoring"
                    name="enable_real_time_monitoring"
                    type="checkbox"
                    checked={@security_settings.audit.real_time_monitoring}
                    class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                  />
                  <label
                    for="enable_real_time_monitoring"
                    class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                  >
                    Enable Real-time Security Monitoring
                  </label>
                </div>

                <div class="flex items-center">
                  <input
                    id="audit_failed_logins"
                    name="audit_failed_logins"
                    type="checkbox"
                    checked={@security_settings.audit.log_failed_logins}
                    class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                  />
                  <label
                    for="audit_failed_logins"
                    class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                  >
                    Audit Failed Login Attempts
                  </label>
                </div>

                <div class="flex items-center">
                  <input
                    id="audit_data_access"
                    name="audit_data_access"
                    type="checkbox"
                    checked={@security_settings.audit.log_data_access}
                    class="h-4 w-4 text-blue-600 focus:ring-blue-500 border-gray-300 rounded"
                  />
                  <label
                    for="audit_data_access"
                    class="ml-2 block text-sm text-gray-900 dark:text-gray-300"
                  >
                    Audit Data Access Events
                  </label>
                </div>
              </div>

              <button
                type="submit"
                class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                Save Audit Settings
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
  def handle_event("save_authentication_settings", _params, socket) do
    # Implement save logic for authentication settings
    {:noreply, put_flash(socket, :info, "Authentication settings saved successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_encryption_settings", _params, socket) do
    # Implement save logic for encryption settings
    {:noreply, put_flash(socket, :info, "Encryption settings saved successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_audit_settings", _params, socket) do
    # Implement save logic for audit settings
    {:noreply, put_flash(socket, :info, "Audit settings saved successfully")}
  end

  defp get_security_settings do
    %{
      authentication: %{
        session_timeout_minutes: 30,
        max_login_attempts: 5,
        require_2fa: true,
        force_password_change: true,
        remember_me_enabled: false
      },
      encryption: %{
        algorithm: "aes-256",
        encrypt_at_rest: true,
        encrypt_in_transit: true
      },
      audit: %{
        retention_days: 90,
        alert_threshold: "medium",
        real_time_monitoring: true,
        log_failed_logins: true,
        log_data_access: true
      }
    }
  end
end
