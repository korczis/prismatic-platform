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
  alias Prismatic.OSINT.{Finding, Summary}

  # ============================================================================
  # LiveView Lifecycle
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    # Index view - shows recent investigations
    socket =
      socket
      |> assign(:page_title, "Due Diligence Investigations")
      |> assign(:view, :index)
      |> assign(:recent_investigations, [])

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
      |> stream_configure(:findings, dom_id: &("finding-#{&1.id}"))
      |> stream(:findings, [])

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
        # Invalid investigation ID
        socket =
          socket
          |> put_flash(:error, "Investigation not found")
          |> push_navigate(to: ~p"/dd")

        {:noreply, socket}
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
    # New finding arrived - stream it into UI
    {:noreply, stream_insert(socket, :findings, finding, at: 0)}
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

      <%!-- Recent Investigations (Empty State for MVP) --%>
      <div class="p-12 text-center bg-white dark:bg-gray-800 rounded-lg shadow">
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
    </div>
    """
  end

  @impl true
  def render(%{view: :show} = assigns) do
    ~H"""
    <div class="p-6">
      <%!-- Header --%>
      <div class="mb-8">
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              Investigation <%= String.slice(@investigation_id, 0, 8) %>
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
        <div class="mb-8 p-6 bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
              Investigation Summary
            </h2>
            <span class={"px-3 py-1 rounded-full text-sm font-medium #{recommendation_badge_class(@summary.recommendation)}"}>
              <%= Summary.recommendation_label(@summary.recommendation) %>
            </span>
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

      <%!-- Findings Stream --%>
      <div>
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">
          Findings (<%= Enum.count(@streams.findings) %>)
        </h2>

        <div id="findings-container" class="space-y-4" phx-update="stream">
          <%= for {dom_id, finding} <- @streams.findings do %>
            <div
              id={dom_id}
              class="p-6 bg-white dark:bg-gray-800 rounded-lg shadow hover:shadow-lg transition-shadow"
            >
              <div class="flex items-start justify-between">
                <div class="flex-1">
                  <div class="flex items-center gap-2 mb-2">
                    <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                      <%= finding.title %>
                    </h3>
                    <span class={"px-2 py-1 rounded text-xs font-medium #{risk_badge_class(finding.risk_level)}"}>
                      <%= String.upcase(to_string(finding.risk_level)) %>
                    </span>
                  </div>

                  <%= if finding.snippet do %>
                    <p class="text-gray-600 dark:text-gray-400 text-sm mb-3">
                      <%= finding.snippet %>
                    </p>
                  <% end %>

                  <div class="flex items-center gap-4 text-sm">
                    <span class="text-gray-500 dark:text-gray-400">
                      Category: <span class="font-medium"><%= Finding.category_label(finding.category) %></span>
                    </span>

                    <%= if finding.confidence do %>
                      <span class="text-gray-500 dark:text-gray-400">
                        Confidence: <span class="font-medium"><%= round(finding.confidence * 100) %>%</span>
                      </span>
                    <% end %>

                    <%= if finding.source_ref do %>
                      <a
                        href={finding.source_ref}
                        target="_blank"
                        class="text-blue-600 dark:text-blue-400 hover:underline"
                      >
                        Source →
                      </a>
                    <% end %>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>

        <%!-- Empty state for findings --%>
        <%= if Enum.count(@streams.findings) == 0 && @status != :loading do %>
          <div class="p-12 text-center bg-white dark:bg-gray-800 rounded-lg shadow">
            <%= if @status == :running do %>
              <svg
                class="animate-spin mx-auto h-12 w-12 text-blue-500"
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
              <h3 class="mt-4 text-sm font-semibold text-gray-900 dark:text-white">
                Gathering intelligence...
              </h3>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Findings will appear here as providers complete their analysis
              </p>
            <% else %>
              <p class="text-gray-500 dark:text-gray-400">
                No findings available
              </p>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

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
end
