defmodule PrismaticWeb.CerResultsLive do
  @moduledoc """
  Simple read-only display of uploaded CER reports.

  Displays results uploaded from local CER backend execution.
  No forms, no processing - just display data.
  """
  use PrismaticWeb, :live_view

  alias PrismaticCer.Reports

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "CER Výsledky")
      |> assign(:reports, [])
      |> assign(:selected_report, nil)
      |> assign(:loading, true)
      |> assign(:active_tab, :overview)

    if connected?(socket) do
      # Load reports
      send(self(), :load_reports)

      # Auto-refresh every 30 seconds
      :timer.send_interval(30_000, self(), :refresh)
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => report_id}, _uri, socket) do
    # Show detail view
    case Reports.get_report(report_id) do
      {:ok, report} ->
        {:noreply, assign(socket, :selected_report, report)}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Zpráva nenalezena")
         |> assign(:selected_report, nil)}
    end
  end

  def handle_params(_params, _uri, socket) do
    # List view
    {:noreply, assign(socket, :selected_report, nil)}
  end

  @impl true
  def handle_info(:load_reports, socket) do
    reports = load_all_reports()
    {:noreply, assign(socket, reports: reports, loading: false)}
  end

  def handle_info(:refresh, socket) do
    reports = load_all_reports()
    {:noreply, assign(socket, :reports, reports)}
  end

  @impl true
  def handle_event("back_to_list", _params, socket) do
    {:noreply, push_patch(socket, to: ~p"/cer/results")}
  end

  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, String.to_existing_atom(tab))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          CER Výsledky Šetření
        </h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Výsledky nahraných z lokálního CER serveru
        </p>
      </div>

      <%= if @selected_report do %>
        <.report_detail report={@selected_report} />
      <% else %>
        <.tabs_navigation active_tab={@active_tab} />
        <.reports_list reports={@reports} loading={@loading} active_tab={@active_tab} />
      <% end %>
    </div>
    """
  end

  # Tab navigation component
  defp tabs_navigation(assigns) do
    ~H"""
    <div class="mb-4 border-b border-gray-200 dark:border-gray-700">
      <ul class="flex flex-wrap -mb-px text-sm font-medium text-center" role="tablist">
        <li class="mr-2" role="presentation">
          <button
            phx-click="switch_tab"
            phx-value-tab="overview"
            class={[
              "inline-block p-4 border-b-2 rounded-t-lg",
              if(@active_tab == :overview,
                do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500",
                else:
                  "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
              )
            ]}
            type="button"
            role="tab"
          >
            Celkový přehled
          </button>
        </li>
        <li class="mr-2" role="presentation">
          <button
            phx-click="switch_tab"
            phx-value-tab="employees"
            class={[
              "inline-block p-4 border-b-2 rounded-t-lg",
              if(@active_tab == :employees,
                do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500",
                else:
                  "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
              )
            ]}
            type="button"
            role="tab"
          >
            Prověření zaměstnanců
          </button>
        </li>
        <li class="mr-2" role="presentation">
          <button
            phx-click="switch_tab"
            phx-value-tab="suppliers"
            class={[
              "inline-block p-4 border-b-2 rounded-t-lg",
              if(@active_tab == :suppliers,
                do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500",
                else:
                  "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
              )
            ]}
            type="button"
            role="tab"
          >
            Prověření dodavatelů
          </button>
        </li>
        <li class="mr-2" role="presentation">
          <button
            phx-click="switch_tab"
            phx-value-tab="risk"
            class={[
              "inline-block p-4 border-b-2 rounded-t-lg",
              if(@active_tab == :risk,
                do: "text-blue-600 border-blue-600 dark:text-blue-500 dark:border-blue-500",
                else:
                  "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
              )
            ]}
            type="button"
            role="tab"
          >
            Rizika
          </button>
        </li>
      </ul>
    </div>
    """
  end

  # List view - simple table
  defp reports_list(assigns) do
    # Filter reports based on active tab
    filtered_reports =
      case assigns.active_tab do
        :overview -> assigns.reports
        :employees -> Enum.filter(assigns.reports, &(&1.audit_type == "employee_screening"))
        :suppliers -> Enum.filter(assigns.reports, &(&1.audit_type == "supplier_vetting"))
        :risk -> filter_high_risk_reports(assigns.reports)
        _ -> assigns.reports
      end

    assigns = Map.put(assigns, :filtered_reports, filtered_reports)

    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
      <%= if @loading do %>
        <div class="p-8 text-center">
          <div class="inline-block animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <p class="mt-2 text-gray-600 dark:text-gray-400">Načítání...</p>
        </div>
      <% else %>
        <%= if @filtered_reports == [] do %>
          <div class="p-8 text-center">
            <p class="text-gray-600 dark:text-gray-400">Žádné výsledky</p>
            <p class="mt-2 text-sm text-gray-500">
              <%= empty_message(@active_tab) %>
            </p>
          </div>
        <% else %>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
              <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                <tr>
                  <th scope="col" class="px-6 py-3">ID Případu</th>
                  <th scope="col" class="px-6 py-3">Typ</th>
                  <th scope="col" class="px-6 py-3">IČO</th>
                  <th scope="col" class="px-6 py-3">Nahrán</th>
                  <th scope="col" class="px-6 py-3">Akce</th>
                </tr>
              </thead>
              <tbody>
                <%= for report <- @filtered_reports do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      <%= report.case_id %>
                    </td>
                    <td class="px-6 py-4">
                      <.audit_type_badge type={report.audit_type} />
                    </td>
                    <td class="px-6 py-4">
                      <%= report.ico || "-" %>
                    </td>
                    <td class="px-6 py-4">
                      <%= format_datetime(report.inserted_at) %>
                    </td>
                    <td class="px-6 py-4">
                      <.link
                        patch={~p"/cer/results/#{report.id}"}
                        class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                      >
                        Zobrazit
                      </.link>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  # Detail view - show HTML report
  defp report_detail(assigns) do
    ~H"""
    <div>
      <div class="mb-4">
        <button
          phx-click="back_to_list"
          class="text-blue-600 dark:text-blue-500 hover:underline flex items-center gap-2"
        >
          ← Zpět na seznam
        </button>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="mb-6 border-b pb-4">
          <h2 class="text-2xl font-bold text-gray-900 dark:text-white">
            <%= @report.case_id %>
          </h2>
          <div class="mt-2 flex gap-4 text-sm text-gray-600 dark:text-gray-400">
            <span>Typ: <.audit_type_badge type={@report.audit_type} /></span>
            <%= if @report.ico do %>
              <span>IČO: <%= @report.ico %></span>
            <% end %>
            <span>Nahrán: <%= format_datetime(@report.inserted_at) %></span>
          </div>
        </div>

        <div class="prose dark:prose-invert max-w-none">
          <%= raw(@report.html_report) %>
        </div>
      </div>
    </div>
    """
  end

  # Helper: audit type badge
  defp audit_type_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-1 rounded text-xs font-medium",
      case @type do
        "supplier_vetting" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
        "employee_screening" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        "comprehensive_audit" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
      end
    ]}>
      <%= format_audit_type(@type) %>
    </span>
    """
  end

  # Private helpers

  defp load_all_reports do
    # list_reports/1 returns list directly, already sorted by inserted_at desc
    Reports.list_reports(limit: 100, order_by: :inserted_at)
  rescue
    _ -> []
  end

  defp format_audit_type("supplier_vetting"), do: "Prověření dodavatele"
  defp format_audit_type("employee_screening"), do: "Prověření zaměstnance"
  defp format_audit_type("comprehensive_audit"), do: "Komplexní audit"
  defp format_audit_type(type), do: type

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%d.%m.%Y %H:%M")
  end

  defp empty_message(:overview), do: "Nahrajte výsledky z lokálního CER serveru"
  defp empty_message(:employees), do: "Žádné výsledky prověření zaměstnanců"
  defp empty_message(:suppliers), do: "Žádné výsledky prověření dodavatelů"
  defp empty_message(:risk), do: "Žádné reporty s vysokým rizikem"
  defp empty_message(_), do: "Žádné výsledky"

  # Filter reports by high risk levels (medium, high, critical)
  defp filter_high_risk_reports(reports) do
    Enum.filter(reports, fn report ->
      risk_level = get_risk_level(report)
      risk_level in ["medium", "high", "critical", :medium, :high, :critical]
    end)
  end

  # Extract risk level from report metadata
  defp get_risk_level(report) do
    metadata = report.metadata || %{}

    # Try different possible keys
    metadata["risk_level"] ||
    metadata[:risk_level] ||
    get_in(metadata, ["result", "risk_level"]) ||
    get_in(metadata, [:result, :risk_level]) ||
    "unknown"
  end
end
