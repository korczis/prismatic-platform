defmodule PrismaticWeb.DueDiligenceLive do
  @moduledoc """
  Due Diligence investigation dashboard with real-time streaming findings.

  Features:
  - Real-time investigation progress via Phoenix.PubSub
  - Live streaming of findings as they arrive from providers
  - Summary display with GO/NO_GO/CONDITIONAL_GO recommendation
  - Professional Flowbite card design
  - Empty state for new users
  - Loading states during investigation

  Routes:
  - `/dd` - Index (recent investigations)
  - `/dd/:id` - Show (live investigation progress + findings)

  ## Implementation

  Uses LiveView `stream/4` for efficient findings rendering with automatic
  DOM updates as new findings arrive via PubSub broadcast.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Agents.Societies.DueDiligenceSociety
  alias Prismatic.OSINT.{Finding, Summary, DDInvestigation}

  # ============================================================================
  # LiveView Lifecycle
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    # Index view - shows recent investigations from database
    recent_investigations = DDInvestigation.list_investigations(limit: 20, status: "completed")

    socket =
      socket
      |> assign(:page_title, "Due Diligence Investigations")
      |> assign(:view, :index)
      |> assign(:recent_investigations, recent_investigations)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => investigation_id}, _uri, socket) do
    # Show specific investigation with real-time updates
    socket =
      socket
      |> assign(:page_title, "Investigation #{String.slice(investigation_id, 0, 8)}")
      |> assign(:view, :show)
      |> assign(:investigation_id, investigation_id)
      |> assign(:summary, nil)
      |> assign(:status, :loading)
      |> assign(:active_tab, :overview)
      |> assign(:findings, [])

    # Subscribe to investigation updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")
    end

    # Try to get current status
    case DueDiligenceSociety.get_status(investigation_id) do
      {:ok, summary} ->
        # Investigation already completed
        socket =
          socket
          |> assign(:summary, summary)
          |> assign(:status, :completed)

        {:noreply, socket}

      {:error, :still_running} ->
        # Investigation in progress - will receive updates via PubSub
        {:noreply, assign(socket, :status, :running)}

      {:error, :not_found} ->
        # Not in GenServer state - try loading from database
        case DDInvestigation.get_investigation(investigation_id) do
          nil ->
            # Not found anywhere - invalid investigation ID
            socket =
              socket
              |> put_flash(:error, "Investigation not found")
              |> push_navigate(to: ~p"/dd")

            {:noreply, socket}

          db_investigation ->
            # Found in database - load completed investigation
            summary = build_summary_from_db(db_investigation)
            findings = load_findings_from_db(db_investigation)

            socket =
              socket
              |> assign(:summary, summary)
              |> assign(:findings, findings)
              |> assign(:status, :completed)

            {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    # Index view
    {:noreply, assign(socket, :view, :index)}
  end

  # ============================================================================
  # Event Handlers - PubSub Messages
  # ============================================================================

  @impl true
  def handle_info({:dd_finding, _investigation_id, finding}, socket) do
    # New finding arrived - add to list
    {:noreply, assign(socket, :findings, [finding | socket.assigns.findings])}
  end

  @impl true
  def handle_info({:dd_summary, _investigation_id, summary}, socket) do
    # Investigation completed - display summary
    socket =
      socket
      |> assign(:summary, summary)
      |> assign(:status, :completed)

    {:noreply, socket}
  end

  # ============================================================================
  # Event Handlers - User Actions
  # ============================================================================

  @impl true
  def handle_event("start_investigation", %{"subject" => subject}, socket) do
    case DueDiligenceSociety.start(subject) do
      {:ok, investigation_id} ->
        socket =
          socket
          |> put_flash(:info, "Investigation started: #{String.slice(investigation_id, 0, 8)}")
          |> push_navigate(to: ~p"/dd/#{investigation_id}")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to start investigation: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, String.to_existing_atom(tab))}
  end

  @impl true
  def handle_event("download_report", %{"format" => format}, socket) do
    # TODO: Generate and download report
    socket = put_flash(socket, :info, "Downloading #{format} report...")
    {:noreply, socket}
  end

  @impl true
  def handle_event("trigger_analysis", %{"category" => category}, socket) do
    # TODO: Trigger deeper analysis for category
    socket = put_flash(socket, :info, "Triggering #{category} deep analysis...")
    {:noreply, socket}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  def render(%{view: :index} = assigns) do
    ~H"""
    <div class="p-6">
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Due Diligence Investigations</h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          48-hour M&A Quick Scan intelligence reports
        </p>
      </div>

      <%!-- Start New Investigation Form --%>
      <div class="mb-8 p-6 bg-white dark:bg-gray-800 rounded-lg shadow">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Start New Investigation
        </h2>

        <form phx-submit="start_investigation" class="space-y-4">
          <div>
            <label for="subject" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Subject (Company Name or IČO)
            </label>
            <input
              type="text"
              id="subject"
              name="subject"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
              placeholder="e.g., REDACTED s.r.o."
              required
            />
          </div>

          <button
            type="submit"
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
          >
            Start Investigation
          </button>
        </form>
      </div>

      <%!-- Recent Investigations --%>
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="p-6 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Investigation History
          </h2>
          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
            Recent due diligence investigations
          </p>
        </div>

        <%= if Enum.empty?(@recent_investigations) do %>
          <%!-- Empty State --%>
          <div class="p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
              aria-hidden="true"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-semibold text-gray-900 dark:text-white">
              No investigations yet
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Start your first investigation using the form above
            </p>
          </div>
        <% else %>
          <%!-- Investigation List --%>
          <div class="divide-y divide-gray-200 dark:divide-gray-700">
            <%= for investigation <- @recent_investigations do %>
              <.link
                navigate={~p"/dd/#{investigation.investigation_id}"}
                class="block hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
              >
                <div class="p-6">
                  <div class="flex items-center justify-between">
                    <div class="flex-1">
                      <div class="flex items-center gap-3">
                        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                          <%= display_investigation_subject(investigation) %>
                        </h3>
                        <span class={"px-3 py-1 rounded-full text-xs font-medium #{recommendation_badge_class(String.to_existing_atom(investigation.summary["recommendation"]))}"}>
                          <%= String.upcase(investigation.summary["recommendation"]) %>
                        </span>
                        <span class={"px-2 py-1 rounded text-xs font-medium #{risk_badge_class(String.to_existing_atom(investigation.summary["overall_risk"]))}"}>
                          <%= String.upcase(investigation.summary["overall_risk"]) %> RISK
                        </span>
                      </div>

                      <div class="mt-2 flex items-center gap-4 text-sm text-gray-600 dark:text-gray-400">
                        <span>
                          <%= investigation.summary["findings_count"] %> findings
                        </span>
                        <span>•</span>
                        <span>
                          <%= format_datetime(investigation.completed_at) %>
                        </span>
                        <span>•</span>
                        <span>
                          <%= investigation.duration_seconds %>s duration
                        </span>
                      </div>
                    </div>

                    <div class="ml-4">
                      <svg
                        class="h-5 w-5 text-gray-400"
                        fill="none"
                        viewBox="0 0 24 24"
                        stroke="currentColor"
                      >
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M9 5l7 7-7 7"
                        />
                      </svg>
                    </div>
                  </div>
                </div>
              </.link>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def render(%{view: :show} = assigns) do
    assigns = assign(assigns, :findings_by_category, group_findings_by_category(assigns))

    ~H"""
    <div class="p-6">
      <%!-- Header --%>
      <div class="mb-6">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              M&A Quick Scan
            </h1>
            <p class="mt-2 text-gray-600 dark:text-gray-400">
              <%= if @summary, do: summary_subject_display(@summary), else: "Running investigation..." %>
            </p>
          </div>

          <%= if @status == :running do %>
            <div class="flex items-center">
              <svg
                class="animate-spin -ml-1 mr-3 h-5 w-5 text-blue-500"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle
                  class="opacity-25"
                  cx="12"
                  cy="12"
                  r="10"
                  stroke="currentColor"
                  stroke-width="4"
                >
                </circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              <span class="text-blue-600 dark:text-blue-400 font-medium">
                Investigation in progress...
              </span>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Summary Card (if completed) --%>
      <%= if @summary do %>
        <div class="mb-6 p-6 bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Investigation Summary
            </h2>
            <div class="flex items-center gap-3">
              <span class={"px-3 py-1 rounded-full text-sm font-medium #{recommendation_badge_class(@summary.recommendation)}"}>
                <%= Summary.recommendation_label(@summary.recommendation) %>
              </span>
              <%!-- Download Buttons --%>
              <button
                phx-click="download_report"
                phx-value-format="pdf"
                class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
              >
                📄 Download PDF
              </button>
              <button
                phx-click="download_report"
                phx-value-format="json"
                class="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 text-sm font-medium"
              >
                💾 Export JSON
              </button>
            </div>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Overall Risk</p>
              <p class="text-lg font-semibold text-gray-900 dark:text-white capitalize">
                <%= @summary.overall_risk %>
              </p>
            </div>

            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Findings</p>
              <p class="text-lg font-semibold text-gray-900 dark:text-white">
                <%= @summary.findings_count %>
              </p>
            </div>

            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Critical Flags</p>
              <p class="text-lg font-semibold text-gray-900 dark:text-white">
                <%= length(@summary.critical_flags) %>
              </p>
            </div>

            <div>
              <p class="text-sm text-gray-500 dark:text-gray-400">Confidence</p>
              <p class="text-lg font-semibold text-gray-900 dark:text-white">
                <%= if @summary.confidence, do: "#{round(@summary.confidence * 100)}%", else: "N/A" %>
              </p>
            </div>
          </div>
        </div>
      <% end %>

      <%!-- Tabbed Interface --%>
      <div class="mb-6">
        <div class="border-b border-gray-200 dark:border-gray-700">
          <nav class="flex space-x-8" aria-label="Tabs">
            <button
              phx-click="switch_tab"
              phx-value-tab="overview"
              class={"#{if @active_tab == :overview, do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
            >
              📊 Overview
              <span class="ml-2 py-0.5 px-2.5 rounded-full text-xs font-medium bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400">
                <%= length(@findings) %>
              </span>
            </button>

            <%= for category <- [:identity, :legal, :financial, :reputation, :technical, :relationships, :activity] do %>
              <% count = Map.get(@findings_by_category, category, []) |> length() %>
              <button
                phx-click="switch_tab"
                phx-value-tab={to_string(category)}
                class={"#{if @active_tab == category, do: "border-blue-500 text-blue-600 dark:text-blue-400", else: "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"} whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"}
              >
                <%= category_icon(category) %> <%= Finding.category_label(category) %>
                <span class="ml-2 py-0.5 px-2.5 rounded-full text-xs font-medium bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400">
                  <%= count %>
                </span>
              </button>
            <% end %>
          </nav>
        </div>
      </div>

      <%!-- Tab Content --%>
      <%= if @active_tab == :overview do %>
        <%= render_overview_tab(assigns) %>
      <% else %>
        <%= render_category_tab(assigns, @active_tab) %>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp group_findings_by_category(assigns) do
    Enum.group_by(assigns.findings, & &1.category)
  end

  defp category_icon(:identity), do: "🆔"
  defp category_icon(:legal), do: "⚖️"
  defp category_icon(:financial), do: "💰"
  defp category_icon(:reputation), do: "🌟"
  defp category_icon(:technical), do: "⚙️"
  defp category_icon(:relationships), do: "🤝"
  defp category_icon(:activity), do: "📈"

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <%!-- Category Summary Cards --%>
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for category <- [:identity, :legal, :financial, :reputation, :technical, :relationships, :activity] do %>
          <% findings = Map.get(@findings_by_category, category, []) %>
          <% highest_risk = findings |> Enum.map(& &1.risk_level) |> Enum.max(&risk_level_value/1, fn -> :low end) %>
          <div class="p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow border-l-4 #{category_border_color(highest_risk)}">
            <div class="flex items-center justify-between mb-3">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                <%= category_icon(category) %> <%= Finding.category_label(category) %>
              </h3>
              <span class={"px-2 py-1 rounded text-xs font-medium #{risk_badge_class(highest_risk)}"}>
                <%= String.upcase(to_string(highest_risk)) %>
              </span>
            </div>
            <p class="text-2xl font-bold text-gray-900 dark:text-white mb-2">
              <%= length(findings) %>
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400 mb-4">
              <%= if length(findings) == 1, do: "finding", else: "findings" %>
            </p>
            <button
              phx-click="switch_tab"
              phx-value-tab={to_string(category)}
              class="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
            >
              View Details →
            </button>
          </div>
        <% end %>
      </div>

      <%!-- All Findings List --%>
      <div>
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          All Findings (<%= length(@findings) %>)
        </h2>

        <div id="findings-container" class="space-y-4">
          <%= for finding <- @findings do %>
            <%= render_finding_card(assigns, finding) %>
          <% end %>
        </div>

        <%!-- Empty state --%>
        <%= if length(@findings) == 0 && @status != :loading do %>
          <div class="p-12 text-center bg-white dark:bg-gray-800 rounded-lg shadow">
            <%= if @status == :running do %>
              <svg
                class="animate-spin mx-auto h-12 w-12 text-blue-500"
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
              <h3 class="mt-4 text-sm font-semibold text-gray-900 dark:text-white">
                Gathering intelligence...
              </h3>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Findings will appear here as providers complete their analysis
              </p>
            <% else %>
              <p class="text-gray-500 dark:text-gray-400">No findings available</p>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_category_tab(assigns, category) do
    assigns = assign(assigns, :category, category)
    assigns = assign(assigns, :category_findings, Map.get(assigns.findings_by_category, category, []))

    ~H"""
    <div class="space-y-6">
      <%!-- Category Summary --%>
      <div class="p-6 bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-2xl font-semibold text-gray-900 dark:text-white">
            <%= category_icon(@category) %> <%= Finding.category_label(@category) %>
          </h2>
          <button
            phx-click="trigger_analysis"
            phx-value-category={to_string(@category)}
            class="px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 text-sm font-medium"
          >
            🔍 Deep Analysis
          </button>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div>
            <p class="text-sm text-gray-500 dark:text-gray-400">Total Findings</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              <%= length(@category_findings) %>
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-500 dark:text-gray-400">Critical Risk</p>
            <p class="text-2xl font-bold text-red-600 dark:text-red-400">
              <%= Enum.count(@category_findings, &(&1.risk_level == :critical)) %>
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-500 dark:text-gray-400">High Risk</p>
            <p class="text-2xl font-bold text-orange-600 dark:text-orange-400">
              <%= Enum.count(@category_findings, &(&1.risk_level == :high)) %>
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-500 dark:text-gray-400">Avg Confidence</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              <%= if length(@category_findings) > 0 do %>
                <% avg_confidence = (@category_findings |> Enum.map(& &1.confidence) |> Enum.sum()) / length(@category_findings) * 100 %>
                <%= round(avg_confidence) %>%
              <% else %>
                N/A
              <% end %>
            </p>
          </div>
        </div>

        <%!-- Action Buttons --%>
        <div class="mt-6 flex gap-3">
          <button
            phx-click="download_report"
            phx-value-format="pdf"
            phx-value-category={to_string(@category)}
            class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
          >
            📄 Download <%= Finding.category_label(@category) %> Report
          </button>
          <button class="px-4 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 text-sm font-medium">
            🔗 View Source Links
          </button>
          <button class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm font-medium">
            ✅ Mark as Reviewed
          </button>
        </div>
      </div>

      <%!-- Findings List --%>
      <div>
        <h3 class="text-lg font-semibold mb-4 text-gray-900 dark:text-white">
          Findings
        </h3>

        <%= if length(@category_findings) > 0 do %>
          <div class="space-y-4">
            <%= for finding <- @category_findings do %>
              <%= render_finding_card(assigns, finding) %>
            <% end %>
          </div>
        <% else %>
          <div class="p-12 text-center bg-white dark:bg-gray-800 rounded-lg shadow">
            <p class="text-gray-500 dark:text-gray-400">
              No findings in this category
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_finding_card(assigns, finding) do
    assigns = assign(assigns, :finding, finding)

    ~H"""
    <div
      id={"finding-#{@finding.id}"}
      class="p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow"
    >
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <div class="flex items-center gap-2 mb-2">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              <%= @finding.title %>
            </h3>
            <span class={"px-2 py-1 rounded text-xs font-medium #{risk_badge_class(@finding.risk_level)}"}>
              <%= String.upcase(to_string(@finding.risk_level)) %>
            </span>
          </div>

          <%= if @finding.snippet do %>
            <p class="text-gray-600 dark:text-gray-400 text-sm mb-3">
              <%= @finding.snippet %>
            </p>
          <% end %>

          <div class="flex items-center gap-4 text-sm mb-3">
            <span class="text-gray-500 dark:text-gray-400">
              Category: <span class="font-medium"><%= Finding.category_label(@finding.category) %></span>
            </span>

            <%= if @finding.confidence do %>
              <span class="text-gray-500 dark:text-gray-400">
                Confidence: <span class="font-medium"><%= round(@finding.confidence * 100) %>%</span>
              </span>
            <% end %>

            <%= if @finding.source_ref do %>
              <a
                href={@finding.source_ref}
                target="_blank"
                class="text-blue-600 dark:text-blue-400 hover:underline flex items-center gap-1"
              >
                🔗 Source →
              </a>
            <% end %>
          </div>

          <%!-- Action Buttons for Finding --%>
          <div class="flex gap-2">
            <button class="px-3 py-1.5 bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded text-xs font-medium hover:bg-gray-200 dark:hover:bg-gray-600">
              📋 Copy to Report
            </button>
            <button class="px-3 py-1.5 bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded text-xs font-medium hover:bg-gray-200 dark:hover:bg-gray-600">
              🔍 Investigate Further
            </button>
            <button class="px-3 py-1.5 bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded text-xs font-medium hover:bg-gray-200 dark:hover:bg-gray-600">
              ✅ Mark Verified
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp summary_subject_display(%Summary{subject: subject}) when is_binary(subject), do: subject
  defp summary_subject_display(%Summary{subject: %{name: name}}) when is_binary(name), do: name
  defp summary_subject_display(_), do: "Unknown Subject"

  defp recommendation_badge_class(:go), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp recommendation_badge_class(:no_go),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp recommendation_badge_class(:conditional_go),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp risk_badge_class(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp risk_badge_class(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp risk_badge_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp risk_badge_class(:critical),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp category_border_color(:low), do: "border-green-500"
  defp category_border_color(:medium), do: "border-yellow-500"
  defp category_border_color(:high), do: "border-orange-500"
  defp category_border_color(:critical), do: "border-red-500"

  defp risk_level_value(:low), do: 1
  defp risk_level_value(:medium), do: 2
  defp risk_level_value(:high), do: 3
  defp risk_level_value(:critical), do: 4

  # ============================================================================
  # Database Loading Helpers
  # ============================================================================

  defp display_investigation_subject(%{subject: subject}) when is_binary(subject), do: subject

  defp display_investigation_subject(%{subject: %{"name" => name}}) when is_binary(name),
    do: name

  defp display_investigation_subject(_), do: "Unknown Subject"

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
  end

  defp build_summary_from_db(db_investigation) do
    # Convert database investigation to Summary struct
    %Summary{
      investigation_id: db_investigation.investigation_id,
      subject: db_investigation.subject,
      recommendation: String.to_existing_atom(db_investigation.summary["recommendation"]),
      overall_risk: String.to_existing_atom(db_investigation.summary["overall_risk"]),
      confidence: db_investigation.summary["confidence"],
      findings_count: db_investigation.summary["findings_count"],
      critical_flags: [],
      providers_used: db_investigation.providers_used,
      started_at: db_investigation.started_at,
      completed_at: db_investigation.completed_at,
      duration_seconds: db_investigation.duration_seconds
    }
  end

  defp load_findings_from_db(db_investigation) do
    # Convert database findings to Finding structs
    Enum.map(db_investigation.findings, fn db_finding ->
      %Finding{
        id: db_finding.finding_id,
        title: db_finding.title,
        category: String.to_existing_atom(db_finding.category),
        risk_level: String.to_existing_atom(db_finding.risk_level),
        confidence: db_finding.confidence,
        snippet: db_finding.snippet,
        source_ref: db_finding.source_ref,
        metadata: db_finding.metadata || %{}
      }
    end)
  end

  # Helper functions for rendering
  defp display_investigation_subject(investigation) do
    case investigation.investigation_type do
      "company" ->
        investigation.target_company || "Unknown Company"
      "person" ->
        investigation.target_person || "Unknown Person"
      _ ->
        investigation.investigation_id
    end
  end

  defp format_datetime(nil), do: "N/A"
  defp format_datetime(datetime) do
    case DateTime.from_naive(datetime, "Etc/UTC") do
      {:ok, dt} ->
        Calendar.strftime(dt, "%b %d, %Y %I:%M %p")
      _ ->
        "Invalid date"
    end
  end
end
