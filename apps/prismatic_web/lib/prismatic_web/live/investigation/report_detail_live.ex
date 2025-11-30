defmodule PrismaticWeb.Investigation.ReportDetailLive do
  @moduledoc """
  Report Detail Page - Final epistemic OSINT report with export options.

  Features:
  - Executive summary with key findings
  - Risk assessment with visualization
  - Evidence grid with confidence scores
  - Sources list with URLs and timestamps
  - Export buttons (PDF, JSON, CSV)
  - Mobile-responsive Flowbite design
  - Markdown rendering for report sections

  Router: /investigations/reports/:id
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """
  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => report_id}, _session, socket) do
    socket =
      socket
      |> assign(:report_id, report_id)
      |> assign(:loading, true)
      |> load_report()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export", %{"format" => format}, socket) do
    report = socket.assigns.report

    {:noreply,
     socket
     |> put_flash(:info, "Downloading report as #{String.upcase(format)}...")
     |> push_navigate(to: ~p"/investigations/export/report/#{report.id}?format=#{format}")}
  end

  defp load_report(socket) do
    report_id = socket.assigns.report_id

    # Use Repo.get (not get_report!) to return nil instead of raising
    case Prismatic.Repo.get(Prismatic.Investigations.EpistemicReport, report_id) do
      nil ->
        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Report not found")
        |> push_navigate(to: ~p"/investigations/cases")

      report ->
        # Preload run and case
        case Investigations.get_run_with_results(report.run_id) do
          {:ok, run} ->
            socket
            |> assign(:loading, false)
            |> assign(:report, report)
            |> assign(:run, run)
            |> assign(:case, run.case)
            |> assign(:page_title, "Report: #{String.slice(report_id, 0, 8)}")

          {:error, _reason} ->
            socket
            |> assign(:loading, false)
            |> put_flash(:error, "Failed to load run data")
            |> push_navigate(to: ~p"/investigations/cases")
        end
    end
  rescue
    e ->
      Logger.error("Failed to load report: #{inspect(e)}")

      socket
      |> assign(:loading, false)
      |> put_flash(:error, "Failed to load report")
      |> push_navigate(to: ~p"/investigations/cases")
  end

  # Helper to get confidence score from schema field or metadata
  defp get_confidence_score(report) do
    # Try direct field first (for future schema), then metadata (for current data)
    Map.get(report, :confidence_score) ||
      get_in(report.metadata || %{}, ["confidence_score"])
  end

  # Helper to get recommendations from schema field or metadata
  defp get_recommendations(report) do
    # Try direct field first, then metadata
    Map.get(report, :recommendations) ||
      get_in(report.metadata || %{}, ["recommendations"]) ||
      []
  end

  # Helper to get risk level from risk_assessment (handles both "level" and "overall_risk" keys)
  defp get_risk_level_str(risk_assessment) do
    Map.get(risk_assessment, "level") ||
      Map.get(risk_assessment, "overall_risk") ||
      "low"
  end

  # Helper to get risk score from risk_assessment (handles both "score" and "risk_score" keys)
  defp get_risk_score(risk_assessment) do
    Map.get(risk_assessment, "score") ||
      Map.get(risk_assessment, "risk_score")
  end

  # Helper to get mitigation strategies (handles both "mitigation" and "mitigation_strategies" keys)
  defp get_mitigation(risk_assessment) do
    Map.get(risk_assessment, "mitigation") ||
      Map.get(risk_assessment, "mitigation_strategies") ||
      []
  end

  defp risk_level_color(:low), do: "text-green-600 dark:text-green-400"
  defp risk_level_color(:medium), do: "text-yellow-600 dark:text-yellow-400"
  defp risk_level_color(:high), do: "text-orange-600 dark:text-orange-400"
  defp risk_level_color(:critical), do: "text-red-600 dark:text-red-400"
  defp risk_level_color(_), do: "text-gray-600 dark:text-gray-400"

  defp risk_level_bg(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp risk_level_bg(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp risk_level_bg(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp risk_level_bg(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp risk_level_bg(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp confidence_color(confidence) when confidence >= 0.8, do: "text-green-600 dark:text-green-400"
  defp confidence_color(confidence) when confidence >= 0.6, do: "text-yellow-600 dark:text-yellow-400"
  defp confidence_color(_), do: "text-red-600 dark:text-red-400"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <!-- Breadcrumb -->
      <nav class="mb-6 flex" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/investigations/cases"}
              class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-400 dark:hover:text-white"
            >
              Cases
            </.link>
          </li>
          <%= if @loading == false do %>
            <li>
              <div class="flex items-center">
                <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
                <.link
                  navigate={~p"/investigations/cases/#{@case.id}"}
                  class="ml-1 text-sm font-medium text-gray-700 hover:text-blue-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                >
                  {@case.identifier}
                </.link>
              </div>
            </li>
            <li>
              <div class="flex items-center">
                <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
                <.link
                  navigate={~p"/investigations/runs/#{@run.id}"}
                  class="ml-1 text-sm font-medium text-gray-700 hover:text-blue-600 md:ml-2 dark:text-gray-400 dark:hover:text-white"
                >
                  Run #{String.slice(@run.id, 0, 8)}
                </.link>
              </div>
            </li>
          <% end %>
          <li>
            <div class="flex items-center">
              <svg class="w-6 h-6 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                Report
              </span>
            </div>
          </li>
        </ol>
      </nav>

      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-600 dark:text-gray-400">Loading report...</span>
        </div>
      <% else %>
        <!-- Report Header -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Epistemic OSINT Report
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Generated {Calendar.strftime(@report.generated_at, "%Y-%m-%d %H:%M:%S")}
              </p>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-300">
                Target: {@case.identifier} ({@case.identifier_type})
              </p>
            </div>

            <div class="mt-4 md:mt-0 flex flex-col gap-2">
              <button
                phx-click="export"
                phx-value-format="pdf"
                class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-red-600 hover:bg-red-700"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
                  />
                </svg>
                Export PDF
              </button>

              <button
                phx-click="export"
                phx-value-format="json"
                class="inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"
                  />
                </svg>
                Export JSON
              </button>

              <button
                phx-click="export"
                phx-value-format="csv"
                class="inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 17v-2m3 2v-4m3 4v-6m2 10H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
                Export CSV
              </button>
            </div>
          </div>
        </div>
        
    <!-- Executive Summary -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
          <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
            Executive Summary
          </h2>

          <div class="prose dark:prose-invert max-w-none">
            <p class="text-gray-700 dark:text-gray-300">
              {Map.get(@report, :summary, "No summary available")}
            </p>
          </div>

          <% confidence = get_confidence_score(@report) %>
          <%= if confidence do %>
            <div class="mt-4 flex items-center gap-2">
              <span class="text-sm text-gray-600 dark:text-gray-400">
                Overall Confidence:
              </span>
              <span class={"text-sm font-semibold #{confidence_color(confidence)}"}>
                {Float.round(confidence * 100, 1)}%
              </span>
            </div>
          <% end %>
        </div>
        
    <!-- Risk Assessment -->
        <%= if @report.risk_assessment do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Risk Assessment
            </h2>

            <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div>
                <div class="flex items-center justify-between mb-4">
                  <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                    Risk Level
                  </span>
                  <% # Valid risk levels whitelist for memory safety
                  risk_level_str = get_risk_level_str(@report.risk_assessment)

                  risk_level =
                    case risk_level_str do
                      "low" -> :low
                      "medium" -> :medium
                      "high" -> :high
                      "critical" -> :critical
                      _ -> :low
                    end %>
                  <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium #{risk_level_bg(risk_level)}"}>
                    {String.upcase(to_string(risk_level_str))}
                  </span>
                </div>

                <% risk_score = get_risk_score(@report.risk_assessment) %>
                <%= if risk_score do %>
                  <div class="mb-4">
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm text-gray-600 dark:text-gray-400">
                        Risk Score
                      </span>
                      <span class={"text-sm font-semibold #{risk_level_color(risk_level)}"}>
                        {Float.round(risk_score * 100, 1)}/100
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 rounded-full h-2.5 dark:bg-gray-700">
                      <div
                        class={"h-2.5 rounded-full #{if risk_score >= 0.7, do: "bg-red-600", else: if(risk_score >= 0.4, do: "bg-yellow-500", else: "bg-green-500")}"}
                        style={"width: #{risk_score * 100}%"}
                      />
                    </div>
                  </div>
                <% end %>

                <%= if Map.get(@report.risk_assessment, "factors") do %>
                  <div>
                    <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">
                      Risk Factors
                    </h3>
                    <ul class="space-y-1">
                      <%= for factor <- Map.get(@report.risk_assessment, "factors", []) do %>
                        <li class="text-sm text-gray-700 dark:text-gray-300 flex items-start">
                          <svg class="h-4 w-4 text-red-500 mr-2 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                              clip-rule="evenodd"
                            />
                          </svg>
                          {factor}
                        </li>
                      <% end %>
                    </ul>
                  </div>
                <% end %>
              </div>

              <% mitigation_list = get_mitigation(@report.risk_assessment) %>
              <%= if length(mitigation_list) > 0 do %>
                <div>
                  <h3 class="text-sm font-medium text-gray-900 dark:text-white mb-2">
                    Recommended Mitigation
                  </h3>
                  <ul class="space-y-1">
                    <%= for mitigation <- mitigation_list do %>
                      <li class="text-sm text-gray-700 dark:text-gray-300 flex items-start">
                        <svg class="h-4 w-4 text-green-500 mr-2 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                            clip-rule="evenodd"
                          />
                        </svg>
                        {mitigation}
                      </li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Evidence Grid -->
        <%= if @report.evidence && length(@report.evidence) > 0 do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Evidence
            </h2>

            <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
              <%= for evidence <- @report.evidence do %>
                <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                  <div class="flex items-start justify-between">
                    <div class="flex-1">
                      <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                        {Map.get(evidence, "type", "Unknown")}
                      </h3>
                      <p class="text-xs text-gray-600 dark:text-gray-400 mt-1">
                        Source: {Map.get(evidence, "source", "—")}
                      </p>

                      <%= if Map.get(evidence, "severity") do %>
                        <span class={"mt-2 inline-flex items-center px-2 py-0.5 rounded text-xs font-medium #{if Map.get(evidence, "severity") == "high", do: "bg-red-100 text-red-800", else: if(Map.get(evidence, "severity") == "medium", do: "bg-yellow-100 text-yellow-800", else: "bg-gray-100 text-gray-800")}"}>
                          {Map.get(evidence, "severity")}
                        </span>
                      <% end %>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Sources List -->
        <%= if @report.sources && length(@report.sources) > 0 do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 mb-6">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Sources
            </h2>

            <div class="overflow-hidden shadow ring-1 ring-black ring-opacity-5 rounded-lg">
              <table class="min-w-full divide-y divide-gray-300 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-700">
                  <tr>
                    <th
                      scope="col"
                      class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
                    >
                      Type
                    </th>
                    <th
                      scope="col"
                      class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
                    >
                      URL
                    </th>
                    <th
                      scope="col"
                      class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
                    >
                      Timestamp
                    </th>
                  </tr>
                </thead>
                <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
                  <%= for source <- @report.sources do %>
                    <tr>
                      <td class="px-4 py-3 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                        {Map.get(source, "type", "—")}
                      </td>
                      <td class="px-4 py-3 text-sm text-blue-600 dark:text-blue-400">
                        <%= if Map.get(source, "url") do %>
                          <a
                            href={Map.get(source, "url")}
                            target="_blank"
                            rel="noopener noreferrer"
                            class="hover:underline"
                          >
                            {String.slice(Map.get(source, "url"), 0, 50)}...
                          </a>
                        <% else %>
                          —
                        <% end %>
                      </td>
                      <td class="px-4 py-3 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                        {Map.get(source, "timestamp", "—")}
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          </div>
        <% end %>
        
    <!-- Recommendations -->
        <% recommendations = get_recommendations(@report) %>
        <%= if length(recommendations) > 0 do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Recommendations
            </h2>

            <div class="space-y-3">
              <%= for rec <- recommendations do %>
                <div class="bg-blue-50 dark:bg-blue-900/20 border-l-4 border-blue-400 p-4">
                  <div class="flex items-start">
                    <div class="flex-shrink-0">
                      <svg class="h-5 w-5 text-blue-400" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </div>
                    <div class="ml-3 flex-1">
                      <div class="flex items-center justify-between">
                        <p class="text-sm font-medium text-blue-800 dark:text-blue-200">
                          {Map.get(rec, "action", "")}
                        </p>
                        <span class={"ml-2 inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{if Map.get(rec, "priority") == "high", do: "bg-red-100 text-red-800", else: if(Map.get(rec, "priority") == "medium", do: "bg-yellow-100 text-yellow-800", else: "bg-gray-100 text-gray-800")}"}>
                          {Map.get(rec, "priority", "normal")}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end
