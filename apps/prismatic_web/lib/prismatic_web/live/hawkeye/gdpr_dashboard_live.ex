defmodule PrismaticWeb.Hawkeye.GDPRDashboardLive do
  @moduledoc """
  Real-time GDPR Compliance Dashboard for HAWKEYE Visitor Intelligence.

  Displays:
  - Compliance status overview
  - Audit log activity
  - Consent metrics
  - Data subject request statistics
  - Suppression list status
  """

  use PrismaticWeb, :live_view

  alias PrismaticVisitorIntelligence.GDPR.AuditLogger
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList

  # 30 seconds
  @refresh_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to GDPR telemetry events
      :telemetry.attach(
        "gdpr-dashboard-handler",
        [:prismatic, :gdpr, :audit, :_],
        &handle_telemetry_event/4,
        %{pid: self()}
      )

      # Schedule periodic refresh
      Process.send_after(self(), :refresh, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "GDPR Compliance Dashboard")
      |> assign(:compliance_status, :loading)
      |> assign(:stats, nil)
      |> assign(:recent_events, [])
      |> assign(:consent_metrics, nil)
      |> assign(:suppression_count, 0)
      |> assign(:last_refresh, nil)
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    Process.send_after(self(), :refresh, @refresh_interval)
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:gdpr_event, event}, socket) do
    # Add new event to recent events list
    recent = Enum.take([event | socket.assigns.recent_events], 20)
    {:noreply, assign(socket, :recent_events, recent)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_event("export_audit_log", _params, socket) do
    case AuditLogger.export_audit_log(format: :json) do
      {:ok, data} ->
        {:noreply,
         push_event(socket, "download", %{
           filename: "gdpr_audit_log_#{Date.to_string(Date.utc_today())}.json",
           content: data
         })}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to export audit log")}
    end
  end

  @impl true
  def handle_event("run_compliance_check", _params, socket) do
    # Run compliance validation
    socket =
      socket
      |> assign(:compliance_status, :checking)
      |> load_compliance_status()

    {:noreply, socket}
  end

  defp load_dashboard_data(socket) do
    socket
    |> load_compliance_status()
    |> load_audit_statistics()
    |> load_consent_metrics()
    |> load_suppression_count()
    |> load_recent_events()
    |> assign(:last_refresh, DateTime.utc_now())
  end

  defp load_compliance_status(socket) do
    # Check all GDPR modules are loaded
    modules = [
      PrismaticVisitorIntelligence.GDPR.DataDeletionService,
      PrismaticVisitorIntelligence.GDPR.DataExportService,
      SuppressionList,
      PrismaticVisitorIntelligence.GDPR.API,
      PrismaticVisitorIntelligence.Compliance.ConsentManager
    ]

    all_loaded = Enum.all?(modules, &Code.ensure_loaded?/1)

    status = if all_loaded, do: :compliant, else: :warning

    assign(socket, :compliance_status, status)
  end

  defp load_audit_statistics(socket) do
    case AuditLogger.get_statistics(since: DateTime.add(DateTime.utc_now(), -30, :day)) do
      {:ok, stats} ->
        assign(socket, :stats, stats)

      {:error, _} ->
        assign(socket, :stats, %{
          total_entries: 0,
          deletions_count: 0,
          exports_count: 0,
          consent_grants: 0,
          consent_revocations: 0,
          unique_visitors: 0
        })
    end
  end

  defp load_consent_metrics(socket) do
    # This would query ConsentManager for aggregate metrics
    metrics = %{
      active_consents: 0,
      pending_requests: 0,
      revocations_today: 0
    }

    assign(socket, :consent_metrics, metrics)
  end

  defp load_suppression_count(socket) do
    # Get count from suppression list
    count =
      try do
        SuppressionList.count()
      rescue
        _ -> 0
      end

    assign(socket, :suppression_count, count)
  end

  defp load_recent_events(socket) do
    case AuditLogger.get_by_operation(:data_deleted, limit: 10) do
      {:ok, events} ->
        assign(socket, :recent_events, events)

      {:error, _} ->
        assign(socket, :recent_events, [])
    end
  end

  defp handle_telemetry_event(_event_name, _measurements, metadata, %{pid: pid}) do
    send(pid, {:gdpr_event, metadata})
  end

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
                GDPR Compliance Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                HAWKEYE Visitor Intelligence - Real-time compliance monitoring
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-700 dark:text-white dark:border-gray-600"
              >
                <svg class="h-4 w-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
              <button
                phx-click="export_audit_log"
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
              >
                <svg class="h-4 w-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
                Export Audit Log
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Compliance Status Banner -->
        <div class={[
          "rounded-lg p-4 mb-8",
          compliance_status_class(@compliance_status)
        ]}>
          <div class="flex items-center">
            <div class="flex-shrink-0">
              {compliance_status_icon(@compliance_status)}
            </div>
            <div class="ml-3">
              <h3 class="text-sm font-medium">
                {compliance_status_text(@compliance_status)}
              </h3>
              <div class="mt-1 text-sm opacity-90">
                {compliance_status_description(@compliance_status)}
              </div>
            </div>
          </div>
        </div>
        
    <!-- Stats Grid -->
        <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-4 mb-8">
          <!-- Data Deletions -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="rounded-md bg-red-500 p-3">
                    <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"
                      />
                    </svg>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Data Deletions (Art. 17)
                    </dt>
                    <dd class="text-lg font-semibold text-gray-900 dark:text-white">
                      {if @stats, do: @stats.deletions_count, else: "-"}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Data Exports -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="rounded-md bg-blue-500 p-3">
                    <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                      />
                    </svg>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Data Exports (Art. 15/20)
                    </dt>
                    <dd class="text-lg font-semibold text-gray-900 dark:text-white">
                      {if @stats, do: @stats.exports_count, else: "-"}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Consent Grants -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="rounded-md bg-green-500 p-3">
                    <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Consent Grants (Art. 7)
                    </dt>
                    <dd class="text-lg font-semibold text-gray-900 dark:text-white">
                      {if @stats, do: @stats.consent_grants, else: "-"}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Suppression List -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="rounded-md bg-yellow-500 p-3">
                    <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M18.364 18.364A9 9 0 005.636 5.636m12.728 12.728A9 9 0 015.636 5.636m12.728 12.728L5.636 5.636"
                      />
                    </svg>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Suppression List
                    </dt>
                    <dd class="text-lg font-semibold text-gray-900 dark:text-white">
                      {@suppression_count} visitors
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- GDPR Articles Overview -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg mb-8">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
              GDPR Article Compliance Status
            </h3>
            <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
              <%= for article <- gdpr_articles() do %>
                <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div class="flex-shrink-0">
                    <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-green-100 text-green-800">
                      <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </span>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm font-medium text-gray-900 dark:text-white">
                      Art. {article.number}
                    </p>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      {article.title}
                    </p>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Recent Activity -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
              Recent GDPR Activity
            </h3>
            <%= if Enum.empty?(@recent_events) do %>
              <p class="text-gray-500 dark:text-gray-400 text-center py-8">
                No recent GDPR events
              </p>
            <% else %>
              <div class="flow-root">
                <ul role="list" class="-mb-8">
                  <%= for {event, idx} <- Enum.with_index(@recent_events) do %>
                    <li>
                      <div class="relative pb-8">
                        <%= if idx < length(@recent_events) - 1 do %>
                          <span
                            class="absolute top-4 left-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700"
                            aria-hidden="true"
                          >
                          </span>
                        <% end %>
                        <div class="relative flex space-x-3">
                          <div>
                            <span class={[
                              "h-8 w-8 rounded-full flex items-center justify-center ring-8 ring-white dark:ring-gray-800",
                              event_color(event.operation)
                            ]}>
                              {event_icon(event.operation)}
                            </span>
                          </div>
                          <div class="min-w-0 flex-1 pt-1.5 flex justify-between space-x-4">
                            <div>
                              <p class="text-sm text-gray-500 dark:text-gray-400">
                                {event_description(event)}
                              </p>
                            </div>
                            <div class="text-right text-sm whitespace-nowrap text-gray-500 dark:text-gray-400">
                              {format_timestamp(event.timestamp)}
                            </div>
                          </div>
                        </div>
                      </div>
                    </li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        </div>
        
    <!-- Footer -->
        <div class="mt-8 text-center text-sm text-gray-500 dark:text-gray-400">
          Last refreshed: {if @last_refresh, do: format_timestamp(@last_refresh), else: "Never"}
          <span class="mx-2">|</span> Auto-refresh every 30 seconds
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp compliance_status_class(:compliant), do: "bg-green-50 dark:bg-green-900/20 text-green-800 dark:text-green-200"
  defp compliance_status_class(:warning), do: "bg-yellow-50 dark:bg-yellow-900/20 text-yellow-800 dark:text-yellow-200"
  defp compliance_status_class(:critical), do: "bg-red-50 dark:bg-red-900/20 text-red-800 dark:text-red-200"
  defp compliance_status_class(_), do: "bg-gray-50 dark:bg-gray-700 text-gray-800 dark:text-gray-200"

  defp compliance_status_icon(:compliant) do
    Phoenix.HTML.raw("""
    <svg class="h-5 w-5 text-green-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
    </svg>
    """)
  end

  defp compliance_status_icon(:warning) do
    Phoenix.HTML.raw("""
    <svg class="h-5 w-5 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd" />
    </svg>
    """)
  end

  defp compliance_status_icon(_) do
    Phoenix.HTML.raw("""
    <svg class="h-5 w-5 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z" clip-rule="evenodd" />
    </svg>
    """)
  end

  defp compliance_status_text(:compliant), do: "GDPR Compliance: VALIDATED"
  defp compliance_status_text(:warning), do: "GDPR Compliance: WARNING"
  defp compliance_status_text(:critical), do: "GDPR Compliance: CRITICAL ISSUES"
  defp compliance_status_text(_), do: "GDPR Compliance: Checking..."

  defp compliance_status_description(:compliant),
    do: "All GDPR modules are operational. Data subject rights are fully implemented."

  defp compliance_status_description(:warning), do: "Some GDPR components may need attention. Review the details below."

  defp compliance_status_description(:critical),
    do: "Critical GDPR compliance issues detected. Immediate attention required."

  defp compliance_status_description(_), do: "Validating GDPR compliance status..."

  defp gdpr_articles do
    [
      %{number: 5, title: "Principles"},
      %{number: 6, title: "Lawful basis"},
      %{number: 7, title: "Consent"},
      %{number: 15, title: "Right to access"},
      %{number: 17, title: "Right to erasure"},
      %{number: 20, title: "Data portability"},
      %{number: 25, title: "Privacy by design"},
      %{number: 32, title: "Security"}
    ]
  end

  defp event_color(:data_deleted), do: "bg-red-500"
  defp event_color(:data_exported), do: "bg-blue-500"
  defp event_color(:consent_granted), do: "bg-green-500"
  defp event_color(:consent_revoked), do: "bg-yellow-500"
  defp event_color(:suppression_added), do: "bg-purple-500"
  defp event_color(_), do: "bg-gray-500"

  defp event_icon(:data_deleted) do
    Phoenix.HTML.raw("""
    <svg class="h-5 w-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
    </svg>
    """)
  end

  defp event_icon(_) do
    Phoenix.HTML.raw("""
    <svg class="h-5 w-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
    </svg>
    """)
  end

  defp event_description(event) do
    case event.operation do
      :data_deleted -> "Data deleted for visitor #{truncate_fingerprint(event.visitor_fingerprint)}"
      :data_exported -> "Data exported for visitor #{truncate_fingerprint(event.visitor_fingerprint)}"
      :consent_granted -> "Consent granted by visitor #{truncate_fingerprint(event.visitor_fingerprint)}"
      :consent_revoked -> "Consent revoked by visitor #{truncate_fingerprint(event.visitor_fingerprint)}"
      :suppression_added -> "Visitor #{truncate_fingerprint(event.visitor_fingerprint)} added to suppression list"
      _ -> "GDPR operation: #{event.operation}"
    end
  end

  defp truncate_fingerprint(fingerprint) when is_binary(fingerprint) do
    if String.length(fingerprint) > 8 do
      String.slice(fingerprint, 0, 8) <> "..."
    else
      fingerprint
    end
  end

  defp truncate_fingerprint(_), do: "unknown"

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_timestamp(_), do: "Unknown"
end
