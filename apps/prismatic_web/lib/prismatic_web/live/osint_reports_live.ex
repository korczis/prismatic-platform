defmodule PrismaticWeb.OsintReportsLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:reports, [])
      |> assign(:search_query, "")
      |> assign(:filter_type, "all")
      |> assign(:filter_status, "all")
      |> assign(:page, 1)
      |> assign(:per_page, 20)
      |> load_reports()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "OSINT Reports")
    |> assign(:report, nil)
  end

  defp apply_action(socket, :show, %{"id" => id}) do
    report = get_report(id)

    socket
    |> assign(:page_title, "Report: #{report.target}")
    |> assign(:report, report)
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    report = get_report(id)

    socket
    |> assign(:page_title, "Edit Report: #{report.target}")
    |> assign(:report, report)
  end

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  def handle_event("filter_type", %{"type" => type}, socket) do
    socket =
      socket
      |> assign(:filter_type, type)
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:filter_status, status)
      |> assign(:page, 1)
      |> load_reports()

    {:noreply, socket}
  end

  def handle_event("delete_report", %{"id" => _id}, socket) do
    # TODO: Implement actual deletion
    socket =
      socket
      |> put_flash(:info, "Report deleted successfully")
      |> load_reports()

    {:noreply, socket}
  end

  def handle_event("export_report", %{"id" => _id, "format" => format}, socket) do
    # TODO: Implement export functionality
    {:noreply, put_flash(socket, :info, "Export started for #{format} format")}
  end

  @impl true
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="flex items-center justify-between mb-8">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            OSINT Reports
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-300">
            Manage and review intelligence gathering reports
          </p>
        </div>
        <.link
          navigate={~p"/osint/analyze"}
          class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
        >
          New Analysis
        </.link>
      </div>

      <!-- Filters and Search -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Search - 1/3 -->
          <div class="col-span-1">
            <.form for={%{}} as={:search} phx-submit="search" phx-change="search" class="flex">
              <div class="relative flex-1">
                <.icon name="magnifying-glass" class="absolute left-3 top-1/2 transform -translate-y-1/2 w-5 h-5 text-gray-400" />
                <.input
                  type="text"
                  name="query"
                  value={@search_query}
                  placeholder="Search targets, types, or content..."
                  class="pl-10"
                />
              </div>
            </.form>
          </div>

          <!-- Type Filter - 1/3 -->
          <div class="col-span-1">
            <.input
              type="select"
              name="type"
              value={@filter_type}
              phx-change="filter_type"
              options={[
                {"All Types", "all"},
                {"Email", "email"},
                {"Domain", "domain"},
                {"IP Address", "ip"},
                {"Text", "text"},
                {"Phone", "phone"},
                {"Social", "social"}
              ]}
            />
          </div>

          <!-- Status Filter - 1/3 -->
          <div class="col-span-1">
            <.input
              type="select"
              name="status"
              value={@filter_status}
              phx-change="filter_status"
              options={[
                {"All Statuses", "all"},
                {"Completed", "completed"},
                {"Running", "running"},
                {"Failed", "failed"},
                {"Queued", "queued"}
              ]}
            />
          </div>
        </div>
      </div>

      <!-- Reports Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-6 py-3">Target</th>
                <th scope="col" class="px-6 py-3">Type</th>
                <th scope="col" class="px-6 py-3">Status</th>
                <th scope="col" class="px-6 py-3">Progress</th>
                <th scope="col" class="px-6 py-3">Created</th>
                <th scope="col" class="px-6 py-3">Duration</th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for report <- @reports do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4">
                    <div class="font-medium text-gray-900 dark:text-white">
                      <%= report.target %>
                    </div>
                    <%= if report.description do %>
                      <div class="text-sm text-gray-500 dark:text-gray-400">
                        <%= report.description %>
                      </div>
                    <% end %>
                  </td>
                  <td class="px-6 py-4">
                    <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300">
                      <%= report.type %>
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <span class={"#{status_color(report.status)} text-xs font-medium px-2.5 py-0.5 rounded"}>
                      <%= report.status %>
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <%= if report.status == "running" do %>
                      <div class="flex items-center">
                        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2 mr-2">
                          <div
                            class="bg-blue-600 h-2 rounded-full"
                            style={"width: #{report.progress}%"}
                          >
                          </div>
                        </div>
                        <span class="text-sm text-gray-600 dark:text-gray-300">
                          <%= report.progress %>%
                        </span>
                      </div>
                    <% else %>
                      <span class="text-gray-400">-</span>
                    <% end %>
                  </td>
                  <td class="px-6 py-4">
                    <%= report.created_at %>
                  </td>
                  <td class="px-6 py-4">
                    <%= report.duration %>
                  </td>
                  <td class="px-6 py-4">
                    <div class="flex space-x-2">
                      <.link
                        navigate={~p"/osint/reports/#{report.id}"}
                        class="text-blue-600 hover:text-blue-700 dark:text-blue-400 font-medium"
                      >
                        View
                      </.link>
                      <%= if report.status == "completed" do %>
                        <button
                          phx-click="export_report"
                          phx-value-id={report.id}
                          phx-value-format="pdf"
                          class="text-green-600 hover:text-green-700 dark:text-green-400 font-medium"
                        >
                          Export
                        </button>
                      <% end %>
                      <button
                        phx-click="delete_report"
                        phx-value-id={report.id}
                        data-confirm="Are you sure you want to delete this report?"
                        class="text-red-600 hover:text-red-700 dark:text-red-400 font-medium"
                      >
                        Delete
                      </button>
                    </div>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>

        <%= if @reports == [] do %>
          <div class="text-center text-gray-500 dark:text-gray-400 py-12">
            <.icon name="document-text" class="w-16 h-16 mx-auto mb-4 opacity-50" />
            <h3 class="text-lg font-medium mb-2">No reports found</h3>
            <p class="mb-4">
              <%= if @search_query != "" or @filter_type != "all" or @filter_status != "all" do %>
                Try adjusting your search or filters
              <% else %>
                Start your first intelligence gathering operation
              <% end %>
            </p>
            <.link
              navigate={~p"/osint/analyze"}
              class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
            >
              Create First Report
            </.link>
          </div>
        <% end %>
      </div>

      <!-- Pagination -->
      <%= if length(@reports) > 0 do %>
        <div class="mt-6 flex items-center justify-between">
          <div class="text-sm text-gray-700 dark:text-gray-300">
            Showing <%= (@page - 1) * @per_page + 1 %> to <%= min(@page * @per_page, length(@reports)) %> of <%= length(@reports) %> results
          </div>
          <div class="flex space-x-2">
            <button
              class="px-3 py-2 text-sm font-medium text-gray-500 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-600 dark:text-gray-400 dark:hover:bg-gray-700"
              disabled={@page == 1}
            >
              Previous
            </button>
            <button class="px-3 py-2 text-sm font-medium text-gray-500 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-600 dark:text-gray-400 dark:hover:bg-gray-700">
              Next
            </button>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  def render(%{live_action: :show} = assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="flex items-center justify-between mb-8">
        <div>
          <.link
            navigate={~p"/osint/reports"}
            class="text-blue-600 hover:text-blue-700 dark:text-blue-400 font-medium mb-2 inline-block"
          >
            ← Back to Reports
          </.link>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            <%= @report.target %>
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-300">
            <%= @report.type %> analysis report
          </p>
        </div>
        <div class="flex space-x-2">
          <button
            phx-click="export_report"
            phx-value-id={@report.id}
            phx-value-format="pdf"
            class="bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
          >
            Export PDF
          </button>
          <.link
            navigate={~p"/osint/reports/#{@report.id}/edit"}
            class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
          >
            Edit Report
          </.link>
        </div>
      </div>

      <!-- Report Content -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Main Content -->
        <div class="space-y-6">
          <!-- Summary -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Executive Summary
            </h2>
            <p class="text-gray-600 dark:text-gray-300">
              <%= @report.summary || "No summary available yet." %>
            </p>
          </div>

          <!-- Findings -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Key Findings
            </h2>
            <%= if @report.findings && length(@report.findings) > 0 do %>
              <div class="space-y-4">
                <%= for finding <- @report.findings do %>
                  <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                    <div class="flex items-start justify-between">
                      <div>
                        <h3 class="font-medium text-gray-900 dark:text-white">
                          <%= finding.title %>
                        </h3>
                        <p class="text-gray-600 dark:text-gray-300 mt-1">
                          <%= finding.description %>
                        </p>
                      </div>
                      <span class={"#{severity_color(finding.severity)} text-xs font-medium px-2.5 py-0.5 rounded"}>
                        <%= finding.severity %>
                      </span>
                    </div>
                  </div>
                <% end %>
              </div>
            <% else %>
              <p class="text-gray-500 dark:text-gray-400">No findings available.</p>
            <% end %>
          </div>

          <!-- Raw Data -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Raw Data
            </h2>
            <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 font-mono text-sm overflow-x-auto">
              <pre><%= @report.raw_data || "No raw data available." %></pre>
            </div>
          </div>
        </div>

        <!-- Sidebar -->
        <div class="space-y-6">
          <!-- Report Info -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Report Information
            </h2>
            <dl class="space-y-3">
              <div>
                <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Status</dt>
                <dd>
                  <span class={"#{status_color(@report.status)} text-xs font-medium px-2.5 py-0.5 rounded"}>
                    <%= @report.status %>
                  </span>
                </dd>
              </div>
              <div>
                <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Created</dt>
                <dd class="text-gray-900 dark:text-white"><%= @report.created_at %></dd>
              </div>
              <div>
                <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Duration</dt>
                <dd class="text-gray-900 dark:text-white"><%= @report.duration %></dd>
              </div>
              <div>
                <dt class="text-sm font-medium text-gray-600 dark:text-gray-300">Data Sources</dt>
                <dd class="text-gray-900 dark:text-white"><%= length(@report.sources || []) %></dd>
              </div>
            </dl>
          </div>

          <!-- Sources -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Data Sources
            </h2>
            <%= if @report.sources && length(@report.sources) > 0 do %>
              <div class="space-y-2">
                <%= for source <- @report.sources do %>
                  <div class="flex items-center text-sm">
                    <div class="w-2 h-2 bg-green-500 rounded-full mr-2"></div>
                    <span class="text-gray-900 dark:text-white"><%= source.name %></span>
                  </div>
                <% end %>
              </div>
            <% else %>
              <p class="text-gray-500 dark:text-gray-400 text-sm">No sources listed.</p>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  def render(%{live_action: :edit} = assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="flex items-center justify-between mb-8">
        <div>
          <.link
            navigate={~p"/osint/reports/#{@report.id}"}
            class="text-blue-600 hover:text-blue-700 dark:text-blue-400 font-medium mb-2 inline-block"
          >
            ← Back to Report
          </.link>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Edit Report
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-300">
            Update report metadata and notes
          </p>
        </div>
      </div>

      <!-- Edit Form -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <.form for={%{}} as={:report} class="space-y-6">
          <div>
            <.input
              type="text"
              name="target"
              label="Target"
              value={@report.target}
              disabled
            />
          </div>

          <div>
            <.input
              type="select"
              name="type"
              label="Type"
              value={@report.type}
              disabled
              options={[
                {"Email", "email"},
                {"Domain", "domain"},
                {"IP Address", "ip"},
                {"Text", "text"},
                {"Phone", "phone"},
                {"Social", "social"}
              ]}
            />
          </div>

          <div>
            <.input
              type="textarea"
              name="description"
              label="Description"
              value={@report.description}
              rows="3"
            />
          </div>

          <div>
            <.input
              type="textarea"
              name="notes"
              label="Notes"
              value={@report.notes}
              rows="5"
              placeholder="Add any additional notes or observations..."
            />
          </div>

          <div class="flex justify-end space-x-2">
            <.link
              navigate={~p"/osint/reports/#{@report.id}"}
              class="bg-gray-600 hover:bg-gray-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
            >
              Cancel
            </.link>
            <button
              type="submit"
              class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg font-medium transition-colors"
            >
              Save Changes
            </button>
          </div>
        </.form>
      </div>
    </div>
    """
  end

  defp status_color("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp status_color("running"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp status_color("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp status_color("queued"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp status_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp severity_color("high"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp severity_color("medium"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp severity_color("low"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp severity_color(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp load_reports(socket) do
    # TODO: Replace with actual data loading based on filters
    reports = get_mock_reports()
    assign(socket, :reports, reports)
  end

  defp get_report(id) do
    # TODO: Replace with actual data fetching
    %{
      id: id,
      target: "example@company.com",
      type: "email",
      status: "completed",
      progress: 100,
      created_at: "2 hours ago",
      duration: "1m 30s",
      description: "Intelligence gathering for corporate email address",
      summary: "Comprehensive analysis of email address reveals corporate association, social media presence, and potential security exposure through data breaches.",
      findings: [
        %{
          title: "Corporate Association Confirmed",
          description: "Email address is associated with Acme Corp, a Fortune 500 company.",
          severity: "low"
        },
        %{
          title: "Social Media Exposure",
          description: "Found LinkedIn and Twitter profiles linked to this email address.",
          severity: "medium"
        },
        %{
          title: "Data Breach Exposure",
          description: "Email found in 2 major data breaches from 2019 and 2021.",
          severity: "high"
        }
      ],
      sources: [
        %{name: "Shodan"},
        %{name: "Google Search"},
        %{name: "Social Media APIs"},
        %{name: "Breach Databases"}
      ],
      raw_data: "{\"email\": \"example@company.com\", \"domain\": \"company.com\", \"mx_records\": [...]}",
      notes: ""
    }
  end

  defp get_mock_reports do
    [
      %{
        id: "1",
        target: "example@company.com",
        type: "email",
        status: "completed",
        progress: 100,
        created_at: "2 hours ago",
        duration: "1m 30s",
        description: "Corporate email analysis"
      },
      %{
        id: "2",
        target: "malicious-domain.com",
        type: "domain",
        status: "running",
        progress: 65,
        created_at: "1 day ago",
        duration: "15m 42s",
        description: "Suspicious domain investigation"
      },
      %{
        id: "3",
        target: "192.168.1.100",
        type: "ip",
        status: "failed",
        progress: 0,
        created_at: "3 days ago",
        duration: "30s",
        description: "Network reconnaissance"
      }
    ]
  end
end