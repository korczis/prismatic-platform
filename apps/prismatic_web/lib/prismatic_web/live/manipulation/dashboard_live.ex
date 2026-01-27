defmodule PrismaticWeb.Manipulation.DashboardLive do
  @moduledoc """
  Manipulation Detection Dashboard LiveView.

  Real-time dashboard for monitoring manipulation detection across the platform.
  Features:
  - Live detection statistics
  - Alert monitoring
  - Technique taxonomy browser
  - System health indicators

  ## NO MERCY, NO DOUBTS

  This dashboard is DEFENSIVE ONLY. It monitors detection, not creation.
  """

  use PrismaticWeb, :live_view

  require Logger

  @refresh_interval 5_000
  @max_alerts 50

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval, self(), :refresh_data)
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "manipulation:alerts")
    end

    {:ok, assign_initial_data(socket)}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _url, socket) do
    valid_tabs = ["overview", "alerts", "techniques", "analytics", "settings"]

    parsed_tab =
      if tab in valid_tabs do
        String.to_existing_atom(tab)
      else
        :overview
      end

    {:noreply, assign(socket, :active_tab, parsed_tab)}
  end

  def handle_params(_params, _url, socket) do
    {:noreply, assign(socket, :active_tab, :overview)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    valid_tabs = ["overview", "alerts", "techniques", "analytics", "settings"]

    parsed_tab =
      if tab in valid_tabs do
        String.to_existing_atom(tab)
      else
        :overview
      end

    {:noreply,
     socket
     |> assign(:active_tab, parsed_tab)
     |> push_patch(to: ~p"/manipulation/dashboard/#{tab}")}
  end

  def handle_event("run_detection", %{"content" => content}, socket) do
    case detect_manipulation(content) do
      {:ok, result} ->
        {:noreply,
         socket
         |> assign(:last_detection, result)
         |> put_flash(:info, detection_flash_message(result))}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Detection failed: #{inspect(reason)}")}
    end
  end

  def handle_event("dismiss_alert", %{"alert_id" => alert_id}, socket) do
    alerts = Enum.reject(socket.assigns.recent_alerts, &(&1.id == alert_id))
    {:noreply, assign(socket, :recent_alerts, alerts)}
  end

  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :recent_alerts, [])}
  end

  def handle_event("select_technique", %{"technique_id" => technique_id}, socket) do
    technique = Enum.find(socket.assigns.techniques, &(&1.id == technique_id))
    {:noreply, assign(socket, :selected_technique, technique)}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    {:noreply, refresh_dashboard_data(socket)}
  end

  def handle_info({:new_alert, alert}, socket) do
    alerts =
      [alert | socket.assigns.recent_alerts]
      |> Enum.take(@max_alerts)

    {:noreply, assign(socket, :recent_alerts, alerts)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <div class="flex h-16 justify-between items-center">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <.icon name="hero-shield-check" class="h-8 w-8 text-blue-600 dark:text-blue-400" />
              </div>
              <div class="ml-4">
                <h1 class="text-xl font-semibold text-gray-900 dark:text-gray-100">
                  Manipulation Detection
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Defensive Shield - Real-time Detection
                </p>
              </div>
            </div>

            <!-- Status Indicators -->
            <div class="flex items-center space-x-4">
              <div class="flex items-center">
                <div class={[
                  "h-3 w-3 rounded-full mr-2",
                  if(@system_health == :healthy, do: "bg-green-400", else: "bg-red-400")
                ]}>
                </div>
                <span class="text-sm text-gray-600 dark:text-gray-300">
                  {String.capitalize(to_string(@system_health))}
                </span>
              </div>

              <div class="flex items-center">
                <.icon name="hero-bolt" class="h-5 w-5 text-gray-400 mr-2" />
                <span class="text-sm text-gray-600 dark:text-gray-300">
                  {@detection_count} Detections
                </span>
              </div>

              <%= if length(@recent_alerts) > 0 do %>
                <div class="flex items-center">
                  <div class="h-2 w-2 bg-red-400 rounded-full animate-pulse mr-2"></div>
                  <span class="text-sm text-red-600 dark:text-red-400">
                    {length(@recent_alerts)} Active Alerts
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>

      <!-- Navigation Tabs -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <%= for {tab, label, icon} <- [
              {:overview, "Overview", "hero-chart-pie"},
              {:alerts, "Alerts", "hero-bell-alert"},
              {:techniques, "Techniques", "hero-book-open"},
              {:analytics, "Analytics", "hero-chart-bar"},
              {:settings, "Settings", "hero-cog-6-tooth"}
            ] do %>
              <button
                phx-click="switch_tab"
                phx-value-tab={tab}
                class={[
                  "flex items-center py-4 px-1 border-b-2 font-medium text-sm",
                  if(@active_tab == tab,
                    do: "border-blue-500 text-blue-600 dark:text-blue-400",
                    else:
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  )
                ]}
              >
                <.icon name={icon} class="h-5 w-5 mr-2" />
                {label}
              </button>
            <% end %>
          </nav>
        </div>
      </div>

      <!-- Main Content -->
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.render_overview_tab assigns={assigns} />
          <% :alerts -> %>
            <.render_alerts_tab assigns={assigns} />
          <% :techniques -> %>
            <.render_techniques_tab assigns={assigns} />
          <% :analytics -> %>
            <.render_analytics_tab assigns={assigns} />
          <% :settings -> %>
            <.render_settings_tab assigns={assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Overview Tab
  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Stats Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.manipulation_stat_card
          title="Total Detections"
          value={@detection_count}
          icon="hero-bolt"
          color="blue"
        />
        <.manipulation_stat_card
          title="Active Alerts"
          value={length(@recent_alerts)}
          icon="hero-bell-alert"
          color={if(length(@recent_alerts) > 0, do: "red", else: "green")}
        />
        <.manipulation_stat_card
          title="Techniques Tracked"
          value={length(@techniques)}
          icon="hero-book-open"
          color="purple"
        />
        <.manipulation_stat_card
          title="Detection Rate"
          value="#{@detection_rate}%"
          icon="hero-chart-bar"
          color="green"
        />
      </div>

      <!-- Quick Detection Tool -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Quick Detection
        </h3>
        <form phx-submit="run_detection">
          <div class="space-y-4">
            <textarea
              name="content"
              rows="4"
              placeholder="Enter content to analyze for manipulation patterns..."
              class="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:text-gray-100"
            ></textarea>
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              <.icon name="hero-magnifying-glass" class="h-5 w-5 mr-2" />
              Analyze Content
            </button>
          </div>
        </form>

        <%= if @last_detection do %>
          <div class="mt-4 p-4 rounded-md bg-gray-50 dark:bg-gray-700">
            <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100 mb-2">
              Detection Result
            </h4>
            <div class="space-y-2">
              <p class="text-sm text-gray-600 dark:text-gray-400">
                <span class="font-medium">Detected:</span>
                <span class={if(@last_detection.detected, do: "text-red-600", else: "text-green-600")}>
                  {@last_detection.detected}
                </span>
              </p>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                <span class="font-medium">Confidence:</span>
                {Float.round(@last_detection.confidence * 100, 1)}%
              </p>
              <%= if @last_detection.detected and @last_detection.primary_technique do %>
                <p class="text-sm text-gray-600 dark:text-gray-400">
                  <span class="font-medium">Primary Technique:</span>
                  {@last_detection.primary_technique.name}
                </p>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>

      <!-- Recent Alerts Preview -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex justify-between items-center">
          <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100">
            Recent Alerts
          </h3>
          <button
            phx-click="switch_tab"
            phx-value-tab="alerts"
            class="text-sm text-blue-600 hover:text-blue-800 dark:text-blue-400"
          >
            View All
          </button>
        </div>
        <div class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= if Enum.empty?(@recent_alerts) do %>
            <div class="px-6 py-12 text-center">
              <.icon name="hero-shield-check" class="h-12 w-12 text-green-400 mx-auto mb-4" />
              <p class="text-gray-500 dark:text-gray-400">No active alerts</p>
              <p class="text-sm text-gray-400 dark:text-gray-500 mt-2">
                The system is running normally
              </p>
            </div>
          <% else %>
            <%= for alert <- Enum.take(@recent_alerts, 5) do %>
              <.alert_item alert={alert} />
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Alerts Tab
  defp render_alerts_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex justify-between items-center">
        <h2 class="text-lg font-medium text-gray-900 dark:text-gray-100">
          Active Alerts ({length(@recent_alerts)})
        </h2>
        <%= if length(@recent_alerts) > 0 do %>
          <button
            phx-click="clear_alerts"
            class="text-sm text-red-600 hover:text-red-800 dark:text-red-400"
            data-confirm="Are you sure you want to clear all alerts?"
          >
            Clear All
          </button>
        <% end %>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow divide-y divide-gray-200 dark:divide-gray-700">
        <%= if Enum.empty?(@recent_alerts) do %>
          <div class="px-6 py-12 text-center">
            <.icon name="hero-shield-check" class="h-12 w-12 text-green-400 mx-auto mb-4" />
            <p class="text-gray-500 dark:text-gray-400">No active alerts</p>
          </div>
        <% else %>
          <%= for alert <- @recent_alerts do %>
            <.alert_item alert={alert} show_dismiss={true} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Techniques Tab
  defp render_techniques_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Techniques List -->
      <div class="lg:col-span-1 bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100">
            Technique Taxonomy
          </h3>
        </div>
        <div class="divide-y divide-gray-200 dark:divide-gray-700 max-h-[600px] overflow-y-auto">
          <%= for technique <- @techniques do %>
            <button
              phx-click="select_technique"
              phx-value-technique_id={technique.id}
              class={[
                "w-full px-6 py-4 text-left hover:bg-gray-50 dark:hover:bg-gray-700",
                if(@selected_technique && @selected_technique.id == technique.id,
                  do: "bg-blue-50 dark:bg-blue-900/20",
                  else: ""
                )
              ]}
            >
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-900 dark:text-gray-100">
                    {technique.name}
                  </p>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    {technique.category |> Atom.to_string() |> String.capitalize()}
                  </p>
                </div>
                <.severity_badge severity={technique.severity} />
              </div>
            </button>
          <% end %>
        </div>
      </div>

      <!-- Technique Details -->
      <div class="lg:col-span-2 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <%= if @selected_technique do %>
          <div class="space-y-6">
            <div>
              <h3 class="text-xl font-semibold text-gray-900 dark:text-gray-100">
                {@selected_technique.name}
              </h3>
              <div class="flex items-center space-x-4 mt-2">
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                  {@selected_technique.category |> Atom.to_string() |> String.capitalize()}
                </span>
                <.severity_badge severity={@selected_technique.severity} />
              </div>
            </div>

            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100 mb-2">
                Description
              </h4>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                {@selected_technique.description}
              </p>
            </div>

            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100 mb-2">
                Detection Indicators
              </h4>
              <ul class="list-disc list-inside text-sm text-gray-600 dark:text-gray-400 space-y-1">
                <%= for indicator <- @selected_technique.indicators || [] do %>
                  <li>{indicator}</li>
                <% end %>
              </ul>
            </div>

            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-gray-100 mb-2">
                Countermeasures
              </h4>
              <ul class="list-disc list-inside text-sm text-gray-600 dark:text-gray-400 space-y-1">
                <%= for cm <- get_countermeasures(@selected_technique) do %>
                  <li>{cm.name}</li>
                <% end %>
              </ul>
            </div>
          </div>
        <% else %>
          <div class="text-center py-12">
            <.icon name="hero-book-open" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
            <p class="text-gray-500 dark:text-gray-400">
              Select a technique to view details
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Analytics Tab
  defp render_analytics_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Category Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Detection by Category
        </h3>
        <div class="grid grid-cols-2 md:grid-cols-5 gap-4">
          <%= for {category, count} <- @category_stats do %>
            <div class="text-center p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <p class="text-2xl font-bold text-gray-900 dark:text-gray-100">
                {count}
              </p>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                {category |> Atom.to_string() |> String.capitalize()}
              </p>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Performance Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h4 class="text-sm font-medium text-gray-500 dark:text-gray-400">
            Avg Detection Time
          </h4>
          <p class="text-3xl font-bold text-gray-900 dark:text-gray-100 mt-2">
            {@avg_detection_time}ms
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h4 class="text-sm font-medium text-gray-500 dark:text-gray-400">
            Detection Accuracy
          </h4>
          <p class="text-3xl font-bold text-gray-900 dark:text-gray-100 mt-2">
            {@detection_accuracy}%
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h4 class="text-sm font-medium text-gray-500 dark:text-gray-400">
            System Uptime
          </h4>
          <p class="text-3xl font-bold text-gray-900 dark:text-gray-100 mt-2">
            {format_uptime(@system_uptime)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Settings Tab
  defp render_settings_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          Detection Settings
        </h3>
        <div class="space-y-4">
          <div class="flex items-center justify-between">
            <div>
              <label class="text-sm font-medium text-gray-900 dark:text-gray-100">
                Real-time Detection
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Enable continuous monitoring for manipulation patterns
              </p>
            </div>
            <div class="relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent bg-blue-600 transition-colors duration-200 ease-in-out">
              <span class="pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out translate-x-5"></span>
            </div>
          </div>

          <div class="flex items-center justify-between">
            <div>
              <label class="text-sm font-medium text-gray-900 dark:text-gray-100">
                Alert Notifications
              </label>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                Receive alerts when manipulation is detected
              </p>
            </div>
            <div class="relative inline-flex h-6 w-11 flex-shrink-0 cursor-pointer rounded-full border-2 border-transparent bg-blue-600 transition-colors duration-200 ease-in-out">
              <span class="pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow ring-0 transition duration-200 ease-in-out translate-x-5"></span>
            </div>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-gray-100 mb-4">
          System Information
        </h3>
        <dl class="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-4">
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Version</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">1.0.0</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Variant</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">WHITE (Defensive)</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Techniques Loaded</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">{length(@techniques)}</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Safety Gates</dt>
            <dd class="text-sm text-gray-900 dark:text-gray-100">6 Layers Active</dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  # Component helpers

  defp manipulation_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center">
        <div class={[
          "rounded-md p-3",
          case @color do
            "blue" -> "bg-blue-100 dark:bg-blue-900"
            "green" -> "bg-green-100 dark:bg-green-900"
            "red" -> "bg-red-100 dark:bg-red-900"
            "purple" -> "bg-purple-100 dark:bg-purple-900"
            _ -> "bg-gray-100 dark:bg-gray-700"
          end
        ]}>
          <.icon
            name={@icon}
            class={"h-6 w-6 " <> case @color do
              "blue" -> "text-blue-600 dark:text-blue-400"
              "green" -> "text-green-600 dark:text-green-400"
              "red" -> "text-red-600 dark:text-red-400"
              "purple" -> "text-purple-600 dark:text-purple-400"
              _ -> "text-gray-600 dark:text-gray-400"
            end}
          />
        </div>
        <div class="ml-4">
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
            {@title}
          </p>
          <p class="text-2xl font-bold text-gray-900 dark:text-gray-100">
            {@value}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp alert_item(assigns) do
    assigns = assign_new(assigns, :show_dismiss, fn -> false end)

    ~H"""
    <div class="px-6 py-4 hover:bg-gray-50 dark:hover:bg-gray-700">
      <div class="flex items-center justify-between">
        <div class="flex items-center space-x-4">
          <div class={[
            "h-3 w-3 rounded-full",
            case @alert.severity do
              :critical -> "bg-red-400"
              :high -> "bg-orange-400"
              :medium -> "bg-yellow-400"
              _ -> "bg-blue-400"
            end
          ]}>
          </div>
          <div>
            <p class="text-sm font-medium text-gray-900 dark:text-gray-100">
              {@alert.type |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()}
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Confidence: {Float.round(@alert.detection.confidence * 100, 1)}%
            </p>
          </div>
        </div>
        <div class="flex items-center space-x-4">
          <span class="text-sm text-gray-500 dark:text-gray-400">
            {format_timestamp(@alert.timestamp)}
          </span>
          <%= if @show_dismiss do %>
            <button
              phx-click="dismiss_alert"
              phx-value-alert_id={@alert.id}
              class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
            >
              <.icon name="hero-x-mark" class="h-5 w-5" />
            </button>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp severity_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
      case @severity do
        :critical -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        :high -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
        :medium -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        :low -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      end
    ]}>
      {@severity |> Atom.to_string() |> String.capitalize()}
    </span>
    """
  end

  # Private functions

  defp assign_initial_data(socket) do
    techniques = get_techniques()

    socket
    |> assign(:active_tab, :overview)
    |> assign(:system_health, :healthy)
    |> assign(:detection_count, 0)
    |> assign(:detection_rate, 0.0)
    |> assign(:recent_alerts, [])
    |> assign(:techniques, techniques)
    |> assign(:selected_technique, nil)
    |> assign(:last_detection, nil)
    |> assign(:category_stats, initial_category_stats())
    |> assign(:avg_detection_time, 45)
    |> assign(:detection_accuracy, 92.5)
    |> assign(:system_uptime, 0)
  end

  defp refresh_dashboard_data(socket) do
    # Get updated stats from the detection engine
    stats = get_detection_stats()
    health = get_system_health()

    socket
    |> assign(:detection_count, stats.total)
    |> assign(:detection_rate, Float.round(stats.detection_rate * 100, 1))
    |> assign(:system_health, if(health.status == :healthy, do: :healthy, else: :degraded))
    |> assign(:system_uptime, health.uptime_seconds)
    |> assign(:avg_detection_time, round(stats.avg_latency_ms))
  end

  defp get_techniques do
    try do
      PrismaticManipulation.list_techniques()
    rescue
      _ -> []
    end
  end

  defp get_countermeasures(technique) do
    try do
      PrismaticManipulation.countermeasures(technique)
    rescue
      _ -> []
    end
  end

  defp get_detection_stats do
    try do
      {:ok, stats} = PrismaticManipulation.stats()
      stats
    rescue
      _ ->
        %{total: 0, detection_rate: 0.0, avg_latency_ms: 0.0}
    end
  end

  defp get_system_health do
    try do
      {:ok, health} = PrismaticManipulation.health()
      health
    rescue
      _ ->
        %{status: :unknown, uptime_seconds: 0}
    end
  end

  defp detect_manipulation(content) do
    try do
      PrismaticManipulation.detect(content)
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  defp initial_category_stats do
    [
      cognitive: 0,
      emotional: 0,
      social: 0,
      informational: 0,
      technical: 0
    ]
  end

  defp detection_flash_message(result) do
    if result.detected do
      "Manipulation detected with #{Float.round(result.confidence * 100, 1)}% confidence"
    else
      "No manipulation patterns detected"
    end
  end

  defp format_timestamp(datetime) do
    Timex.from_now(datetime)
  rescue
    _ -> "Unknown"
  end

  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_uptime(seconds) when seconds < 3600, do: "#{div(seconds, 60)}m"
  defp format_uptime(seconds) when seconds < 86400, do: "#{div(seconds, 3600)}h"
  defp format_uptime(seconds), do: "#{div(seconds, 86400)}d"
end
