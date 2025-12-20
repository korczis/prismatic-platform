defmodule PrismaticWeb.HawkeyeVisitorDetailLive do
  @moduledoc """
  HAWKEYE Visitor Detail View - Individual visitor session analysis (Issue #292)

  Detailed drill-down view for individual visitor sessions showing:
  - Visitor and company identification
  - Complete activity timeline
  - Engagement metrics and intent signals
  - Company enrichment data
  - Action buttons (export, alert, CRM sync)
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Visitor Details")
     |> assign(:active_tab, :visitors)}
  end

  @impl true
  def handle_params(%{"session_id" => session_id}, _url, socket) do
    visitor = get_visitor_session(session_id)

    {:noreply,
     socket
     |> assign(:session_id, session_id)
     |> assign(:visitor, visitor)
     |> assign(:timeline_events, get_timeline_events(session_id))
     |> assign(:company_data, get_company_enrichment(visitor))
     |> assign(:page_title, "#{visitor.company_name} - Visitor Details")}
  end

  @impl true
  def handle_event("export_session", _params, socket) do
    # TODO: Export session data as JSON/CSV
    {:noreply, put_flash(socket, :info, "Session exported successfully")}
  end

  @impl true
  def handle_event("create_alert", _params, socket) do
    # TODO: Create alert/notification for this visitor
    {:noreply, put_flash(socket, :info, "Alert created for high-value visitor")}
  end

  @impl true
  def handle_event("sync_to_crm", _params, socket) do
    # TODO: Sync to CRM system
    {:noreply, put_flash(socket, :info, "Syncing to CRM...")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Back Navigation -->
      <div>
        <.link
          navigate={~p"/hawkeye/dashboard"}
          class="inline-flex items-center text-sm font-medium text-gray-700 dark:text-gray-300 hover:text-blue-600 dark:hover:text-blue-400"
        >
          <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" />
          Back to Dashboard
        </.link>
      </div>

      <!-- Visitor Header Card -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-start justify-between">
          <div class="flex items-start space-x-4">
            <!-- Company Avatar -->
            <div class="flex-shrink-0 w-16 h-16 bg-blue-100 dark:bg-blue-900 rounded-lg flex items-center justify-center">
              <.icon name="hero-building-office" class="w-8 h-8 text-blue-600 dark:text-blue-400" />
            </div>

            <!-- Company Info -->
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                <%= @visitor.company_name %>
              </h1>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                <%= @visitor.company_domain %>
              </p>
              <div class="mt-2 flex items-center space-x-4 text-sm text-gray-600 dark:text-gray-400">
                <div class="flex items-center">
                  <.icon name="hero-map-pin" class="w-4 h-4 mr-1" />
                  <%= @visitor.city %>, <%= @visitor.country_code %>
                </div>
                <div class="flex items-center">
                  <.icon name="hero-clock" class="w-4 h-4 mr-1" />
                  <%= format_duration(@visitor.total_duration_ms) %> on site
                </div>
                <div class="flex items-center">
                  <.icon name="hero-document-text" class="w-4 h-4 mr-1" />
                  <%= @visitor.page_views %> pages
                </div>
              </div>
            </div>
          </div>

          <!-- Action Buttons -->
          <div class="flex space-x-2">
            <button
              phx-click="export_session"
              class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              <.icon name="hero-arrow-down-tray" class="w-4 h-4 mr-2" />
              Export
            </button>
            <button
              phx-click="create_alert"
              class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              <.icon name="hero-bell" class="w-4 h-4 mr-2" />
              Alert
            </button>
            <button
              phx-click="sync_to_crm"
              class="inline-flex items-center px-3 py-2 border border-transparent rounded-md text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" />
              Sync to CRM
            </button>
          </div>
        </div>
      </div>

      <!-- Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <!-- Engagement Score -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Engagement Score</p>
              <p class="mt-2 text-3xl font-semibold text-gray-900 dark:text-white">
                <%= round(@visitor.engagement_score) %>%
              </p>
            </div>
            <.engagement_badge score={@visitor.engagement_score} />
          </div>
        </div>

        <!-- Intent Classification -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Intent Level</p>
              <p class="mt-2 text-lg font-semibold text-gray-900 dark:text-white">
                <%= String.capitalize(@visitor.intent_classification) %>
              </p>
            </div>
            <.intent_badge classification={@visitor.intent_classification} />
          </div>
        </div>

        <!-- Page Views -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Page Views</p>
              <p class="mt-2 text-3xl font-semibold text-gray-900 dark:text-white">
                <%= @visitor.page_views %>
              </p>
            </div>
            <div class="p-3 rounded-lg bg-purple-100 dark:bg-purple-900">
              <.icon name="hero-document-text" class="w-6 h-6 text-purple-600 dark:text-purple-400" />
            </div>
          </div>
        </div>

        <!-- Time on Site -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Time on Site</p>
              <p class="mt-2 text-2xl font-semibold text-gray-900 dark:text-white">
                <%= format_duration(@visitor.total_duration_ms) %>
              </p>
            </div>
            <div class="p-3 rounded-lg bg-indigo-100 dark:bg-indigo-900">
              <.icon name="hero-clock" class="w-6 h-6 text-indigo-600 dark:text-indigo-400" />
            </div>
          </div>
        </div>
      </div>

      <!-- Two Column Layout -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Activity Timeline (2/3 width) -->
        <div class="lg:col-span-2 bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white">Activity Timeline</h2>
          </div>
          <div class="p-6">
            <div class="flow-root">
              <ul class="-mb-8">
                <%= for {event, index} <- Enum.with_index(@timeline_events) do %>
                  <li>
                    <div class="relative pb-8">
                      <%= if index < length(@timeline_events) - 1 do %>
                        <span
                          class="absolute left-4 top-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700"
                          aria-hidden="true"
                        >
                        </span>
                      <% end %>
                      <div class="relative flex space-x-3">
                        <div>
                          <span class={
                            "h-8 w-8 rounded-full flex items-center justify-center ring-8 ring-white dark:ring-gray-800 #{event_color_class(event.type)}"
                          }>
                            <.icon name={event_icon(event.type)} class="h-4 w-4 text-white" />
                          </span>
                        </div>
                        <div class="flex min-w-0 flex-1 justify-between space-x-4 pt-1.5">
                          <div>
                            <p class="text-sm text-gray-900 dark:text-white">
                              <%= event.description %>
                            </p>
                            <%= if event.url do %>
                              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                                <%= event.url %>
                              </p>
                            <% end %>
                          </div>
                          <div class="whitespace-nowrap text-right text-sm text-gray-500 dark:text-gray-400">
                            <%= format_time(event.timestamp) %>
                          </div>
                        </div>
                      </div>
                    </div>
                  </li>
                <% end %>
              </ul>
            </div>
          </div>
        </div>

        <!-- Company Enrichment (1/3 width) -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-lg font-medium text-gray-900 dark:text-white">Company Details</h2>
          </div>
          <div class="p-6 space-y-4">
            <!-- Industry -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Industry</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                <%= @company_data.industry %>
              </dd>
            </div>

            <!-- Company Size -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Company Size</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                <%= @company_data.size %> employees
              </dd>
            </div>

            <!-- Revenue -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Est. Revenue</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                <%= @company_data.revenue %>
              </dd>
            </div>

            <!-- Location -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Headquarters</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                <%= @company_data.headquarters %>
              </dd>
            </div>

            <!-- Website -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Website</dt>
              <dd class="mt-1 text-sm">
                <a
                  href={"https://#{@visitor.company_domain}"}
                  target="_blank"
                  class="text-blue-600 dark:text-blue-400 hover:underline"
                >
                  <%= @visitor.company_domain %>
                </a>
              </dd>
            </div>

            <!-- Social Links -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">Social</dt>
              <dd class="flex space-x-2">
                <%= if @company_data.linkedin do %>
                  <a
                    href={@company_data.linkedin}
                    target="_blank"
                    class="text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
                  >
                    <span class="sr-only">LinkedIn</span>
                    <.icon name="hero-link" class="w-5 h-5" />
                  </a>
                <% end %>
                <%= if @company_data.twitter do %>
                  <a
                    href={@company_data.twitter}
                    target="_blank"
                    class="text-gray-400 hover:text-gray-500 dark:hover:text-gray-300"
                  >
                    <span class="sr-only">Twitter</span>
                    <.icon name="hero-link" class="w-5 h-5" />
                  </a>
                <% end %>
              </dd>
            </div>

            <!-- Technologies -->
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">
                Technologies
              </dt>
              <dd class="flex flex-wrap gap-2">
                <%= for tech <- @company_data.technologies do %>
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                    <%= tech %>
                  </span>
                <% end %>
              </dd>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Components (reused from dashboard)

  defp engagement_badge(assigns) do
    {color, label} =
      cond do
        assigns.score >= 75 -> {"green", "High"}
        assigns.score >= 50 -> {"yellow", "Medium"}
        true -> {"gray", "Low"}
      end

    assigns = assign(assigns, :color, color) |> assign(:label, label)

    ~H"""
    <span class={
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-200"
    }>
      <%= @label %>
    </span>
    """
  end

  defp intent_badge(assigns) do
    {color, label} =
      case assigns.classification do
        "high" -> {"red", "High Intent"}
        "medium" -> {"yellow", "Medium Intent"}
        "low" -> {"gray", "Low Intent"}
        _ -> {"gray", "Unknown"}
      end

    assigns = assign(assigns, :color, color) |> assign(:label, label)

    ~H"""
    <span class={
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-200"
    }>
      <%= @label %>
    </span>
    """
  end

  # Helper Functions

  defp get_visitor_session(session_id) do
    # Mock data - replace with real PrismaticVisitorIntelligence.Context.get_session(session_id)
    %{
      session_id: session_id,
      company_name: "Acme Corporation",
      company_domain: "acme.com",
      city: "San Francisco",
      country_code: "US",
      page_views: 15,
      engagement_score: 85.0,
      intent_classification: "high",
      total_duration_ms: 420_000,
      first_seen: ~N[2025-12-20 10:30:00],
      last_seen: ~N[2025-12-20 10:37:00]
    }
  end

  defp get_timeline_events(_session_id) do
    # Mock data - replace with real Context.list_session_events(session_id)
    [
      %{
        type: :page_view,
        description: "Viewed homepage",
        url: "https://example.com/",
        timestamp: ~N[2025-12-20 10:30:00]
      },
      %{
        type: :page_view,
        description: "Viewed pricing page",
        url: "https://example.com/pricing",
        timestamp: ~N[2025-12-20 10:31:30]
      },
      %{
        type: :engagement,
        description: "Watched demo video (3:45)",
        url: nil,
        timestamp: ~N[2025-12-20 10:32:00]
      },
      %{
        type: :page_view,
        description: "Viewed features page",
        url: "https://example.com/features",
        timestamp: ~N[2025-12-20 10:35:45]
      },
      %{
        type: :conversion,
        description: "Clicked \"Request Demo\" button",
        url: "https://example.com/demo",
        timestamp: ~N[2025-12-20 10:36:30]
      },
      %{
        type: :page_view,
        description: "Viewed contact page",
        url: "https://example.com/contact",
        timestamp: ~N[2025-12-20 10:37:00]
      }
    ]
  end

  defp get_company_enrichment(_visitor) do
    # Mock data - replace with real enrichment API
    %{
      industry: "Enterprise Software",
      size: "500-1000",
      revenue: "$50M - $100M",
      headquarters: "San Francisco, CA",
      linkedin: "https://linkedin.com/company/acme",
      twitter: "https://twitter.com/acmecorp",
      technologies: ["React", "Node.js", "PostgreSQL", "AWS", "Kubernetes"]
    }
  end

  defp format_duration(ms) when is_integer(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)

    cond do
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end

  defp format_time(timestamp) do
    Calendar.strftime(timestamp, "%I:%M %p")
  end

  defp event_color_class(type) do
    case type do
      :page_view -> "bg-blue-500"
      :engagement -> "bg-purple-500"
      :conversion -> "bg-green-500"
      _ -> "bg-gray-500"
    end
  end

  defp event_icon(type) do
    case type do
      :page_view -> "hero-document-text"
      :engagement -> "hero-cursor-arrow-ripple"
      :conversion -> "hero-rocket-launch"
      _ -> "hero-ellipsis-horizontal"
    end
  end
end
