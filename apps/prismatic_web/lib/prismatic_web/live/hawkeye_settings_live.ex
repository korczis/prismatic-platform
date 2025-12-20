defmodule PrismaticWeb.HawkeyeSettingsLive do
  @moduledoc """
  HAWKEYE Settings Page - Configuration and preferences (Issue #293)

  Settings interface for:
  - Tracking code configuration
  - Domain whitelist/blacklist
  - Email notifications
  - API keys and integrations
  - Data retention policies
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Settings")
     |> assign(:active_tab, :settings)
     |> assign(:active_section, "tracking")
     |> assign_settings()}
  end

  @impl true
  def handle_event("save_tracking", %{"tracking" => tracking_params}, socket) do
    # TODO: Save tracking settings to database
    # Convert string keys to atom keys to match existing settings structure
    atom_params = for {k, v} <- tracking_params, into: %{}, do: {String.to_existing_atom(k), v}

    {:noreply,
     socket
     |> put_flash(:info, "Tracking settings saved successfully")
     |> assign(
       :settings,
       put_in(socket.assigns.settings, [:tracking], Map.merge(socket.assigns.settings.tracking, atom_params))
     )}
  end

  @impl true
  def handle_event("save_notifications", %{"notifications" => notif_params}, socket) do
    # TODO: Save notification settings
    # Convert string keys to atom keys to match existing settings structure
    atom_params = for {k, v} <- notif_params, into: %{}, do: {String.to_existing_atom(k), v}

    {:noreply,
     socket
     |> put_flash(:info, "Notification settings saved successfully")
     |> assign(
       :settings,
       put_in(socket.assigns.settings, [:notifications], Map.merge(socket.assigns.settings.notifications, atom_params))
     )}
  end

  @impl true
  def handle_event("generate_api_key", _params, socket) do
    # TODO: Generate new API key
    new_key = "hawk_" <> Base.encode16(:crypto.strong_rand_bytes(24))

    {:noreply,
     socket
     |> put_flash(:info, "New API key generated")
     |> assign(:api_key, new_key)}
  end

  @impl true
  def handle_event("change_section", %{"section" => section}, socket) do
    {:noreply, assign(socket, :active_section, section)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div>
        <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Settings</h1>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          Manage your HAWKEYE configuration and preferences
        </p>
      </div>
      
    <!-- Settings Navigation -->
      <div class="border-b border-gray-200 dark:border-gray-700">
        <nav class="-mb-px flex space-x-8">
          <button
            phx-click="change_section"
            phx-value-section="tracking"
            class={
              "#{if @active_section == "tracking", do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"
            }
          >
            Tracking
          </button>
          <button
            phx-click="change_section"
            phx-value-section="notifications"
            class={
              "#{if @active_section == "notifications", do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"
            }
          >
            Notifications
          </button>
          <button
            phx-click="change_section"
            phx-value-section="integrations"
            class={
              "#{if @active_section == "integrations", do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"
            }
          >
            Integrations
          </button>
          <button
            phx-click="change_section"
            phx-value-section="data"
            class={
              "#{if @active_section == "data", do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"
            }
          >
            Data & Privacy
          </button>
        </nav>
      </div>
      
    <!-- Settings Content -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <%= if @active_section == "tracking" do %>
          <.tracking_section settings={@settings} />
        <% end %>
        <%= if @active_section == "notifications" do %>
          <.notifications_section settings={@settings} />
        <% end %>
        <%= if @active_section == "integrations" do %>
          <.integrations_section api_key={@api_key} />
        <% end %>
        <%= if @active_section == "data" do %>
          <.data_privacy_section settings={@settings} />
        <% end %>
      </div>
    </div>
    """
  end

  # Tracking Section

  defp tracking_section(assigns) do
    ~H"""
    <div class="p-6">
      <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-6">Tracking Configuration</h2>

      <form phx-submit="save_tracking" class="space-y-6">
        <!-- Tracking Code -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Tracking Code
          </label>
          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 font-mono text-sm overflow-x-auto">
            <pre class="text-gray-900 dark:text-gray-100"><code>&lt;script src="https://hawkeye.yoursite.com/track.js"
        data-tracking-id="HAWK-123456"
        async&gt;&lt;/script&gt;</code></pre>
          </div>
          <button
            type="button"
            class="mt-2 text-sm text-blue-600 dark:text-blue-400 hover:underline"
          >
            Copy to clipboard
          </button>
        </div>
        
    <!-- Domain Whitelist -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Allowed Domains
          </label>
          <textarea
            name="tracking[allowed_domains]"
            rows="4"
            class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
            placeholder="example.com&#10;app.example.com&#10;*.example.com"
          ><%= @settings.tracking.allowed_domains %></textarea>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            One domain per line. Use * for wildcards.
          </p>
        </div>
        
    <!-- Tracking Options -->
        <div class="space-y-4">
          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="tracking[track_page_views]"
                checked={@settings.tracking.track_page_views}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                Track page views
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Automatically track all page views
              </p>
            </div>
          </div>

          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="tracking[track_clicks]"
                checked={@settings.tracking.track_clicks}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                Track button clicks
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Track clicks on buttons and CTAs
              </p>
            </div>
          </div>

          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="tracking[track_forms]"
                checked={@settings.tracking.track_forms}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                Track form submissions
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Monitor form completion and submission
              </p>
            </div>
          </div>
        </div>
        
    <!-- Save Button -->
        <div class="flex justify-end">
          <button
            type="submit"
            class="px-4 py-2 bg-blue-600 text-white text-sm font-medium rounded-md hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            Save Changes
          </button>
        </div>
      </form>
    </div>
    """
  end

  # Notifications Section

  defp notifications_section(assigns) do
    ~H"""
    <div class="p-6">
      <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-6">
        Notification Preferences
      </h2>

      <form phx-submit="save_notifications" class="space-y-6">
        <!-- Email Notifications -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Email Address
          </label>
          <input
            type="email"
            name="notifications[email]"
            value={@settings.notifications.email}
            class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
            placeholder="you@example.com"
          />
        </div>
        
    <!-- Notification Types -->
        <div class="space-y-4">
          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="notifications[high_intent_visitors]"
                checked={@settings.notifications.high_intent_visitors}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                High-intent visitors
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Alert when high-intent visitors arrive
              </p>
            </div>
          </div>

          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="notifications[new_companies]"
                checked={@settings.notifications.new_companies}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                New companies
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Notify when a new company visits
              </p>
            </div>
          </div>

          <div class="flex items-start">
            <div class="flex items-center h-5">
              <input
                type="checkbox"
                name="notifications[weekly_summary]"
                checked={@settings.notifications.weekly_summary}
                class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
              />
            </div>
            <div class="ml-3">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                Weekly summary
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Receive weekly analytics summary
              </p>
            </div>
          </div>
        </div>

        <div class="flex justify-end">
          <button
            type="submit"
            class="px-4 py-2 bg-blue-600 text-white text-sm font-medium rounded-md hover:bg-blue-700"
          >
            Save Changes
          </button>
        </div>
      </form>
    </div>
    """
  end

  # Integrations Section

  defp integrations_section(assigns) do
    ~H"""
    <div class="p-6">
      <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-6">API & Integrations</h2>

      <div class="space-y-6">
        <!-- API Key -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            API Key
          </label>
          <div class="flex space-x-2">
            <input
              type="text"
              value={@api_key}
              readonly
              class="block flex-1 rounded-md border-gray-300 dark:border-gray-600 bg-gray-50 dark:bg-gray-900 text-gray-900 dark:text-white font-mono text-sm"
            />
            <button
              type="button"
              class="px-4 py-2 bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300 text-sm font-medium rounded-md hover:bg-gray-300 dark:hover:bg-gray-600"
            >
              Copy
            </button>
          </div>
          <button
            type="button"
            phx-click="generate_api_key"
            class="mt-2 text-sm text-blue-600 dark:text-blue-400 hover:underline"
          >
            Generate new key
          </button>
        </div>
        
    <!-- CRM Integration -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <h3 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            CRM Integration
          </h3>

          <div class="space-y-4">
            <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
              <div class="flex items-center space-x-3">
                <div class="flex-shrink-0">
                  <div class="w-10 h-10 bg-blue-100 dark:bg-blue-900 rounded flex items-center justify-center">
                    <span class="text-blue-600 dark:text-blue-400 font-semibold">SF</span>
                  </div>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">Salesforce</p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">Not connected</p>
                </div>
              </div>
              <button class="px-3 py-2 bg-blue-600 text-white text-sm font-medium rounded-md hover:bg-blue-700">
                Connect
              </button>
            </div>

            <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
              <div class="flex items-center space-x-3">
                <div class="flex-shrink-0">
                  <div class="w-10 h-10 bg-orange-100 dark:bg-orange-900 rounded flex items-center justify-center">
                    <span class="text-orange-600 dark:text-orange-400 font-semibold">HS</span>
                  </div>
                </div>
                <div>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">HubSpot</p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">Not connected</p>
                </div>
              </div>
              <button class="px-3 py-2 bg-blue-600 text-white text-sm font-medium rounded-md hover:bg-blue-700">
                Connect
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Data & Privacy Section

  defp data_privacy_section(assigns) do
    ~H"""
    <div class="p-6">
      <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-6">Data & Privacy</h2>

      <div class="space-y-6">
        <!-- Data Retention -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Data Retention Period
          </label>
          <select class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500">
            <option value="30">30 days</option>
            <option value="60">60 days</option>
            <option value="90" selected>90 days</option>
            <option value="180">180 days</option>
            <option value="365">1 year</option>
          </select>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            How long to keep visitor data
          </p>
        </div>
        
    <!-- GDPR Compliance -->
        <div class="border-t border-gray-200 dark:border-gray-700 pt-6">
          <h3 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            Privacy Compliance
          </h3>

          <div class="space-y-4">
            <div class="flex items-start">
              <div class="flex items-center h-5">
                <input
                  type="checkbox"
                  checked
                  class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
                />
              </div>
              <div class="ml-3">
                <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                  GDPR Compliance
                </label>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Anonymize IP addresses and respect DNT headers
                </p>
              </div>
            </div>

            <div class="flex items-start">
              <div class="flex items-center h-5">
                <input
                  type="checkbox"
                  checked
                  class="h-4 w-4 rounded border-gray-300 text-blue-600 focus:ring-blue-500"
                />
              </div>
              <div class="ml-3">
                <label class="text-sm font-medium text-gray-700 dark:text-gray-300">
                  Cookie Consent
                </label>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Require explicit consent before tracking
                </p>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Danger Zone -->
        <div class="border-t border-red-200 dark:border-red-900 pt-6">
          <h3 class="text-base font-medium text-red-600 dark:text-red-400 mb-4">Danger Zone</h3>

          <div class="p-4 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-900 rounded-lg">
            <p class="text-sm text-gray-700 dark:text-gray-300 mb-4">
              Delete all visitor data permanently. This action cannot be undone.
            </p>
            <button class="px-4 py-2 bg-red-600 text-white text-sm font-medium rounded-md hover:bg-red-700">
              Delete All Data
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp assign_settings(socket) do
    # Mock settings - replace with real database fetch
    settings = %{
      tracking: %{
        allowed_domains: "example.com\napp.example.com",
        track_page_views: true,
        track_clicks: true,
        track_forms: false
      },
      notifications: %{
        email: "user@example.com",
        high_intent_visitors: true,
        new_companies: true,
        weekly_summary: false
      },
      data: %{
        retention_days: 90,
        gdpr_compliance: true,
        cookie_consent: true
      }
    }

    api_key = "hawk_" <> Base.encode16(:crypto.strong_rand_bytes(24))

    socket
    |> assign(:settings, settings)
    |> assign(:api_key, api_key)
  end
end
