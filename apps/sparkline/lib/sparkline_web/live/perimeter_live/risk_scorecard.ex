defmodule SparklineWeb.PerimeterLive.RiskScorecard do
  @moduledoc """
  LiveView component for real-time risk scorecard visualization.

  Displays comprehensive risk assessment with:
  - Overall grade (A-F) and numeric score
  - 7 weighted risk factors with individual scores
  - Evidence chain with confidence levels
  - Trend analysis charts
  - Real-time updates via WebSocket
  """

  use SparklineWeb, :live_view

  alias Phoenix.PubSub

  require Logger

  # Using boundary interface pattern to avoid direct cross-app dependencies
  # 30 seconds
  @refresh_interval 30_000

  @impl true
  def mount(%{"domain" => domain}, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates for this domain
      PubSub.subscribe(Sparkline.PubSub, "risk_updates:#{domain}")

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:domain, domain)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:assessment, nil)
      |> assign(:selected_factor, nil)
      |> assign(:show_evidence, false)
      # :week, :month, :quarter
      |> assign(:trend_view, :week)
      |> load_assessment()

    {:ok, socket}
  end

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:domain, nil)
      |> assign(:loading, false)
      |> assign(:error, "No domain specified")
      |> assign(:assessment, nil)
      |> assign(:selected_factor, nil)
      |> assign(:show_evidence, false)
      |> assign(:trend_view, :week)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_factor", %{"factor" => factor_name}, socket) do
    factor = String.to_existing_atom(factor_name)
    socket = assign(socket, :selected_factor, factor)
    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_evidence", _params, socket) do
    socket = update(socket, :show_evidence, &(!&1))
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_trend_view", %{"view" => view}, socket) do
    trend_view = String.to_existing_atom(view)
    socket = assign(socket, :trend_view, trend_view)
    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket = load_assessment(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("export_report", _params, socket) do
    # Generate PDF or JSON report
    assessment = socket.assigns.assessment

    socket =
      if assessment do
        report_data = generate_report_data(assessment)

        push_event(socket, "download_report", %{
          data: Jason.encode!(report_data),
          filename: "risk_scorecard_#{assessment.domain}_#{Date.utc_today()}.json"
        })
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    socket = load_assessment(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:risk_updated, %{domain: domain} = assessment}, socket) do
    socket =
      if socket.assigns.domain == domain do
        socket
        |> assign(:assessment, assessment)
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> push_event("update_charts", %{
          trend_data: format_trend_data(assessment.trend_data, socket.assigns.trend_view),
          factor_data: format_factor_data(assessment.factors)
        })
      else
        socket
      end

    {:noreply, socket}
  end

  # Private functions

  defp load_assessment(socket) do
    domain = socket.assigns[:domain]

    if domain do
      Task.start(fn ->
        provider =
          Application.get_env(
            :sparkline,
            :external_risk_provider,
            Sparkline.Perimeter.DefaultRiskProvider
          )

        case provider.assess_risk(domain, include_trends: true, depth: :comprehensive) do
          {:ok, assessment} ->
            send(self(), {:risk_updated, assessment})

          {:error, reason} ->
            send(self(), {:assessment_error, reason})
        end
      end)

      assign(socket, :loading, true)
    else
      socket
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp format_trend_data(trend_data, view) do
    days =
      case view do
        :week -> 7
        :month -> 30
        :quarter -> 90
      end

    trend_data
    |> Enum.take(days)
    |> Enum.map(fn %{timestamp: timestamp, score: score, grade: grade} ->
      %{
        date: Calendar.strftime(timestamp, "%Y-%m-%d"),
        score: Float.round(score * 100, 1),
        grade: grade,
        numeric_grade: grade_to_numeric(grade)
      }
    end)
    |> Enum.reverse()
  end

  defp format_factor_data(factors) do
    Enum.map(factors, fn factor ->
      %{
        name: humanize_factor_name(factor.name),
        score: Float.round(factor.score * 100, 1),
        weight: Float.round(factor.weight * 100, 0),
        weighted_score: Float.round(factor.weighted_score * 100, 1),
        confidence: Float.round(factor.confidence * 100, 0),
        findings_count: length(factor.findings),
        severity_breakdown: calculate_severity_breakdown(factor.findings)
      }
    end)
  end

  defp calculate_severity_breakdown(findings) do
    findings
    |> Enum.group_by(& &1.severity)
    |> Map.new(fn {severity, items} ->
      {severity, length(items)}
    end)
    |> Map.merge(%{critical: 0, high: 0, medium: 0, low: 0, minimal: 0}, fn _k, v1, _v2 -> v1 end)
  end

  defp humanize_factor_name(atom) do
    atom
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp grade_to_numeric(:A), do: 900
  defp grade_to_numeric(:B), do: 750
  defp grade_to_numeric(:C), do: 600
  defp grade_to_numeric(:D), do: 450
  defp grade_to_numeric(:F), do: 300

  defp grade_to_color(:A), do: "green"
  defp grade_to_color(:B), do: "blue"
  defp grade_to_color(:C), do: "yellow"
  defp grade_to_color(:D), do: "orange"
  defp grade_to_color(:F), do: "red"

  defp level_to_badge_class(:minimal), do: "bg-green-100 text-green-800"
  defp level_to_badge_class(:low), do: "bg-blue-100 text-blue-800"
  defp level_to_badge_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp level_to_badge_class(:high), do: "bg-orange-100 text-orange-800"
  defp level_to_badge_class(:critical), do: "bg-red-100 text-red-800"

  defp trend_color(:improving), do: "text-green-600"
  defp trend_color(:stable), do: "text-gray-600"
  defp trend_color(:degrading), do: "text-red-600"

  defp generate_report_data(assessment) do
    %{
      generated_at: DateTime.utc_now(),
      domain: assessment.domain,
      assessed_at: assessment.assessed_at,
      score: assessment.score,
      grade: assessment.grade,
      numeric_grade: assessment.numeric_grade,
      level: assessment.level,
      trend: assessment.trend,
      factors: Enum.map(assessment.factors, &format_factor_for_report/1),
      evidence_count: length(assessment.evidence),
      high_priority_findings: extract_high_priority_findings(assessment),
      recommendations: assessment.recommendations,
      next_review: assessment.next_review
    }
  end

  defp format_factor_for_report(factor) do
    %{
      name: factor.name,
      score: factor.score,
      weight: factor.weight,
      weighted_score: factor.weighted_score,
      confidence: factor.confidence,
      findings_summary: %{
        total: length(factor.findings),
        critical: count_by_severity(factor.findings, :critical),
        high: count_by_severity(factor.findings, :high),
        medium: count_by_severity(factor.findings, :medium),
        low: count_by_severity(factor.findings, :low)
      }
    }
  end

  defp count_by_severity(findings, severity) do
    Enum.count(findings, fn f -> Map.get(f, :severity) == severity end)
  end

  defp extract_high_priority_findings(assessment) do
    assessment.evidence
    |> Enum.filter(fn e -> e.severity in [:critical, :high] end)
    |> Enum.take(10)
    |> Enum.map(fn e ->
      %{
        id: e.id,
        finding: e.finding,
        severity: e.severity,
        source: e.source,
        confidence: e.confidence,
        timestamp: e.timestamp
      }
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Header -->
        <div class="bg-white shadow-sm rounded-lg mb-6">
          <div class="px-6 py-4 border-b border-gray-200">
            <div class="flex items-center justify-between">
              <div>
                <h1 class="text-2xl font-semibold text-gray-900">Risk Scorecard</h1>
                <p class="mt-1 text-sm text-gray-500">
                  {if @domain,
                    do: "Security assessment for #{@domain}",
                    else: "Select a domain to assess"}
                </p>
              </div>
              <div class="flex items-center space-x-3">
                <%= if @assessment do %>
                  <button
                    phx-click="export_report"
                    class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50"
                  >
                    <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                      />
                    </svg>
                    Export Report
                  </button>
                <% end %>
                <button
                  phx-click="refresh"
                  disabled={@loading}
                  class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 disabled:opacity-50"
                >
                  <svg
                    class={"w-4 h-4 mr-2 #{if @loading, do: "animate-spin"}"}
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                    />
                  </svg>
                  {if @loading, do: "Loading...", else: "Refresh"}
                </button>
              </div>
            </div>
          </div>
        </div>

        <%= if @error do %>
          <!-- Error State -->
          <div class="bg-red-50 border-l-4 border-red-400 p-4 mb-6">
            <div class="flex">
              <div class="flex-shrink-0">
                <svg class="h-5 w-5 text-red-400" viewBox="0 0 20 20" fill="currentColor">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
              <div class="ml-3">
                <p class="text-sm text-red-700">
                  {@error}
                </p>
              </div>
            </div>
          </div>
        <% end %>

        <%= if @assessment do %>
          <!-- Main Score Card -->
          <div class="bg-white shadow-lg rounded-lg mb-6">
            <div class="p-6">
              <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
                <!-- Grade Display -->
                <div class="text-center">
                  <div class={"inline-flex items-center justify-center w-32 h-32 rounded-full text-6xl font-bold text-white bg-#{grade_to_color(@assessment.grade)}-500"}>
                    {@assessment.grade}
                  </div>
                  <p class="mt-2 text-lg font-medium text-gray-900">
                    Security Grade
                  </p>
                  <p class="text-3xl font-bold text-gray-900 mt-1">
                    {@assessment.numeric_grade}
                  </p>
                  <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-medium mt-2 " <> level_to_badge_class(@assessment.level)}>
                    {String.capitalize(to_string(@assessment.level))} Risk
                  </span>
                </div>
                
    <!-- Risk Score & Trend -->
                <div class="flex flex-col justify-center">
                  <dl class="space-y-4">
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Risk Score</dt>
                      <dd class="mt-1 text-3xl font-semibold text-gray-900">
                        {Float.round(@assessment.score * 100, 1)}%
                      </dd>
                    </div>
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Trend</dt>
                      <dd class={"mt-1 flex items-center text-lg font-medium " <> trend_color(@assessment.trend)}>
                        <svg
                          class="w-5 h-5 mr-1"
                          fill="none"
                          stroke="currentColor"
                          viewBox="0 0 24 24"
                        >
                          <%= case @assessment.trend do %>
                            <% :improving -> %>
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                              />
                            <% :degrading -> %>
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M13 17h8m0 0V9m0 8l-8-8-4 4-6-6"
                              />
                            <% _ -> %>
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M5 12h14"
                              />
                          <% end %>
                        </svg>
                        {String.capitalize(to_string(@assessment.trend))}
                      </dd>
                    </div>
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Last Assessment</dt>
                      <dd class="mt-1 text-sm text-gray-900">
                        {Calendar.strftime(@assessment.assessed_at, "%B %d, %Y at %I:%M %p")}
                      </dd>
                    </div>
                  </dl>
                </div>
                
    <!-- Quick Stats -->
                <div class="flex flex-col justify-center">
                  <dl class="space-y-4">
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Evidence Points</dt>
                      <dd class="mt-1 text-2xl font-semibold text-gray-900">
                        {length(@assessment.evidence)}
                      </dd>
                    </div>
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Risk Factors</dt>
                      <dd class="mt-1 text-2xl font-semibold text-gray-900">
                        {length(@assessment.factors)}
                      </dd>
                    </div>
                    <div>
                      <dt class="text-sm font-medium text-gray-500">Next Review</dt>
                      <dd class="mt-1 text-sm text-gray-900">
                        {Calendar.strftime(@assessment.next_review, "%B %d, %Y")}
                      </dd>
                    </div>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Risk Factors Breakdown -->
          <div class="bg-white shadow rounded-lg mb-6">
            <div class="px-6 py-4 border-b border-gray-200">
              <h2 class="text-lg font-semibold text-gray-900">Risk Factor Analysis</h2>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <%= for factor <- @assessment.factors do %>
                  <div
                    class="border rounded-lg p-4 cursor-pointer hover:bg-gray-50 transition-colors"
                    phx-click="select_factor"
                    phx-value-factor={factor.name}
                  >
                    <div class="flex items-center justify-between">
                      <div class="flex-1">
                        <h3 class="text-sm font-medium text-gray-900">
                          {humanize_factor_name(factor.name)}
                        </h3>
                        <div class="mt-2 flex items-center">
                          <div class="flex-1 bg-gray-200 rounded-full h-2">
                            <div
                              class={"h-2 rounded-full #{risk_score_color_class(factor.score)}"}
                              style={"width: #{factor.score * 100}%"}
                            >
                            </div>
                          </div>
                          <span class="ml-3 text-sm font-medium text-gray-900">
                            {Float.round(factor.score * 100, 1)}%
                          </span>
                        </div>
                      </div>
                      <div class="ml-6 text-right">
                        <p class="text-sm text-gray-500">Weight</p>
                        <p class="text-lg font-semibold text-gray-900">
                          {Float.round(factor.weight * 100, 0)}%
                        </p>
                      </div>
                      <div class="ml-6 text-right">
                        <p class="text-sm text-gray-500">Confidence</p>
                        <p class="text-lg font-semibold text-gray-900">
                          {Float.round(factor.confidence * 100, 0)}%
                        </p>
                      </div>
                      <div class="ml-6 text-right">
                        <p class="text-sm text-gray-500">Findings</p>
                        <p class="text-lg font-semibold text-gray-900">
                          {length(factor.findings)}
                        </p>
                      </div>
                    </div>

                    <%= if @selected_factor == factor.name do %>
                      <div class="mt-4 pt-4 border-t">
                        <h4 class="text-sm font-medium text-gray-700 mb-2">
                          Finding Severity Breakdown
                        </h4>
                        <div class="grid grid-cols-5 gap-2">
                          <%= for {severity, count} <- calculate_severity_breakdown(factor.findings) do %>
                            <div class="text-center">
                              <span class={"inline-flex items-center justify-center px-2 py-1 text-xs font-medium rounded-full #{severity_badge_class(severity)}"}>
                                {String.capitalize(to_string(severity))}
                              </span>
                              <p class="mt-1 text-sm font-semibold text-gray-900">{count}</p>
                            </div>
                          <% end %>
                        </div>

                        <%= if length(factor.findings) > 0 do %>
                          <div class="mt-4">
                            <h4 class="text-sm font-medium text-gray-700 mb-2">Top Findings</h4>
                            <ul class="space-y-2">
                              <%= for finding <- Enum.take(factor.findings, 3) do %>
                                <li class="flex items-start">
                                  <span class={"flex-shrink-0 inline-block w-2 h-2 mt-1.5 rounded-full #{severity_dot_class(finding.severity)}"}>
                                  </span>
                                  <span class="ml-2 text-sm text-gray-600">
                                    {Map.get(finding, :description, "Finding")}
                                  </span>
                                </li>
                              <% end %>
                            </ul>
                          </div>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Trend Chart -->
          <div class="bg-white shadow rounded-lg mb-6">
            <div class="px-6 py-4 border-b border-gray-200">
              <div class="flex items-center justify-between">
                <h2 class="text-lg font-semibold text-gray-900">Risk Trend Analysis</h2>
                <div class="flex space-x-2">
                  <button
                    phx-click="change_trend_view"
                    phx-value-view="week"
                    class={"px-3 py-1 text-sm font-medium rounded-md #{if @trend_view == :week, do: "bg-blue-100 text-blue-700", else: "text-gray-700 hover:bg-gray-100"}"}
                  >
                    Week
                  </button>
                  <button
                    phx-click="change_trend_view"
                    phx-value-view="month"
                    class={"px-3 py-1 text-sm font-medium rounded-md #{if @trend_view == :month, do: "bg-blue-100 text-blue-700", else: "text-gray-700 hover:bg-gray-100"}"}
                  >
                    Month
                  </button>
                  <button
                    phx-click="change_trend_view"
                    phx-value-view="quarter"
                    class={"px-3 py-1 text-sm font-medium rounded-md #{if @trend_view == :quarter, do: "bg-blue-100 text-blue-700", else: "text-gray-700 hover:bg-gray-100"}"}
                  >
                    Quarter
                  </button>
                </div>
              </div>
            </div>
            <div class="p-6">
              <div id="risk-trend-chart" phx-hook="RiskTrendChart" class="h-64">
                <canvas id="trend-canvas"></canvas>
              </div>
            </div>
          </div>
          
    <!-- Evidence Chain -->
          <div class="bg-white shadow rounded-lg mb-6">
            <div class="px-6 py-4 border-b border-gray-200">
              <div class="flex items-center justify-between">
                <h2 class="text-lg font-semibold text-gray-900">Evidence Chain</h2>
                <button
                  phx-click="toggle_evidence"
                  class="text-sm text-blue-600 hover:text-blue-700 font-medium"
                >
                  {if @show_evidence, do: "Hide", else: "Show"} Evidence
                </button>
              </div>
            </div>

            <%= if @show_evidence do %>
              <div class="p-6">
                <div class="overflow-x-auto">
                  <table class="min-w-full divide-y divide-gray-200">
                    <thead>
                      <tr>
                        <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                          Source
                        </th>
                        <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                          Finding
                        </th>
                        <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                          Severity
                        </th>
                        <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                          Confidence
                        </th>
                        <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                          Timestamp
                        </th>
                      </tr>
                    </thead>
                    <tbody class="bg-white divide-y divide-gray-200">
                      <%= for evidence <- Enum.take(@assessment.evidence, 20) do %>
                        <tr class="hover:bg-gray-50">
                          <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                            {format_source_name(evidence.source)}
                          </td>
                          <td class="px-6 py-4 text-sm text-gray-500">
                            {evidence.finding}
                          </td>
                          <td class="px-6 py-4 whitespace-nowrap">
                            <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{severity_badge_class(evidence.severity)}"}>
                              {String.capitalize(to_string(evidence.severity))}
                            </span>
                          </td>
                          <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                            {Float.round(evidence.confidence * 100, 0)}%
                          </td>
                          <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                            {Calendar.strftime(evidence.timestamp, "%m/%d %I:%M %p")}
                          </td>
                        </tr>
                      <% end %>
                    </tbody>
                  </table>
                </div>

                <%= if length(@assessment.evidence) > 20 do %>
                  <div class="mt-4 text-center">
                    <p class="text-sm text-gray-500">
                      Showing 20 of {length(@assessment.evidence)} evidence points
                    </p>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
          
    <!-- Recommendations -->
          <%= if @assessment.recommendations && length(@assessment.recommendations) > 0 do %>
            <div class="bg-white shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200">
                <h2 class="text-lg font-semibold text-gray-900">Recommendations</h2>
              </div>
              <div class="p-6">
                <ul class="space-y-3">
                  <%= for {recommendation, index} <- Enum.with_index(@assessment.recommendations) do %>
                    <li class="flex items-start">
                      <span class="flex-shrink-0 inline-flex items-center justify-center w-6 h-6 rounded-full bg-blue-100 text-blue-600 text-xs font-medium">
                        {index + 1}
                      </span>
                      <span class="ml-3 text-sm text-gray-700">
                        {recommendation}
                      </span>
                    </li>
                  <% end %>
                </ul>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
    </div>

    <div
      id="risk-scorecard-hooks"
      phx-hook="RiskScorecardHooks"
      data-trend-data={
        Jason.encode!(format_trend_data((@assessment && @assessment.trend_data) || [], @trend_view))
      }
      data-factor-data={Jason.encode!(format_factor_data((@assessment && @assessment.factors) || []))}
    >
    </div>
    """
  end

  # Helper functions for template
  defp risk_score_color_class(score) when score <= 0.25, do: "bg-green-500"
  defp risk_score_color_class(score) when score <= 0.50, do: "bg-yellow-500"
  defp risk_score_color_class(score) when score <= 0.75, do: "bg-orange-500"
  defp risk_score_color_class(_), do: "bg-red-500"

  defp severity_badge_class(:critical), do: "bg-red-100 text-red-800"
  defp severity_badge_class(:high), do: "bg-orange-100 text-orange-800"
  defp severity_badge_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_badge_class(:low), do: "bg-blue-100 text-blue-800"
  defp severity_badge_class(_), do: "bg-gray-100 text-gray-800"

  defp severity_dot_class(:critical), do: "bg-red-500"
  defp severity_dot_class(:high), do: "bg-orange-500"
  defp severity_dot_class(:medium), do: "bg-yellow-500"
  defp severity_dot_class(:low), do: "bg-blue-500"
  defp severity_dot_class(_), do: "bg-gray-500"

  defp format_source_name(source) when is_atom(source) do
    source
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_source_name(source), do: to_string(source)
end
