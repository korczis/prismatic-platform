defmodule SparklineWeb.PerimeterLive.ChangeAnalysis do
  @moduledoc """
  LiveView component for detailed change analysis and visualization.

  Features:
  - Comprehensive change detection visualization
  - Historical change patterns and trends
  - Change categorization and impact assessment
  - Before/after comparison with diff highlighting
  - Change correlation analysis
  - Export capabilities for compliance reporting
  """

  use SparklineWeb, :live_view

  require Logger

  alias Phoenix.PubSub

  # 10 seconds
  @refresh_interval 10_000
  # Maximum changes to display
  @max_changes 500

  @impl true
  def mount(%{"domain" => domain}, _session, socket) do
    if connected?(socket) do
      # Subscribe to change updates for this domain
      PubSub.subscribe(Sparkline.PubSub, "changes:#{domain}")

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Change Analysis - #{domain}")
      |> assign(:domain, domain)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign_analysis_defaults()
      |> load_change_data()

    {:ok, socket}
  end

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Change Analysis")
      |> assign(:domain, nil)
      |> assign(:loading, false)
      |> assign(:error, "No domain specified")
      |> assign_analysis_defaults()

    {:ok, socket}
  end

  defp assign_analysis_defaults(socket) do
    socket
    |> assign(:changes, [])
    |> assign(:change_stats, %{})
    |> assign(:selected_change, nil)
    # :timeline, :grid, :comparison
    |> assign(:view_mode, :timeline)
    # :day, :week, :month, :quarter
    |> assign(:time_range, :week)
    # :all, :endpoint, :ssl, :dns, :content, :ports
    |> assign(:filter_type, :all)
    # :all, :critical, :high, :medium, :low
    |> assign(:filter_severity, :all)
    # :time, :type, :severity, :domain
    |> assign(:group_by, :time)
    |> assign(:show_diff, false)
    |> assign(:correlation_data, [])
    |> assign(:chart_data, %{})
  end

  defp load_change_data(socket) do
    domain = socket.assigns.domain

    if domain do
      # Non-blocking async loading using Process.send_after (replaces Process.sleep)
      # Generate mock changes immediately and send after delay
      changes = generate_mock_changes(domain)
      Process.send_after(self(), {:changes_loaded, changes}, 500)

      socket
    else
      assign(socket, :loading, false)
    end
  end

  @impl true
  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    mode_atom = String.to_existing_atom(mode)
    socket = assign(socket, :view_mode, mode_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_time_range", %{"range" => range}, socket) do
    range_atom = String.to_existing_atom(range)

    socket =
      socket
      |> assign(:time_range, range_atom)
      |> load_change_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_by_type", %{"type" => type}, socket) do
    type_atom = String.to_existing_atom(type)
    socket = assign(socket, :filter_type, type_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_by_severity", %{"severity" => severity}, socket) do
    severity_atom = String.to_existing_atom(severity)
    socket = assign(socket, :filter_severity, severity_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("group_changes", %{"group" => group}, socket) do
    group_atom = String.to_existing_atom(group)
    socket = assign(socket, :group_by, group_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_change", %{"id" => change_id}, socket) do
    change = Enum.find(socket.assigns.changes, &(&1.id == change_id))

    socket =
      socket
      |> assign(:selected_change, change)
      |> assign(:show_diff, true)

    {:noreply, socket}
  end

  @impl true
  def handle_event("close_diff", _params, socket) do
    socket =
      socket
      |> assign(:selected_change, nil)
      |> assign(:show_diff, false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("analyze_impact", %{"id" => change_id}, socket) do
    change = Enum.find(socket.assigns.changes, &(&1.id == change_id))

    socket =
      if change do
        # Non-blocking impact analysis using Process.send_after (replaces Process.sleep)
        # Generate analysis immediately and send after delay
        impact_analysis = generate_impact_analysis()
        Process.send_after(self(), {:impact_analysis_complete, change_id, impact_analysis}, 1000)

        socket
        |> put_flash(:info, "Analyzing impact...")
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_analysis", %{"format" => format}, socket) do
    format_atom = String.to_existing_atom(format)

    export_data = prepare_analysis_export(socket.assigns, format_atom)
    filename = "change_analysis_#{socket.assigns.domain}_#{Date.utc_today()}.#{format}"

    socket =
      socket
      |> push_event("download_file", %{
        data: export_data,
        filename: filename,
        mime_type: mime_type_for_format(format_atom)
      })
      |> put_flash(:info, "Analysis report exported")

    {:noreply, socket}
  end

  @impl true
  def handle_event("find_correlations", _params, socket) do
    # Find correlations between changes
    correlations = find_change_correlations(socket.assigns.changes)

    socket =
      socket
      |> assign(:correlation_data, correlations)
      |> put_flash(:info, "Found #{length(correlations)} correlations")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    socket = load_change_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:changes_loaded, changes}, socket) do
    stats = calculate_change_stats(changes)
    chart_data = prepare_chart_data(changes, socket.assigns.time_range)

    socket =
      socket
      |> assign(:loading, false)
      |> assign(:changes, changes)
      |> assign(:change_stats, stats)
      |> assign(:chart_data, chart_data)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:new_change_detected, change}, socket) do
    changes = [change | socket.assigns.changes] |> Enum.take(@max_changes)
    stats = calculate_change_stats(changes)

    socket =
      socket
      |> assign(:changes, changes)
      |> assign(:change_stats, stats)
      |> put_flash(:warning, "New change detected: #{change.description}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:impact_analysis_complete, change_id, analysis}, socket) do
    socket =
      socket
      |> push_event("show_impact_analysis", %{
        change_id: change_id,
        analysis: analysis
      })
      |> put_flash(:info, "Impact analysis complete")

    {:noreply, socket}
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp calculate_change_stats(changes) do
    total = length(changes)
    by_type = Enum.frequencies_by(changes, & &1.type)
    by_severity = Enum.frequencies_by(changes, & &1.severity)

    recent_24h =
      Enum.count(changes, fn c ->
        DateTime.diff(DateTime.utc_now(), c.detected_at, :hour) < 24
      end)

    %{
      total: total,
      recent_24h: recent_24h,
      by_type: by_type,
      by_severity: by_severity,
      average_per_day: Float.round(total / 30, 1)
    }
  end

  defp prepare_chart_data(changes, time_range) do
    days =
      case time_range do
        :day -> 1
        :week -> 7
        :month -> 30
        :quarter -> 90
      end

    # Group changes by day
    changes_by_day =
      changes
      |> Enum.filter(fn c ->
        DateTime.diff(DateTime.utc_now(), c.detected_at, :day) <= days
      end)
      |> Enum.group_by(fn c ->
        DateTime.to_date(c.detected_at)
      end)
      |> Enum.map(fn {date, day_changes} ->
        {date, length(day_changes)}
      end)
      |> Enum.sort_by(fn {date, _} -> date end)

    %{
      labels: Enum.map(changes_by_day, fn {date, _} -> Date.to_string(date) end),
      values: Enum.map(changes_by_day, fn {_, count} -> count end)
    }
  end

  defp find_change_correlations(changes) do
    # Simple correlation logic - find changes that happened close in time
    changes
    |> Enum.flat_map(fn change ->
      correlated =
        changes
        |> Enum.filter(fn c ->
          c.id != change.id &&
            abs(DateTime.diff(c.detected_at, change.detected_at, :minute)) < 5
        end)
        |> Enum.map(fn c ->
          %{
            change_id: change.id,
            correlated_id: c.id,
            time_diff: DateTime.diff(c.detected_at, change.detected_at, :second),
            correlation_type: determine_correlation_type(change, c)
          }
        end)

      correlated
    end)
    |> Enum.uniq_by(fn c ->
      # Avoid duplicate correlations
      Enum.sort([c.change_id, c.correlated_id])
    end)
    |> Enum.take(20)
  end

  defp determine_correlation_type(change1, change2) do
    cond do
      change1.type == change2.type -> :same_type
      change1.domain == change2.domain -> :same_domain
      true -> :temporal
    end
  end

  defp prepare_analysis_export(assigns, :json) do
    Jason.encode!(
      %{
        domain: assigns.domain,
        time_range: assigns.time_range,
        stats: assigns.change_stats,
        changes: assigns.changes,
        correlations: assigns.correlation_data
      },
      pretty: true
    )
  end

  defp prepare_analysis_export(assigns, :csv) do
    headers = [
      "ID",
      "Type",
      "Severity",
      "Domain",
      "Description",
      "Detected At",
      "Before",
      "After"
    ]

    rows =
      Enum.map(assigns.changes, fn change ->
        [
          change.id,
          change.type,
          change.severity,
          change.domain,
          change.description,
          change.detected_at,
          inspect(change.before_value),
          inspect(change.after_value)
        ]
      end)

    # Simple CSV encoding (replace with NimbleCSV when dependency is added)
    [headers | rows]
    |> Enum.map(&Enum.join(&1, ","))
    |> Enum.join("\n")
  end

  defp mime_type_for_format(:json), do: "application/json"
  defp mime_type_for_format(:csv), do: "text/csv"

  defp generate_impact_analysis do
    %{
      risk_level: Enum.random([:low, :medium, :high]),
      affected_services: ["API Gateway", "Web Application", "Mobile App"],
      potential_impact: "This change could affect authentication flows",
      recommendations: [
        "Review authentication endpoints",
        "Update API documentation",
        "Notify mobile team"
      ],
      confidence: 0.85
    }
  end

  # Mock data generator
  defp generate_mock_changes(domain) do
    now = DateTime.utc_now()

    1..50
    |> Enum.map(fn i ->
      type = Enum.random([:endpoint, :ssl, :dns, :content, :ports, :headers, :cookies])
      severity = Enum.random([:critical, :high, :medium, :low])

      %{
        id: "chg_#{String.pad_leading(Integer.to_string(i), 3, "0")}",
        type: type,
        severity: severity,
        domain: domain,
        subdomain: Enum.random([nil, "api", "www", "admin", "staging"]),
        description: generate_change_description(type, severity),
        detected_at: DateTime.add(now, -:rand.uniform(30 * 24 * 3600), :second),
        before_value: generate_before_value(type),
        after_value: generate_after_value(type),
        # 0.6 to 1.0
        confidence: :rand.uniform() * 0.4 + 0.6,
        # 10% chance
        false_positive: :rand.uniform() < 0.1,
        # 70% verified
        verified: :rand.uniform() < 0.7,
        tags: generate_tags(type, severity)
      }
    end)
    |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})
  end

  defp generate_change_description(:endpoint, :critical),
    do: "New unauthenticated admin endpoint exposed"

  defp generate_change_description(:endpoint, _), do: "API endpoint modification detected"
  defp generate_change_description(:ssl, _), do: "SSL certificate configuration changed"
  defp generate_change_description(:dns, _), do: "DNS record modification"
  defp generate_change_description(:content, _), do: "Web content significantly changed"
  defp generate_change_description(:ports, :high), do: "New service port opened"
  defp generate_change_description(:ports, _), do: "Port configuration changed"
  defp generate_change_description(:headers, _), do: "Security headers modified"
  defp generate_change_description(:cookies, _), do: "Cookie policy changed"
  defp generate_change_description(_, _), do: "Configuration change detected"

  defp generate_before_value(:endpoint), do: %{path: "/api/v1/users", methods: ["GET"]}
  defp generate_before_value(:ssl), do: %{issuer: "Let's Encrypt", expires: "2025-01-01"}
  defp generate_before_value(:dns), do: ["1.2.3.4", "5.6.7.8"]
  defp generate_before_value(:ports), do: [80, 443]
  defp generate_before_value(_), do: %{value: "previous configuration"}

  defp generate_after_value(:endpoint),
    do: %{path: "/api/v1/users", methods: ["GET", "POST", "DELETE"]}

  defp generate_after_value(:ssl), do: %{issuer: "Let's Encrypt", expires: "2025-04-01"}
  defp generate_after_value(:dns), do: ["1.2.3.4", "5.6.7.8", "9.10.11.12"]
  defp generate_after_value(:ports), do: [80, 443, 8080]
  defp generate_after_value(_), do: %{value: "updated configuration"}

  defp generate_tags(:endpoint, :critical), do: ["security", "urgent", "review-required"]
  defp generate_tags(:ssl, _), do: ["certificate", "tls", "compliance"]
  defp generate_tags(:dns, _), do: ["infrastructure", "networking"]
  defp generate_tags(_, _), do: ["monitoring", "change-detection"]

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white border-b border-gray-200">
        <div class="px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900">Change Analysis</h1>
              <p class="mt-1 text-sm text-gray-500">
                <%= if @domain do %>
                  Analyzing changes for <span class="font-medium">{@domain}</span>
                <% else %>
                  Select a domain to analyze changes
                <% end %>
              </p>
            </div>
            <div class="flex items-center gap-4">
              <button
                phx-click="find_correlations"
                class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50"
              >
                Find Correlations
              </button>
              <div class="relative inline-block text-left">
                <select
                  phx-change="export_analysis"
                  class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg"
                >
                  <option value="">Export As...</option>
                  <option value="json">JSON Report</option>
                  <option value="csv">CSV Report</option>
                </select>
              </div>
            </div>
          </div>
        </div>
      </div>

      <%= if @loading do %>
        <!-- Loading State -->
        <div class="flex items-center justify-center h-64">
          <div class="text-center">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
            <p class="mt-4 text-sm text-gray-500">Loading change data...</p>
          </div>
        </div>
      <% else %>
        <%= if @error do %>
          <!-- Error State -->
          <div class="px-4 sm:px-6 lg:px-8 py-8">
            <div class="bg-red-50 rounded-lg p-4">
              <p class="text-red-800">{@error}</p>
            </div>
          </div>
        <% else %>
          <!-- Controls Bar -->
          <div class="bg-white border-b border-gray-200 px-4 sm:px-6 lg:px-8 py-4">
            <div class="flex flex-wrap items-center justify-between gap-4">
              <!-- View Mode Selector -->
              <div class="flex items-center gap-2">
                <span class="text-sm text-gray-500">View:</span>
                <div class="inline-flex rounded-lg border border-gray-200">
                  <button
                    phx-click="change_view_mode"
                    phx-value-mode="timeline"
                    class={"px-3 py-1 text-sm #{if @view_mode == :timeline, do: "bg-blue-600 text-white", else: "bg-white text-gray-700"}"}
                  >
                    Timeline
                  </button>
                  <button
                    phx-click="change_view_mode"
                    phx-value-mode="grid"
                    class={"px-3 py-1 text-sm border-l #{if @view_mode == :grid, do: "bg-blue-600 text-white", else: "bg-white text-gray-700"}"}
                  >
                    Grid
                  </button>
                  <button
                    phx-click="change_view_mode"
                    phx-value-mode="comparison"
                    class={"px-3 py-1 text-sm border-l rounded-r-lg #{if @view_mode == :comparison, do: "bg-blue-600 text-white", else: "bg-white text-gray-700"}"}
                  >
                    Comparison
                  </button>
                </div>
              </div>
              
    <!-- Filters -->
              <div class="flex items-center gap-4">
                <select
                  phx-change="change_time_range"
                  class="text-sm border-gray-300 rounded-lg"
                >
                  <option value="day" selected={@time_range == :day}>Last 24 Hours</option>
                  <option value="week" selected={@time_range == :week}>Last Week</option>
                  <option value="month" selected={@time_range == :month}>Last Month</option>
                  <option value="quarter" selected={@time_range == :quarter}>Last Quarter</option>
                </select>

                <select
                  phx-change="filter_by_type"
                  class="text-sm border-gray-300 rounded-lg"
                >
                  <option value="all" selected={@filter_type == :all}>All Types</option>
                  <option value="endpoint" selected={@filter_type == :endpoint}>Endpoints</option>
                  <option value="ssl" selected={@filter_type == :ssl}>SSL/TLS</option>
                  <option value="dns" selected={@filter_type == :dns}>DNS</option>
                  <option value="content" selected={@filter_type == :content}>Content</option>
                  <option value="ports" selected={@filter_type == :ports}>Ports</option>
                </select>

                <select
                  phx-change="filter_by_severity"
                  class="text-sm border-gray-300 rounded-lg"
                >
                  <option value="all" selected={@filter_severity == :all}>All Severities</option>
                  <option value="critical" selected={@filter_severity == :critical}>Critical</option>
                  <option value="high" selected={@filter_severity == :high}>High</option>
                  <option value="medium" selected={@filter_severity == :medium}>Medium</option>
                  <option value="low" selected={@filter_severity == :low}>Low</option>
                </select>

                <select
                  phx-change="group_changes"
                  class="text-sm border-gray-300 rounded-lg"
                >
                  <option value="time" selected={@group_by == :time}>Group by Time</option>
                  <option value="type" selected={@group_by == :type}>Group by Type</option>
                  <option value="severity" selected={@group_by == :severity}>
                    Group by Severity
                  </option>
                  <option value="domain" selected={@group_by == :domain}>Group by Domain</option>
                </select>
              </div>
            </div>
          </div>
          
    <!-- Statistics Bar -->
          <div class="px-4 sm:px-6 lg:px-8 py-6">
            <div class="grid grid-cols-1 md:grid-cols-5 gap-4">
              <div class="bg-white rounded-lg shadow px-4 py-3">
                <p class="text-xs font-medium text-gray-500">Total Changes</p>
                <p class="mt-1 text-2xl font-bold text-gray-900">{@change_stats[:total] || 0}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-4 py-3">
                <p class="text-xs font-medium text-gray-500">Last 24 Hours</p>
                <p class="mt-1 text-2xl font-bold text-blue-600">{@change_stats[:recent_24h] || 0}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-4 py-3">
                <p class="text-xs font-medium text-gray-500">Critical</p>
                <p class="mt-1 text-2xl font-bold text-red-600">
                  {Map.get(@change_stats[:by_severity] || %{}, :critical, 0)}
                </p>
              </div>
              <div class="bg-white rounded-lg shadow px-4 py-3">
                <p class="text-xs font-medium text-gray-500">High Priority</p>
                <p class="mt-1 text-2xl font-bold text-orange-600">
                  {Map.get(@change_stats[:by_severity] || %{}, :high, 0)}
                </p>
              </div>
              <div class="bg-white rounded-lg shadow px-4 py-3">
                <p class="text-xs font-medium text-gray-500">Avg per Day</p>
                <p class="mt-1 text-2xl font-bold text-gray-900">
                  {@change_stats[:average_per_day] || 0}
                </p>
              </div>
            </div>
          </div>
          
    <!-- Main Content Area -->
          <div class="px-4 sm:px-6 lg:px-8 pb-8">
            <%= case @view_mode do %>
              <% :timeline -> %>
                <!-- Timeline View -->
                <div class="bg-white rounded-lg shadow">
                  <div class="px-6 py-4 border-b border-gray-200">
                    <h2 class="text-lg font-semibold text-gray-900">Change Timeline</h2>
                  </div>
                  <div class="divide-y divide-gray-200 max-h-[600px] overflow-y-auto">
                    <%= for change <- filter_changes(@changes, @filter_type, @filter_severity) do %>
                      <div
                        class="px-6 py-4 hover:bg-gray-50 cursor-pointer"
                        phx-click="select_change"
                        phx-value-id={change.id}
                      >
                        <div class="flex items-start justify-between">
                          <div class="flex-1">
                            <div class="flex items-center gap-3">
                              <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(change.severity)}"}>
                                {change.severity}
                              </span>
                              <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-700 rounded">
                                {change.type}
                              </span>
                              <%= if change.verified do %>
                                <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-700 rounded">
                                  Verified
                                </span>
                              <% end %>
                              <%= if change.false_positive do %>
                                <span class="px-2 py-1 text-xs font-medium bg-yellow-100 text-yellow-700 rounded">
                                  False Positive
                                </span>
                              <% end %>
                            </div>
                            <p class="mt-2 text-sm text-gray-900">
                              {change.description}
                            </p>
                            <div class="mt-2 flex items-center gap-4 text-xs text-gray-500">
                              <span>{change.domain}</span>
                              <%= if change.subdomain do %>
                                <span>Subdomain: {change.subdomain}</span>
                              <% end %>
                              <span>Confidence: {Float.round(change.confidence * 100, 1)}%</span>
                              <span>{format_datetime(change.detected_at)}</span>
                            </div>
                            <%= if change.tags && change.tags != [] do %>
                              <div class="mt-2 flex flex-wrap gap-1">
                                <%= for tag <- change.tags do %>
                                  <span class="px-2 py-1 text-xs bg-blue-50 text-blue-700 rounded">
                                    {tag}
                                  </span>
                                <% end %>
                              </div>
                            <% end %>
                          </div>
                          <button
                            phx-click="analyze_impact"
                            phx-value-id={change.id}
                            class="ml-4 px-3 py-1 text-xs font-medium text-blue-600 hover:text-blue-800"
                          >
                            Analyze Impact
                          </button>
                        </div>
                      </div>
                    <% end %>
                  </div>
                </div>
              <% :grid -> %>
                <!-- Grid View -->
                <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                  <%= for change <- filter_changes(@changes, @filter_type, @filter_severity) |> Enum.take(30) do %>
                    <div
                      class="bg-white rounded-lg shadow hover:shadow-lg transition-shadow cursor-pointer"
                      phx-click="select_change"
                      phx-value-id={change.id}
                    >
                      <div class="p-4">
                        <div class="flex items-center justify-between mb-2">
                          <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(change.severity)}"}>
                            {change.severity}
                          </span>
                          <span class="text-xs text-gray-500">
                            {format_relative_time(change.detected_at)}
                          </span>
                        </div>
                        <p class="text-sm font-medium text-gray-900 mb-2">
                          {change.description}
                        </p>
                        <div class="text-xs text-gray-500 space-y-1">
                          <p>Type: {change.type}</p>
                          <p>Domain: {change.domain}</p>
                          <p>Confidence: {Float.round(change.confidence * 100, 1)}%</p>
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% :comparison -> %>
                <!-- Comparison View -->
                <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                  <div class="bg-white rounded-lg shadow">
                    <div class="px-6 py-4 border-b border-gray-200">
                      <h3 class="text-lg font-semibold text-gray-900">By Type</h3>
                    </div>
                    <div class="p-6">
                      <%= for {type, count} <- Map.get(@change_stats, :by_type, %{}) do %>
                        <div class="flex items-center justify-between py-2">
                          <span class="text-sm text-gray-700">{type}</span>
                          <span class="text-sm font-medium text-gray-900">{count}</span>
                        </div>
                        <div class="w-full bg-gray-200 rounded-full h-2">
                          <div
                            class="bg-blue-600 h-2 rounded-full"
                            style={"width: #{count / Map.get(@change_stats, :total, 1) * 100}%"}
                          >
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>

                  <div class="bg-white rounded-lg shadow">
                    <div class="px-6 py-4 border-b border-gray-200">
                      <h3 class="text-lg font-semibold text-gray-900">By Severity</h3>
                    </div>
                    <div class="p-6">
                      <%= for {severity, count} <- Map.get(@change_stats, :by_severity, %{}) do %>
                        <div class="flex items-center justify-between py-2">
                          <span class="text-sm text-gray-700">{severity}</span>
                          <span class="text-sm font-medium text-gray-900">{count}</span>
                        </div>
                        <div class="w-full bg-gray-200 rounded-full h-2 mb-3">
                          <div
                            class={"h-2 rounded-full #{severity_bar_color(severity)}"}
                            style={"width: #{count / Map.get(@change_stats, :total, 1) * 100}%"}
                          >
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                </div>
                
    <!-- Trend Chart -->
                <div class="mt-6 bg-white rounded-lg shadow">
                  <div class="px-6 py-4 border-b border-gray-200">
                    <h3 class="text-lg font-semibold text-gray-900">Change Trend</h3>
                  </div>
                  <div class="p-6">
                    <canvas
                      id="change-trend-chart"
                      phx-hook="ChartJS"
                      data-chart-data={Jason.encode!(@chart_data)}
                    >
                    </canvas>
                  </div>
                </div>
            <% end %>
          </div>
          
    <!-- Correlation Results -->
          <%= if @correlation_data != [] do %>
            <div class="px-4 sm:px-6 lg:px-8 pb-8">
              <div class="bg-white rounded-lg shadow">
                <div class="px-6 py-4 border-b border-gray-200">
                  <h3 class="text-lg font-semibold text-gray-900">
                    Change Correlations ({length(@correlation_data)} found)
                  </h3>
                </div>
                <div class="divide-y divide-gray-200 max-h-64 overflow-y-auto">
                  <%= for correlation <- Enum.take(@correlation_data, 10) do %>
                    <div class="px-6 py-3">
                      <div class="flex items-center justify-between">
                        <div class="text-sm">
                          <span class="font-medium">Change {correlation.change_id}</span>
                          ↔ <span class="font-medium">Change {correlation.correlated_id}</span>
                        </div>
                        <div class="flex items-center gap-2">
                          <span class="px-2 py-1 text-xs bg-blue-100 text-blue-700 rounded">
                            {correlation.correlation_type}
                          </span>
                          <span class="text-xs text-gray-500">
                            {abs(correlation.time_diff)}s apart
                          </span>
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          <% end %>
        <% end %>
      <% end %>
      
    <!-- Diff Modal -->
      <%= if @show_diff && @selected_change do %>
        <div class="fixed inset-0 z-50 overflow-y-auto">
          <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 transition-opacity" aria-hidden="true">
              <div class="absolute inset-0 bg-gray-500 opacity-75"></div>
            </div>

            <div class="inline-block align-bottom bg-white rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-6xl sm:w-full">
              <div class="bg-white px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                <div class="flex items-center justify-between mb-4">
                  <div>
                    <h3 class="text-lg font-medium text-gray-900">
                      Change Details - Diff View
                    </h3>
                    <p class="mt-1 text-sm text-gray-500">
                      {@selected_change.description}
                    </p>
                  </div>
                  <button
                    phx-click="close_diff"
                    class="text-gray-400 hover:text-gray-500"
                  >
                    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M6 18L18 6M6 6l12 12"
                      />
                    </svg>
                  </button>
                </div>

                <div class="grid grid-cols-2 gap-6">
                  <div>
                    <div class="mb-3">
                      <span class="text-sm font-medium text-red-600">Before</span>
                    </div>
                    <div class="bg-red-50 rounded-lg p-4 font-mono text-xs overflow-auto max-h-96">
                      <pre><%= format_value(@selected_change.before_value) %></pre>
                    </div>
                  </div>
                  <div>
                    <div class="mb-3">
                      <span class="text-sm font-medium text-green-600">After</span>
                    </div>
                    <div class="bg-green-50 rounded-lg p-4 font-mono text-xs overflow-auto max-h-96">
                      <pre><%= format_value(@selected_change.after_value) %></pre>
                    </div>
                  </div>
                </div>

                <div class="mt-6 bg-gray-50 rounded-lg p-4">
                  <dl class="grid grid-cols-3 gap-4">
                    <div>
                      <dt class="text-xs text-gray-500">Type</dt>
                      <dd class="mt-1 text-sm text-gray-900">{@selected_change.type}</dd>
                    </div>
                    <div>
                      <dt class="text-xs text-gray-500">Severity</dt>
                      <dd class="mt-1">
                        <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(@selected_change.severity)}"}>
                          {@selected_change.severity}
                        </span>
                      </dd>
                    </div>
                    <div>
                      <dt class="text-xs text-gray-500">Confidence</dt>
                      <dd class="mt-1 text-sm text-gray-900">
                        {Float.round(@selected_change.confidence * 100, 1)}%
                      </dd>
                    </div>
                    <div>
                      <dt class="text-xs text-gray-500">Domain</dt>
                      <dd class="mt-1 text-sm text-gray-900">{@selected_change.domain}</dd>
                    </div>
                    <div>
                      <dt class="text-xs text-gray-500">Detected</dt>
                      <dd class="mt-1 text-sm text-gray-900">
                        {format_datetime(@selected_change.detected_at)}
                      </dd>
                    </div>
                    <div>
                      <dt class="text-xs text-gray-500">Status</dt>
                      <dd class="mt-1">
                        <%= if @selected_change.verified do %>
                          <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-700 rounded">
                            Verified
                          </span>
                        <% else %>
                          <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-700 rounded">
                            Unverified
                          </span>
                        <% end %>
                      </dd>
                    </div>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions
  defp filter_changes(changes, type_filter, severity_filter) do
    changes
    |> filter_by_type(type_filter)
    |> filter_by_severity(severity_filter)
  end

  defp filter_by_type(changes, :all), do: changes
  defp filter_by_type(changes, type), do: Enum.filter(changes, &(&1.type == type))

  defp filter_by_severity(changes, :all), do: changes
  defp filter_by_severity(changes, severity), do: Enum.filter(changes, &(&1.severity == severity))

  defp severity_color(:critical), do: "bg-red-100 text-red-800"
  defp severity_color(:high), do: "bg-orange-100 text-orange-800"
  defp severity_color(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_color(:low), do: "bg-blue-100 text-blue-800"
  defp severity_color(_), do: "bg-gray-100 text-gray-800"

  defp severity_bar_color(:critical), do: "bg-red-600"
  defp severity_bar_color(:high), do: "bg-orange-600"
  defp severity_bar_color(:medium), do: "bg-yellow-600"
  defp severity_bar_color(:low), do: "bg-blue-600"
  defp severity_bar_color(_), do: "bg-gray-600"

  defp format_relative_time(datetime) do
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86400)}d ago"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%b %d, %Y at %I:%M %p")
  end

  defp format_value(nil), do: "N/A"
  defp format_value(value) when is_binary(value), do: value
  defp format_value(value) when is_list(value), do: Enum.join(value, "\n")
  defp format_value(value) when is_map(value), do: Jason.encode!(value, pretty: true)
  defp format_value(value), do: inspect(value, pretty: true)
end
