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
    # NOTE: get_report/1 is currently a stub returning only {:error, :not_found}
    # This pattern match is ready for when full implementation is added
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
        <%= if @active_tab == :risk do %>
          <.risk_overview />
        <% else %>
          <.reports_list reports={@reports} loading={@loading} active_tab={@active_tab} />
        <% end %>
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
                else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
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
                else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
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
                else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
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
                else: "border-transparent hover:text-gray-600 hover:border-gray-300 dark:hover:text-gray-300"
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
        # ATOM comparison!
        :employees -> Enum.filter(assigns.reports, &(&1.audit_type == :employee_screening))
        # ATOM comparison!
        :suppliers -> Enum.filter(assigns.reports, &(&1.audit_type == :supplier_vetting))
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
              {empty_message(@active_tab)}
            </p>
          </div>
        <% else %>
          <div class="overflow-x-auto">
            <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
              <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                <tr>
                  <th scope="col" class="px-6 py-3">Jméno firmy</th>
                  <th scope="col" class="px-6 py-3">IČO</th>
                  <th scope="col" class="px-6 py-3">Typ</th>
                  <th scope="col" class="px-6 py-3">Úroveň rizika</th>
                  <th scope="col" class="px-6 py-3">Nahráno</th>
                  <th scope="col" class="px-6 py-3">Akce</th>
                </tr>
              </thead>
              <tbody>
                <%= for report <- @filtered_reports do %>
                  <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                    <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                      {get_company_name(report)}
                    </td>
                    <td class="px-6 py-4">
                      {report.ico || "-"}
                    </td>
                    <td class="px-6 py-4">
                      <.audit_type_badge type={report.audit_type} />
                    </td>
                    <td class="px-6 py-4">
                      <.risk_badge level={get_risk_level(report)} />
                    </td>
                    <td class="px-6 py-4">
                      {format_date(report.inserted_at)}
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
            {get_company_name(@report)}
          </h2>
          <div class="mt-2 flex flex-wrap gap-4 text-sm text-gray-600 dark:text-gray-400">
            <span>ID případu: <span class="font-mono">{@report.case_id}</span></span>
            <span>Typ: <.audit_type_badge type={@report.audit_type} /></span>
            <%= if @report.ico do %>
              <span>IČO: {@report.ico}</span>
            <% end %>
            <span>Nahrán: {format_datetime(@report.inserted_at)}</span>
          </div>
        </div>

        <div class="max-w-none">
          {raw(@report.html_report)}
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
      {format_audit_type(@type)}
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

  defp format_date(datetime) do
    Calendar.strftime(datetime, "%d.%m.%Y")
  end

  defp get_company_name(report) do
    # Company name is in json_report, not metadata
    # metadata only contains: generated_at, platform, version
    json_report = report.json_report || %{}
    metadata = report.metadata || %{}

    cond do
      # Primary source: json_report.result.company_name
      company_name = get_in(json_report, ["result", "company_name"]) ->
        if company_name != "Unknown Company", do: company_name

      # Try json_report.result.company_info.name
      company_name = get_in(json_report, ["result", "company_info", "name"]) ->
        company_name

      # Try json_report.result.company_info.trade_name
      company_name = get_in(json_report, ["result", "company_info", "trade_name"]) ->
        company_name

      # Legacy: try metadata paths (for old reports)
      company_name = get_in(metadata, ["result", "company_name"]) ->
        if company_name != "Unknown Company", do: company_name

      company_name = get_in(metadata, ["result", "company_info", "name"]) ->
        company_name

      # Fallback to ICO if available
      report.ico ->
        "IČO: #{report.ico}"

      # No information available
      true ->
        "Neznámá firma"
    end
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

  # Extract risk level from report metadata or json_report
  defp get_risk_level(report) do
    metadata = report.metadata || %{}
    json_report = report.json_report || %{}

    # Try different possible keys (metadata first, then json_report)
    risk_level =
      metadata["risk_level"] ||
        metadata[:risk_level] ||
        get_in(metadata, ["result", "risk_level"]) ||
        get_in(metadata, [:result, :risk_level]) ||
        get_in(json_report, ["result", "risk_level"]) ||
        get_in(json_report, [:result, :risk_level]) ||
        "unknown"

    # Convert atom to string if needed
    if is_atom(risk_level), do: Atom.to_string(risk_level), else: risk_level
  end

  # Risk Overview Component (copied from CER Dashboard)
  defp risk_overview(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Risk Overview -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Přehled rizik
        </h3>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Risk Levels Explanation -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Definice úrovní rizik
            </h4>
            <div class="space-y-3">
              <.risk_level_item
                level="minimal"
                score="0.0-0.1"
                description="Žádné problémy nenalezeny"
                compliant={true}
              />
              <.risk_level_item
                level="low"
                score="0.1-0.3"
                description="Drobné problémy"
                compliant={true}
              />
              <.risk_level_item
                level="medium"
                score="0.3-0.5"
                description="Určité obavy"
                compliant={true}
              />
              <.risk_level_item
                level="high"
                score="0.5-0.7"
                description="Významné obavy"
                compliant={false}
              />
              <.risk_level_item
                level="critical"
                score="0.7-1.0"
                description="Vážné problémy"
                compliant={false}
              />
            </div>
          </div>
          
    <!-- Compliance Threshold -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Prahy shody
            </h4>
            <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
              <div class="flex items-center justify-between mb-2">
                <span class="text-sm text-gray-600 dark:text-gray-400">V souladu</span>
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
                <span class="text-yellow-600 font-medium">0.5 (práh)</span>
                <span>1.0</span>
              </div>
            </div>
            <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
              Subjekty s rizikovým skóre nad 0,5 jsou považovány za neshodné s požadavky CER/NIS2. Vyžadují okamžitou pozornost a nápravná opatření.
            </p>
          </div>
        </div>
      </div>
      <!-- Epistemic Decision Factors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Epistemické rizikové faktory
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <.risk_factor_card
            name="Právní"
            description="Soudní spory, insolvence, exekuce"
            weight="30%"
            icon="scale"
          />
          <.risk_factor_card
            name="Finanční"
            description="Nespolehlivý plátce DPH, finanční zdraví"
            weight="25%"
            icon="currency"
          />
          <.risk_factor_card
            name="Provozní"
            description="Stav registrace, správní přestupky"
            weight="25%"
            icon="cog"
          />
          <.risk_factor_card
            name="Compliance"
            description="Sankce, PEP status, GDPR"
            weight="20%"
            icon="clipboard"
          />
        </div>
      </div>
    </div>
    """
  end

  # Helper: risk level item with badge and compliance status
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

  # Helper: risk badge with color coding
  defp risk_badge(assigns) do
    ~H"""
    <span class={[
      "px-2 py-1 rounded text-xs font-medium",
      case @level do
        "minimal" -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
        "low" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        "medium" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
        "high" -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
        "critical" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
      end
    ]}>
      {String.capitalize(@level)}
    </span>
    """
  end

  # Helper: epistemic risk factor card
  defp risk_factor_card(assigns) do
    ~H"""
    <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
      <div class="flex items-center mb-2">
        <.risk_factor_icon icon={@icon} />
        <span class="ml-2 font-medium text-gray-900 dark:text-white">{@name}</span>
      </div>
      <p class="text-sm text-gray-500 dark:text-gray-400">{@description}</p>
      <p class="mt-2 text-xs text-blue-600 dark:text-blue-400">Váha: {@weight}</p>
    </div>
    """
  end

  # Helper: risk factor icons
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
end
