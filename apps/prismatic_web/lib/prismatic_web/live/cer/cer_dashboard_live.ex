defmodule PrismaticWeb.CerDashboardLive do
  @moduledoc """
  CER Compliance Dashboard with real-time monitoring.

  ## Features

  - **Overview**: Compliance metrics, risk distribution, recent alerts
  - **Screening**: Employee screening results, batch operations
  - **Vetting**: Supplier vetting status, due diligence tracking
  - **Risk**: Risk assessment visualization, epistemic decision tree
  - **Monitoring**: Active monitors, alert history, detection latency

  ## Tabs

  1. **Overview** - Compliance dashboard with key metrics
  2. **Screening** - Employee screening management
  3. **Vetting** - Supplier vetting tracking
  4. **Risk** - Risk assessment visualization
  5. **Monitoring** - Continuous monitoring status

  ## Real-Time Updates

  Dashboard subscribes to:
  - `cer:metrics` - Dashboard metrics updates
  - `cer:alerts` - New alert notifications
  - `cer:screening` - Screening completion events
  - `cer:vetting` - Vetting completion events

  ## Usage

  Navigate to: `/cer/dashboard`
  """

  use PrismaticWeb, :live_view

  require Logger

  # 30 seconds refresh interval
  @update_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    # Initialize with default data immediately (no loading state)
    socket =
      socket
      |> assign(:page_title, "CER Compliance Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:time_range, :last_24h)
      |> assign(:locale, "cs")
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:metrics, default_metrics())
      |> assign(:alerts, [])
      |> assign(:screenings, [])
      |> assign(:vettings, [])
      |> assign(:monitors, [])
      |> assign(:last_vetting, nil)
      |> assign(:last_screening, nil)

    if connected?(socket) do
      # Subscribe to CER real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:alerts")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:screening")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cer:vetting")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @update_interval)

      # Load real data after connection
      {:ok, load_dashboard_data(socket)}
    else
      {:ok, socket}
    end
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")

    socket =
      socket
      |> assign(:active_tab, tab)
      |> load_tab_data(tab)

    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/cer?tab=#{tab}")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_language", _params, socket) do
    new_locale = if socket.assigns.locale == "cs", do: "en", else: "cs"
    {:noreply, assign(socket, :locale, new_locale)}
  end

  @impl true
  def handle_event("screen_employee", %{"name" => name} = params, socket) do
    screening_params = %{
      name: name,
      birth_date: parse_date(params["birth_date"]),
      position: params["position"],
      access_level: parse_access_level(params["access_level"])
    }

    case PrismaticCer.screen_employee(screening_params) do
      {:ok, result} ->
        socket =
          socket
          |> assign(:last_screening, result)
          |> put_flash(:info, "Screening complete: #{result.risk_level} risk")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Screening failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("vet_supplier", %{"ico" => ico} = params, socket) do
    opts = [
      depth: String.to_existing_atom(params["depth"] || "standard"),
      include_subsidiaries: params["include_subsidiaries"] == "true"
    ]

    case PrismaticCer.vet_supplier(ico, opts) do
      {:ok, result} ->
        # Reload vettings list from cache to include the new result
        vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)

        socket =
          socket
          |> assign(:last_vetting, result)
          |> assign(:vettings, vettings)
          |> put_flash(:info, "Vetting complete: #{result.risk_level} risk")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Vetting failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("start_monitoring", %{"entity_id" => entity_id} = params, socket) do
    opts = [
      alert_threshold: String.to_existing_atom(params["threshold"] || "medium"),
      check_interval: String.to_integer(params["interval"] || "60"),
      webhook_url: params["webhook_url"]
    ]

    case PrismaticCer.start_monitoring(entity_id, opts) do
      {:ok, monitor_id} ->
        socket =
          socket
          |> load_tab_data("monitoring")
          |> put_flash(:info, "Monitoring started: #{monitor_id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("stop_monitoring", %{"monitor_id" => monitor_id}, socket) do
    case PrismaticCer.stop_monitoring(monitor_id) do
      :ok ->
        socket =
          socket
          |> load_tab_data("monitoring")
          |> put_flash(:info, "Monitoring stopped")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to stop monitoring: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("generate_report", %{"entity_id" => entity_id, "type" => type} = params, socket) do
    report_type = String.to_existing_atom(type)

    opts = [
      format: String.to_existing_atom(params["format"] || "html")
    ]

    case PrismaticCer.generate_report(entity_id, report_type, opts) do
      {:ok, report} ->
        {:noreply, put_flash(socket, :info, "Report generated: #{report.path}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Report failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @update_interval)

    socket = load_dashboard_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:cer_metrics, metrics}, socket) do
    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  def handle_info({:cer_alert, alert}, socket) do
    alerts = Enum.take([alert | socket.assigns[:alerts] || []], 50)

    socket =
      socket
      |> assign(:alerts, alerts)
      |> put_flash(:warning, "New alert: #{alert.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:screening_complete, result}, socket) do
    {:noreply, assign(socket, :last_screening, result)}
  end

  @impl true
  def handle_info({:vetting_complete, result}, socket) do
    {:noreply, assign(socket, :last_vetting, result)}
  end

  ## Private Functions

  defp load_dashboard_data(socket) do
    case PrismaticCer.get_dashboard_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:metrics, metrics)
        |> assign(:alerts, [])
        |> assign(:screenings, [])
        |> assign(:vettings, [])
        |> assign(:monitors, [])
        |> assign(:loading, false)
        |> assign(:error, nil)

      {:error, reason} ->
        Logger.error("[CerDashboard] Failed to load metrics: #{inspect(reason)}")

        socket
        |> assign(:metrics, default_metrics())
        |> assign(:loading, false)
        |> assign(:error, "Failed to load dashboard data")
    end
  end

  defp load_tab_data(socket, "overview") do
    socket
  end

  defp load_tab_data(socket, "screening") do
    # Load recent screenings from cache
    screenings = PrismaticCer.Screening.list_recent_screenings(limit: 20)
    assign(socket, :screenings, screenings)
  end

  defp load_tab_data(socket, "vetting") do
    # Load recent vettings from cache
    vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)
    assign(socket, :vettings, vettings)
  end

  defp load_tab_data(socket, "risk") do
    # Load risk assessments
    socket
  end

  defp load_tab_data(socket, "monitoring") do
    # Load active monitors
    assign(socket, :monitors, [])
  end

  defp load_tab_data(socket, _), do: socket

  defp default_metrics do
    %{
      total_entities: 0,
      compliance_rate: 0.0,
      risk_distribution: %{minimal: 0, low: 0, medium: 0, high: 0, critical: 0},
      screenings_today: 0,
      vettings_today: 0,
      active_monitors: 0,
      alerts_today: 0
    }
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_access_level(nil), do: :standard
  defp parse_access_level(""), do: :standard
  defp parse_access_level(level), do: String.to_existing_atom(level)

  defp format_datetime(nil), do: "-"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%d.%m.%Y %H:%M")
  end

  defp format_datetime(other), do: to_string(other)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                {t(@locale, :dashboard_title)}
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                {t(@locale, :dashboard_subtitle)}
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <!-- Language Toggle -->
              <button
                phx-click="toggle_language"
                class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M3 5h12M9 3v2m1.048 9.5A18.022 18.022 0 016.412 9m6.088 9h7M11 21l5-10 5 10M12.751 5C11.783 10.77 8.07 15.61 3 18.129"
                  />
                </svg>
                {if @locale == "cs", do: "English", else: "Čeština"}
              </button>
              <!-- Refresh Button -->
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                {t(@locale, :refresh)}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="-mb-px flex space-x-8">
            <.tab_button tab="overview" active_tab={@active_tab} label={t(@locale, :tab_overview)} />
            <.tab_button tab="screening" active_tab={@active_tab} label={t(@locale, :tab_screening)} />
            <.tab_button tab="vetting" active_tab={@active_tab} label={t(@locale, :tab_vetting)} />
            <.tab_button tab="risk" active_tab={@active_tab} label={t(@locale, :tab_risk)} />
            <.tab_button tab="monitoring" active_tab={@active_tab} label={t(@locale, :tab_monitoring)} />
          </nav>
        </div>
      </div>
      
    <!-- Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <.loading_spinner locale={@locale} />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab metrics={@metrics} alerts={@alerts} locale={@locale} />
            <% "screening" -> %>
              <.screening_tab screenings={@screenings} last_screening={assigns[:last_screening]} locale={@locale} />
            <% "vetting" -> %>
              <.vetting_tab vettings={@vettings} last_vetting={assigns[:last_vetting]} locale={@locale} />
            <% "risk" -> %>
              <.risk_tab metrics={@metrics} locale={@locale} />
            <% "monitoring" -> %>
              <.monitoring_tab monitors={@monitors} alerts={@alerts} locale={@locale} />
            <% _ -> %>
              <.overview_tab metrics={@metrics} alerts={@alerts} locale={@locale} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Tab Button
  defp tab_button(assigns) do
    active_class =
      if assigns.tab == assigns.active_tab do
        "border-blue-500 text-blue-600 dark:text-blue-400"
      else
        "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
      end

    assigns = assign(assigns, :class, active_class)

    ~H"""
    <button
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={"whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm #{@class}"}
    >
      {@label}
    </button>
    """
  end

  # Component: Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex items-center justify-center py-12">
      <svg
        class="animate-spin h-8 w-8 text-blue-600"
        xmlns="http://www.w3.org/2000/svg"
        fill="none"
        viewBox="0 0 24 24"
      >
        <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
        <path
          class="opacity-75"
          fill="currentColor"
          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
        >
        </path>
      </svg>
      <span class="ml-2 text-gray-600 dark:text-gray-400">{t(@locale, :loading)}</span>
    </div>
    """
  end

  # Component: Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Metrics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title={t(@locale, :total_entities)}
          value={@metrics.total_entities}
          icon="users"
          color="blue"
        />
        <.metric_card
          title={t(@locale, :compliance_rate)}
          value={"#{Float.round(@metrics.compliance_rate * 100, 1)}%"}
          icon="shield-check"
          color="green"
        />
        <.metric_card
          title={t(@locale, :active_monitors)}
          value={@metrics.active_monitors}
          icon="eye"
          color="purple"
        />
        <.metric_card
          title={t(@locale, :todays_alerts)}
          value={@metrics.alerts_today}
          icon="bell"
          color={if @metrics.alerts_today > 0, do: "red", else: "gray"}
        />
      </div>
      
    <!-- Risk Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_distribution)}
        </h3>
        <div class="grid grid-cols-5 gap-4">
          <.risk_bar level={t(@locale, :minimal)} count={@metrics.risk_distribution.minimal} color="green" />
          <.risk_bar level={t(@locale, :low)} count={@metrics.risk_distribution.low} color="blue" />
          <.risk_bar level={t(@locale, :medium)} count={@metrics.risk_distribution.medium} color="yellow" />
          <.risk_bar level={t(@locale, :high)} count={@metrics.risk_distribution.high} color="orange" />
          <.risk_bar level={t(@locale, :critical)} count={@metrics.risk_distribution.critical} color="red" />
        </div>
      </div>
      
    <!-- Recent Alerts -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :recent_alerts)}
        </h3>
        <%= if @alerts == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_recent_alerts)}
          </p>
        <% else %>
          <div class="space-y-3">
            <%= for alert <- Enum.take(@alerts, 5) do %>
              <.alert_item alert={alert} />
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :quick_actions)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            phx-click="switch_tab"
            phx-value-tab="screening"
            class="flex items-center p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg hover:bg-blue-100 dark:hover:bg-blue-900/40 transition"
          >
            <div class="p-2 bg-blue-100 dark:bg-blue-800 rounded-lg">
              <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :screen_employee)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">CER §15</p>
            </div>
          </button>

          <button
            phx-click="switch_tab"
            phx-value-tab="vetting"
            class="flex items-center p-4 bg-green-50 dark:bg-green-900/20 rounded-lg hover:bg-green-100 dark:hover:bg-green-900/40 transition"
          >
            <div class="p-2 bg-green-100 dark:bg-green-800 rounded-lg">
              <svg class="w-6 h-6 text-green-600 dark:text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :vet_supplier)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">CER §18</p>
            </div>
          </button>

          <button
            phx-click="switch_tab"
            phx-value-tab="monitoring"
            class="flex items-center p-4 bg-purple-50 dark:bg-purple-900/20 rounded-lg hover:bg-purple-100 dark:hover:bg-purple-900/40 transition"
          >
            <div class="p-2 bg-purple-100 dark:bg-purple-800 rounded-lg">
              <svg
                class="w-6 h-6 text-purple-600 dark:text-purple-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                />
              </svg>
            </div>
            <div class="ml-4 text-left">
              <p class="font-medium text-gray-900 dark:text-white">{t(@locale, :start_monitoring)}</p>
              <p class="text-sm text-gray-500 dark:text-gray-400">NIS2 §14</p>
            </div>
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Component: Screening Tab
  defp screening_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Screening Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :employee_screening_title)}
        </h3>
        <form phx-submit="screen_employee" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :full_name)} *
              </label>
              <input
                type="text"
                name="name"
                required
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="Jan Novák"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :birth_date)}
              </label>
              <input
                type="date"
                name="birth_date"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :position)}
              </label>
              <input
                type="text"
                name="position"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder={t(@locale, :position_placeholder)}
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :access_level)}
              </label>
              <select
                name="access_level"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="standard">{t(@locale, :standard)}</option>
                <option value="elevated">{t(@locale, :elevated)}</option>
                <option value="critical">{t(@locale, :critical)}</option>
              </select>
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              {t(@locale, :start_screening)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Last Screening Result -->
      <%= if @last_screening do %>
        <.screening_result result={@last_screening} locale={@locale} />
      <% end %>
      
    <!-- Recent Screenings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :recent_screenings)}
        </h3>
        <%= if @screenings == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_screenings)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :name)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :position)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :risk_level)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :status)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :date)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for screening <- @screenings do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">{screening.name}</td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {screening.metadata[:position] || "-"}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={screening.risk_level} /></td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.compliance_badge compliant={screening.compliant} locale={@locale} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {format_datetime(screening.screened_at)}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Vetting Tab
  defp vetting_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Vetting Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :supplier_vetting_title)}
        </h3>
        <form phx-submit="vet_supplier" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :company_ico)} *
              </label>
              <input
                type="text"
                name="ico"
                required
                pattern="[0-9]{8}"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="12345678"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :vetting_depth)}
              </label>
              <select
                name="depth"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="basic">{t(@locale, :basic)}</option>
                <option value="standard" selected>{t(@locale, :standard)}</option>
                <option value="comprehensive">{t(@locale, :comprehensive)}</option>
              </select>
            </div>
            <div class="flex items-end">
              <label class="flex items-center">
                <input
                  type="checkbox"
                  name="include_subsidiaries"
                  value="true"
                  class="rounded border-gray-300 text-blue-600 shadow-sm focus:border-blue-500 focus:ring-blue-500"
                />
                <span class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  {t(@locale, :include_subsidiaries)}
                </span>
              </label>
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              {t(@locale, :start_vetting)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Last Vetting Result -->
      <%= if @last_vetting do %>
        <.vetting_result result={@last_vetting} locale={@locale} />
      <% end %>
      
    <!-- Recent Vettings -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :recent_vettings)}
        </h3>
        <%= if @vettings == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_vettings)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :ico)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :company)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :risk_level)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :status)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :date)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for vetting <- @vettings do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {vetting.ico}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {vetting.company_name}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={vetting.risk_level} /></td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.compliance_badge compliant={vetting.compliant} locale={@locale} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {vetting.vetted_at}
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Risk Tab
  defp risk_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Risk Overview -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_overview)}
        </h3>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Risk Levels Explanation -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              {t(@locale, :risk_level_definitions)}
            </h4>
            <div class="space-y-3">
              <.risk_level_item level="minimal" score="0.0-0.1" description={t(@locale, :no_issues_found)} compliant={true} />
              <.risk_level_item level="low" score="0.1-0.3" description={t(@locale, :minor_issues)} compliant={true} />
              <.risk_level_item level="medium" score="0.3-0.5" description={t(@locale, :some_concerns)} compliant={true} />
              <.risk_level_item
                level="high"
                score="0.5-0.7"
                description={t(@locale, :significant_concerns)}
                compliant={false}
              />
              <.risk_level_item level="critical" score="0.7-1.0" description={t(@locale, :major_issues)} compliant={false} />
            </div>
          </div>
          
    <!-- Compliance Threshold -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              {t(@locale, :compliance_thresholds)}
            </h4>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-2">
                <span class="text-sm text-gray-600 dark:text-gray-400">{t(@locale, :compliant)}</span>
                <span class="text-sm font-medium text-green-600 dark:text-green-400">≤ 0.5</span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2.5">
                <div
                  class="bg-gradient-to-r from-green-500 via-yellow-500 to-red-500 h-2.5 rounded-full"
                  style="width: 100%"
                >
                </div>
              </div>
              <div class="flex justify-between mt-1 text-xs text-gray-500">
                <span>0.0</span>
                <span class="text-yellow-600 font-medium">0.5 ({t(@locale, :threshold)})</span>
                <span>1.0</span>
              </div>
            </div>
            <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
              {t(@locale, :compliance_explanation)}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Risk Distribution Chart Placeholder -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :risk_distribution_analysis)}
        </h3>
        <div class="h-64 flex items-center justify-center bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div class="text-center">
            <svg class="w-12 h-12 mx-auto text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
              {t(@locale, :chart_coming_soon)}
            </p>
          </div>
        </div>
      </div>
      
    <!-- Epistemic Decision Factors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :epistemic_factors)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <.risk_factor_card
            name={t(@locale, :legal)}
            description={t(@locale, :legal_desc)}
            weight="30%"
            icon="scale"
          />
          <.risk_factor_card
            name={t(@locale, :financial)}
            description={t(@locale, :financial_desc)}
            weight="25%"
            icon="currency"
          />
          <.risk_factor_card
            name={t(@locale, :operational)}
            description={t(@locale, :operational_desc)}
            weight="25%"
            icon="cog"
          />
          <.risk_factor_card
            name={t(@locale, :compliance)}
            description={t(@locale, :compliance_desc)}
            weight="20%"
            icon="clipboard"
          />
        </div>
      </div>
    </div>
    """
  end

  # Component: Monitoring Tab
  defp monitoring_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Start Monitoring Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :continuous_monitoring_title)}
        </h3>
        <form phx-submit="start_monitoring" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :entity_id_ico)} *
              </label>
              <input
                type="text"
                name="entity_id"
                required
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="12345678"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :alert_threshold)}
              </label>
              <select
                name="threshold"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="low">{t(@locale, :low)}</option>
                <option value="medium" selected>{t(@locale, :medium)}</option>
                <option value="high">{t(@locale, :high)}</option>
              </select>
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                {t(@locale, :check_interval_min)}
              </label>
              <input
                type="number"
                name="interval"
                min="15"
                max="1440"
                value="60"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Webhook URL
              </label>
              <input
                type="url"
                name="webhook_url"
                class="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="https://example.com/webhook"
              />
            </div>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-purple-500"
            >
              <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                />
              </svg>
              {t(@locale, :start_monitoring)}
            </button>
          </div>
        </form>
      </div>
      
    <!-- Active Monitors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :active_monitors_title)}
        </h3>
        <%= if @monitors == [] do %>
          <p class="text-gray-500 dark:text-gray-400 text-center py-4">
            {t(@locale, :no_monitors)}
          </p>
        <% else %>
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :entity)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :threshold)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :interval)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :last_check)}
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    {t(@locale, :actions)}
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for monitor <- @monitors do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-mono text-gray-900 dark:text-white">
                      {monitor.entity_id}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap"><.risk_badge level={monitor.threshold} /></td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {monitor.interval} min
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {monitor.last_check}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <button
                        phx-click="stop_monitoring"
                        phx-value-monitor_id={monitor.id}
                        class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                      >
                        {t(@locale, :stop)}
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      </div>
      
    <!-- Monitoring Sources -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          {t(@locale, :monitored_sources)}
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <.source_card name="ISIR" description={t(@locale, :isir_desc)} status="active" locale={@locale} />
          <.source_card name="OR" description={t(@locale, :or_desc)} status="active" locale={@locale} />
          <.source_card name="InfoSoud" description={t(@locale, :infosoud_desc)} status="active" locale={@locale} />
          <.source_card name="Exekuce" description={t(@locale, :exekuce_desc)} status="active" locale={@locale} />
          <.source_card name="ARES" description={t(@locale, :ares_desc)} status="active" locale={@locale} />
          <.source_card name="Media" description={t(@locale, :media_desc)} status="planned" locale={@locale} />
        </div>
      </div>
    </div>
    """
  end

  # Helper Components

  defp metric_card(assigns) do
    color_classes = %{
      "blue" => "bg-blue-100 text-blue-600 dark:bg-blue-900 dark:text-blue-400",
      "green" => "bg-green-100 text-green-600 dark:bg-green-900 dark:text-green-400",
      "purple" => "bg-purple-100 text-purple-600 dark:bg-purple-900 dark:text-purple-400",
      "red" => "bg-red-100 text-red-600 dark:bg-red-900 dark:text-red-400",
      "gray" => "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["gray"]))

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center">
        <div class={"p-3 rounded-lg #{@color_class}"}>
          <.metric_icon icon={@icon} />
        </div>
        <div class="ml-4">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
          <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@value}</p>
        </div>
      </div>
    </div>
    """
  end

  defp metric_icon(%{icon: "users"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "shield-check"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "eye"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "bell"} = assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"
      />
    </svg>
    """
  end

  defp metric_icon(assigns) do
    ~H"""
    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp risk_bar(assigns) do
    color_classes = %{
      "green" => "bg-green-500",
      "blue" => "bg-blue-500",
      "yellow" => "bg-yellow-500",
      "orange" => "bg-orange-500",
      "red" => "bg-red-500"
    }

    assigns = assign(assigns, :bar_class, Map.get(color_classes, assigns.color, "bg-gray-500"))

    ~H"""
    <div class="text-center">
      <div class="text-2xl font-bold text-gray-900 dark:text-white">{@count}</div>
      <div class={"h-2 rounded-full mt-2 #{@bar_class}"}></div>
      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1 capitalize">{@level}</div>
    </div>
    """
  end

  defp alert_item(assigns) do
    ~H"""
    <div class="flex items-start p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
      <svg class="w-5 h-5 text-yellow-600 dark:text-yellow-400 mt-0.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="2"
          d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
        />
      </svg>
      <div class="ml-3">
        <p class="text-sm font-medium text-gray-900 dark:text-white">{@alert.message}</p>
        <p class="text-xs text-gray-500 dark:text-gray-400">{@alert.timestamp}</p>
      </div>
    </div>
    """
  end

  defp risk_badge(assigns) do
    {bg_class, text_class} =
      case assigns.level do
        :minimal -> {"bg-green-100 dark:bg-green-900", "text-green-800 dark:text-green-200"}
        :low -> {"bg-blue-100 dark:bg-blue-900", "text-blue-800 dark:text-blue-200"}
        :medium -> {"bg-yellow-100 dark:bg-yellow-900", "text-yellow-800 dark:text-yellow-200"}
        :high -> {"bg-orange-100 dark:bg-orange-900", "text-orange-800 dark:text-orange-200"}
        :critical -> {"bg-red-100 dark:bg-red-900", "text-red-800 dark:text-red-200"}
        _ -> {"bg-gray-100 dark:bg-gray-700", "text-gray-800 dark:text-gray-200"}
      end

    assigns = assign(assigns, :bg_class, bg_class)
    assigns = assign(assigns, :text_class, text_class)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@level}
    </span>
    """
  end

  defp compliance_badge(assigns) do
    # Handle locale (default to "cs" if not provided)
    locale = assigns[:locale] || "cs"

    {bg_class, text_class, label} =
      if assigns.compliant do
        {"bg-green-100 dark:bg-green-900", "text-green-800 dark:text-green-200", t(locale, :compliant)}
      else
        {"bg-red-100 dark:bg-red-900", "text-red-800 dark:text-red-200", t(locale, :non_compliant)}
      end

    assigns = assign(assigns, :bg_class, bg_class)
    assigns = assign(assigns, :text_class, text_class)
    assigns = assign(assigns, :label, label)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{@bg_class} #{@text_class}"}>
      {@label}
    </span>
    """
  end

  defp screening_result(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        {t(@locale, :screening_result)}
      </h3>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :name)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{@result.name}</p>
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :risk_level)}</p>
          <.risk_badge level={@result.risk_level} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :compliance)}</p>
          <.compliance_badge compliant={@result.compliant} locale={@locale} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :findings)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{length(@result.findings)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp vetting_result(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        {t(@locale, :vetting_result)}
      </h3>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :ico)}</p>
          <p class="font-mono font-medium text-gray-900 dark:text-white">{@result.ico}</p>
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :risk_level)}</p>
          <.risk_badge level={@result.risk_level} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :compliance)}</p>
          <.compliance_badge compliant={@result.compliant} locale={@locale} />
        </div>
        <div>
          <p class="text-sm text-gray-500 dark:text-gray-400">{t(@locale, :beneficial_owners)}</p>
          <p class="font-medium text-gray-900 dark:text-white">{length(@result.beneficial_owners)}</p>
        </div>
      </div>
    </div>
    """
  end

  defp risk_level_item(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center">
        <.risk_badge level={@level} />
        <span class="ml-2 text-sm text-gray-600 dark:text-gray-400">{@description}</span>
      </div>
      <div class="flex items-center space-x-2">
        <span class="text-xs font-mono text-gray-500">{@score}</span>
        <%= if @compliant do %>
          <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
              clip-rule="evenodd"
            />
          </svg>
        <% else %>
          <svg class="w-4 h-4 text-red-500" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
              clip-rule="evenodd"
            />
          </svg>
        <% end %>
      </div>
    </div>
    """
  end

  defp risk_factor_card(assigns) do
    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center mb-2">
        <.risk_factor_icon icon={@icon} />
        <span class="ml-2 font-medium text-gray-900 dark:text-white">{@name}</span>
      </div>
      <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
      <p class="mt-2 text-xs text-blue-600 dark:text-blue-400">Weight: {@weight}</p>
    </div>
    """
  end

  defp risk_factor_icon(%{icon: "scale"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3"
      />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "currency"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "cog"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
      />
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z" />
    </svg>
    """
  end

  defp risk_factor_icon(%{icon: "clipboard"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"
      />
    </svg>
    """
  end

  defp risk_factor_icon(assigns) do
    ~H"""
    <svg class="w-5 h-5 text-gray-600 dark:text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp source_card(assigns) do
    locale = assigns[:locale] || "cs"

    {status_class, status_label} =
      case assigns.status do
        "active" -> {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", t(locale, :active)}
        "planned" -> {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", t(locale, :planned)}
        _ -> {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200", assigns.status}
      end

    assigns = assign(assigns, :status_class, status_class)
    assigns = assign(assigns, :status_label, status_label)

    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center justify-between mb-2">
        <span class="font-medium text-gray-900 dark:text-white">{@name}</span>
        <span class={"px-2 py-1 text-xs rounded-full #{@status_class}"}>{@status_label}</span>
      </div>
      <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
    </div>
    """
  end

  # ============================================================================
  # Translations
  # ============================================================================

  @translations %{
    "cs" => %{
      # Header & Navigation
      dashboard_title: "CER Panel",
      dashboard_subtitle: "Odolnost Kritických Subjektů - Zákony 266/2025 a 264/2025 Sb.",
      refresh: "Obnovit",
      tab_overview: "Přehled",
      tab_screening: "Prověřování",
      tab_vetting: "Ověřování",
      tab_risk: "Rizika",
      tab_monitoring: "Monitorování",

      # Overview metrics
      total_entities: "Celkem subjektů",
      compliance_rate: "Míra shody",
      active_monitors: "Aktivní monitory",
      todays_alerts: "Dnešní upozornění",
      risk_distribution: "Rozložení rizik",
      recent_alerts: "Nedávná upozornění",
      no_recent_alerts: "Žádná nedávná upozornění",
      quick_actions: "Rychlé akce",

      # Screening
      employee_screening_title: "Prověření zaměstnance",
      screen_employee: "Prověřit zaměstnance",
      full_name: "Celé jméno",
      birth_date: "Datum narození",
      position: "Pozice",
      position_placeholder: "IT administrátor",
      access_level: "Úroveň přístupu",
      start_screening: "Zahájit prověření",
      recent_screenings: "Nedávná prověření",
      no_screenings: "Zatím nebyla provedena žádná prověření",
      screening_result: "Výsledek prověření",
      name: "Jméno",
      date: "Datum",

      # Vetting
      supplier_vetting_title: "Ověření dodavatele",
      vet_supplier: "Ověřit dodavatele",
      company_ico: "IČO společnosti",
      vetting_depth: "Hloubka ověření",
      include_subsidiaries: "Zahrnout dceřiné společnosti",
      start_vetting: "Zahájit ověření",
      recent_vettings: "Nedávná ověření",
      no_vettings: "Zatím nebyla provedena žádná ověření",
      vetting_result: "Výsledek ověření",
      ico: "IČO",
      company: "Společnost",
      basic: "Základní",

      # Risk levels
      minimal: "Minimální",
      low: "Nízké",
      medium: "Střední",
      high: "Vysoké",
      critical: "Kritické",
      elevated: "Zvýšené",
      standard: "Standardní",
      comprehensive: "Komplexní",

      # Risk tab
      risk_overview: "Přehled hodnocení rizik",
      risk_level_definitions: "Definice úrovní rizik",
      no_issues_found: "Žádné problémy nenalezeny",
      minor_issues: "Drobné problémy",
      some_concerns: "Některé obavy",
      significant_concerns: "Významné obavy",
      major_issues: "Závažné problémy",
      compliance_thresholds: "Prahy shody",
      threshold: "práh",
      compliance_explanation:
        "Subjekty se skóre rizika nad 0,5 jsou označeny jako nevyhovující a vyžadují nápravu podle zákona CER 266/2025 Sb.",
      risk_distribution_analysis: "Analýza rozložení rizik",
      chart_coming_soon: "Vizualizace grafu bude k dispozici ve fázi 3B",
      epistemic_factors: "Epistemické rizikové faktory",
      legal: "Právní",
      legal_desc: "Insolvence, soudní případy, exekuce",
      financial: "Finanční",
      financial_desc: "Kapitálová přiměřenost, ziskovost",
      operational: "Provozní",
      operational_desc: "Indikátory kontinuity podnikání",
      compliance: "Shoda",
      compliance_desc: "Regulatorní porušení",

      # Monitoring
      continuous_monitoring_title: "Spuštění kontinuálního monitorování",
      entity_id_ico: "ID subjektu (IČO)",
      alert_threshold: "Práh upozornění",
      check_interval_min: "Interval kontroly (min)",
      start_monitoring: "Spustit monitorování",
      active_monitors_title: "Aktivní monitory",
      no_monitors: "Žádné aktivní monitory",
      entity: "Subjekt",
      interval: "Interval",
      last_check: "Poslední kontrola",
      actions: "Akce",
      stop: "Zastavit",
      monitored_sources: "Monitorované zdroje",

      # Source descriptions
      isir_desc: "Insolvenční rejstřík",
      or_desc: "Obchodní rejstřík",
      infosoud_desc: "Soudní spisy",
      exekuce_desc: "Exekuční řízení",
      ares_desc: "Administrativní registr ekonomických subjektů",
      media_desc: "Monitoring médií",

      # General
      loading: "Načítání dat panelu...",
      status: "Stav",
      active: "Aktivní",
      inactive: "Neaktivní",
      planned: "Plánováno",
      compliant: "Vyhovující",
      non_compliant: "Nevyhovující",
      risk_score: "Skóre rizika",
      risk_level: "Úroveň rizika",
      findings: "Nálezy",
      recommendations: "Doporučení",
      beneficial_owners: "Skuteční majitelé"
    },
    "en" => %{
      # Header & Navigation
      dashboard_title: "CER Compliance Dashboard",
      dashboard_subtitle: "Critical Entity Resilience - Laws 266/2025 & 264/2025 Sb.",
      refresh: "Refresh",
      tab_overview: "Overview",
      tab_screening: "Screening",
      tab_vetting: "Vetting",
      tab_risk: "Risk",
      tab_monitoring: "Monitoring",

      # Overview metrics
      total_entities: "Total Entities",
      compliance_rate: "Compliance Rate",
      active_monitors: "Active Monitors",
      todays_alerts: "Today's Alerts",
      risk_distribution: "Risk Distribution",
      recent_alerts: "Recent Alerts",
      no_recent_alerts: "No recent alerts",
      quick_actions: "Quick Actions",

      # Screening
      employee_screening_title: "Employee Screening",
      screen_employee: "Screen Employee",
      full_name: "Full Name",
      birth_date: "Birth Date",
      position: "Position",
      position_placeholder: "IT Administrator",
      access_level: "Access Level",
      start_screening: "Start Screening",
      recent_screenings: "Recent Screenings",
      no_screenings: "No screenings performed yet",
      screening_result: "Screening Result",
      name: "Name",
      date: "Date",

      # Vetting
      supplier_vetting_title: "Supplier Vetting",
      vet_supplier: "Vet Supplier",
      company_ico: "Company ICO",
      vetting_depth: "Vetting Depth",
      include_subsidiaries: "Include Subsidiaries",
      start_vetting: "Start Vetting",
      recent_vettings: "Recent Vettings",
      no_vettings: "No vettings performed yet",
      vetting_result: "Vetting Result",
      ico: "ICO",
      company: "Company",
      basic: "Basic",

      # Risk levels
      minimal: "Minimal",
      low: "Low",
      medium: "Medium",
      high: "High",
      critical: "Critical",
      elevated: "Elevated",
      standard: "Standard",
      comprehensive: "Comprehensive",

      # Risk tab
      risk_overview: "Risk Assessment Overview",
      risk_level_definitions: "Risk Level Definitions",
      no_issues_found: "No issues found",
      minor_issues: "Minor issues",
      some_concerns: "Some concerns",
      significant_concerns: "Significant concerns",
      major_issues: "Major issues",
      compliance_thresholds: "Compliance Thresholds",
      threshold: "threshold",
      compliance_explanation:
        "Entities with risk score above 0.5 are marked as non-compliant and require remediation per CER Law 266/2025 Sb.",
      risk_distribution_analysis: "Risk Distribution Analysis",
      chart_coming_soon: "Chart visualization coming in Phase 3B",
      epistemic_factors: "Epistemic Risk Factors",
      legal: "Legal",
      legal_desc: "Insolvency, court cases, executions",
      financial: "Financial",
      financial_desc: "Capital adequacy, profitability",
      operational: "Operational",
      operational_desc: "Business continuity indicators",
      compliance: "Compliance",
      compliance_desc: "Regulatory violations",

      # Monitoring
      continuous_monitoring_title: "Start Continuous Monitoring",
      entity_id_ico: "Entity ID (ICO)",
      alert_threshold: "Alert Threshold",
      check_interval_min: "Check Interval (min)",
      start_monitoring: "Start Monitoring",
      active_monitors_title: "Active Monitors",
      no_monitors: "No active monitors",
      entity: "Entity",
      interval: "Interval",
      last_check: "Last Check",
      actions: "Actions",
      stop: "Stop",
      monitored_sources: "Monitored Sources",

      # Source descriptions
      isir_desc: "Insolvency Register",
      or_desc: "Commercial Register",
      infosoud_desc: "Court case filings",
      exekuce_desc: "Execution proceedings",
      ares_desc: "Administrative Register of Economic Subjects",
      media_desc: "News monitoring",

      # General
      loading: "Loading dashboard data...",
      status: "Status",
      active: "Active",
      inactive: "Inactive",
      planned: "Planned",
      compliant: "Compliant",
      non_compliant: "Non-Compliant",
      risk_score: "Risk Score",
      risk_level: "Risk Level",
      findings: "Findings",
      recommendations: "Recommendations",
      beneficial_owners: "Beneficial Owners"
    }
  }

  defp t(locale, key) do
    get_in(@translations, [locale, key]) || get_in(@translations, ["en", key]) || to_string(key)
  end
end
