defmodule DashboardWeb.DashboardLive do
  @moduledoc """
  PrismaticUI Dashboard Example

  This LiveView demonstrates the usage of various PrismaticUI components
  in a real-world dashboard scenario, including:

  - Real-time charts with Chart.js integration
  - Advanced data tables with sorting and filtering
  - Status indicators and progress tracking
  - Interactive modals and forms
  - Investigation-style components

  Features showcased:
  - Live data updates via Phoenix PubSub
  - Component composition and reusability
  - Responsive design and mobile support
  - Dark mode theming
  - Accessibility compliance
  """

  use DashboardWeb, :live_view
  import PrismaticUI.Components

  alias Dashboard.{Metrics, Users, Investigations}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Dashboard.PubSub, "metrics")
      Phoenix.PubSub.subscribe(Dashboard.PubSub, "users")
      Phoenix.PubSub.subscribe(Dashboard.PubSub, "investigations")

      # Schedule periodic updates
      :timer.send_interval(5000, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "PrismaticUI Dashboard")
      |> assign_dashboard_data()
      |> assign_chart_data()
      |> assign_table_data()
      |> assign_investigation_data()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Header -->
      <header class="bg-gray-900 border-b border-white/10 px-6 py-4">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <h1 class="text-xl font-bold">PrismaticUI Dashboard</h1>
            <.status_badge status={:active} />
          </div>
          <div class="flex items-center space-x-4">
            <.health_indicator status={@system_health} show_text />
            <button
              phx-click="refresh_dashboard"
              class="px-3 py-1.5 bg-blue-600 hover:bg-blue-700 rounded-lg text-sm font-medium transition-colors"
            >
              Refresh
            </button>
          </div>
        </div>
      </header>

      <!-- Main Content -->
      <main class="p-6">
        <!-- Metrics Overview -->
        <section class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <div class="bg-gray-900 rounded-lg p-6 border border-white/5">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-gray-400 text-sm">Active Users</p>
                <p class="text-2xl font-bold text-white">{@metrics.active_users}</p>
              </div>
              <.activity_indicator active={true} color={:green} size={:lg} />
            </div>
            <div class="mt-4">
              <.progress_bar
                value={@metrics.active_users}
                max={@metrics.total_users}
                show_percentage={false}
                size={:sm}
                color={:green}
              />
            </div>
          </div>

          <div class="bg-gray-900 rounded-lg p-6 border border-white/5">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-gray-400 text-sm">System Load</p>
                <p class="text-2xl font-bold text-white">{@metrics.system_load}%</p>
              </div>
              <.confidence_gauge score={@metrics.system_load / 100} size={:md} show_score={false} />
            </div>
          </div>

          <div class="bg-gray-900 rounded-lg p-6 border border-white/5">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-gray-400 text-sm">Investigations</p>
                <p class="text-2xl font-bold text-white">{length(@investigations)}</p>
              </div>
              <.status_badge status={:running} />
            </div>
          </div>

          <div class="bg-gray-900 rounded-lg p-6 border border-white/5">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-gray-400 text-sm">Success Rate</p>
                <p class="text-2xl font-bold text-white">{@metrics.success_rate}%</p>
              </div>
              <.health_indicator status={success_status(@metrics.success_rate)} />
            </div>
          </div>
        </section>

        <!-- Charts Section -->
        <section class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <.chart_container
            id="operations-chart"
            type="line"
            title="Operations per Second"
            data={@chart_data.operations}
            labels={@chart_data.timestamps}
            height="h-80"
            realtime={true}
          />

          <.chart_container
            id="status-distribution"
            type="pie"
            title="Status Distribution"
            data={@chart_data.status_values}
            labels={@chart_data.status_labels}
            colors={["#10B981", "#F59E0B", "#EF4444", "#6B7280"]}
            height="h-80"
          />
        </section>

        <!-- Data Tables Section -->
        <section class="mb-8">
          <h2 class="text-lg font-semibold text-white mb-4">User Management</h2>
          <.advanced_table
            id="users-table"
            rows={@users}
            page={@users_page}
            per_page={@users_per_page}
            total_count={@users_total_count}
            sort_by={@users_sort_by}
            sort_order={@users_sort_order}
            searchable={true}
            exportable={true}
            selectable={true}
            loading={@users_loading}
          >
            <:col :let={user} label="Name" field="name" sortable>
              <div class="flex items-center space-x-3">
                <.agent_avatar name={user.name} status={user.status} size={:sm} />
                <span class="font-medium">{user.name}</span>
              </div>
            </:col>
            <:col :let={user} label="Email" field="email" sortable>
              <a href={"mailto:#{user.email}"} class="text-blue-400 hover:text-blue-300 transition-colors">
                {user.email}
              </a>
            </:col>
            <:col :let={user} label="Status" field="status" sortable>
              <.status_badge status={user.status} size={:sm} />
            </:col>
            <:col :let={user} label="Last Active" field="last_active" sortable>
              <time class="text-gray-400 text-sm">
                {relative_time(user.last_active)}
              </time>
            </:col>
            <:col :let={user} label="Progress" field="progress">
              <.progress_bar
                value={user.progress}
                show_percentage={true}
                animated={false}
                size={:sm}
                color={:blue}
                class="w-20"
              />
            </:col>
            <:action :let={user}>
              <button
                phx-click="edit_user"
                phx-value-id={user.id}
                class="px-2 py-1 text-xs bg-blue-600 hover:bg-blue-700 rounded text-white transition-colors"
              >
                Edit
              </button>
              <button
                phx-click="show_user_modal"
                phx-value-id={user.id}
                class="px-2 py-1 text-xs bg-gray-600 hover:bg-gray-700 rounded text-white transition-colors"
              >
                View
              </button>
            </:action>
          </.advanced_table>
        </section>

        <!-- Investigation Components -->
        <section class="mb-8">
          <h2 class="text-lg font-semibold text-white mb-4">Active Investigations</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <%= for investigation <- @investigations do %>
              <.investigation_card
                title={investigation.title}
                description={investigation.description}
                metadata={[
                  {"Started", relative_time(investigation.created_at)},
                  {"Priority", investigation.priority},
                  {"Sources", length(investigation.sources)}
                ]}
                actions={[
                  {"Open", nil},
                  {"Review", nil}
                ]}
                badge={%{status: investigation.status}}
              />
            <% end %>
          </div>
        </section>
      </main>

      <!-- User Modal -->
      <div
        :if={@show_user_modal}
        id="user-modal"
        phx-hook="Modal"
        data-modal
        class="fixed inset-0 z-50 hidden"
        aria-hidden="true"
      >
        <div data-modal-backdrop class="fixed inset-0 bg-gray-900/75"></div>
        <div class="fixed inset-0 overflow-y-auto">
          <div class="flex min-h-full items-center justify-center p-4">
            <div
              data-modal-content
              class="relative bg-gray-900 rounded-lg shadow-xl border border-white/10 max-w-md w-full"
            >
              <div class="p-6">
                <h3 data-modal-title class="text-lg font-semibold text-white mb-4">
                  User Details
                </h3>
                <%= if @selected_user do %>
                  <div class="space-y-4">
                    <div class="flex items-center space-x-4">
                      <.agent_avatar name={@selected_user.name} status={@selected_user.status} size={:lg} />
                      <div>
                        <p class="font-medium text-white">{@selected_user.name}</p>
                        <p class="text-sm text-gray-400">{@selected_user.email}</p>
                      </div>
                    </div>
                    <div>
                      <label class="block text-sm text-gray-400 mb-1">Status</label>
                      <.status_badge status={@selected_user.status} />
                    </div>
                    <div>
                      <label class="block text-sm text-gray-400 mb-1">Progress</label>
                      <.progress_bar
                        value={@selected_user.progress}
                        label="Task Completion"
                        color={:green}
                      />
                    </div>
                  </div>
                <% end %>
              </div>
              <div class="flex justify-end space-x-3 p-6 border-t border-white/10">
                <button
                  phx-click="hide_user_modal"
                  data-modal-close
                  class="px-4 py-2 text-sm bg-gray-700 hover:bg-gray-600 text-white rounded-lg transition-colors"
                >
                  Close
                </button>
                <button
                  phx-click="edit_user"
                  phx-value-id={@selected_user && @selected_user.id}
                  class="px-4 py-2 text-sm bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition-colors"
                >
                  Edit User
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> assign_dashboard_data()
      |> assign_chart_data()
      |> assign_table_data()
      |> assign_investigation_data()

    {:noreply, socket}
  end

  def handle_event("search", %{"query" => query}, socket) do
    filtered_users = Users.search(query)

    socket =
      socket
      |> assign(:users, filtered_users)
      |> assign(:users_total_count, length(filtered_users))

    {:noreply, socket}
  end

  def handle_event("sort_table", %{"field" => field}, socket) do
    {sort_by, sort_order} = determine_sort(socket.assigns, field)
    sorted_users = Users.sort(socket.assigns.users, sort_by, sort_order)

    socket =
      socket
      |> assign(:users, sorted_users)
      |> assign(:users_sort_by, sort_by)
      |> assign(:users_sort_order, sort_order)

    {:noreply, socket}
  end

  def handle_event("change_page", %{"page" => page_str}, socket) do
    page = String.to_integer(page_str)
    users = Users.paginate(page, socket.assigns.users_per_page)

    socket =
      socket
      |> assign(:users, users)
      |> assign(:users_page, page)

    {:noreply, socket}
  end

  def handle_event("show_user_modal", %{"id" => user_id}, socket) do
    user = Users.get_user(user_id)

    socket =
      socket
      |> assign(:show_user_modal, true)
      |> assign(:selected_user, user)
      |> push_event("show_modal", %{})

    {:noreply, socket}
  end

  def handle_event("hide_user_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_user_modal, false)
      |> assign(:selected_user, nil)
      |> push_event("hide_modal", %{})

    {:noreply, socket}
  end

  def handle_event("edit_user", %{"id" => _user_id}, socket) do
    # Implement user editing logic
    {:noreply, socket}
  end

  def handle_event("export", %{"format" => format}, socket) do
    # Implement export logic
    case format do
      "csv" -> Users.export_csv(socket.assigns.users)
      "json" -> Users.export_json(socket.assigns.users)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Update metrics and push chart data to client
    socket =
      socket
      |> assign_dashboard_data()
      |> assign_chart_data()

    # Push real-time chart updates
    socket =
      socket
      |> push_event("update_chart", %{
        id: "operations-chart",
        data: socket.assigns.chart_data.operations,
        labels: socket.assigns.chart_data.timestamps
      })

    {:noreply, socket}
  end

  def handle_info({:metrics_updated, metrics}, socket) do
    socket = assign(socket, :metrics, metrics)
    {:noreply, socket}
  end

  def handle_info({:users_updated, users}, socket) do
    socket =
      socket
      |> assign(:users, users)
      |> assign(:users_total_count, length(users))

    {:noreply, socket}
  end

  # Private helper functions

  defp assign_dashboard_data(socket) do
    metrics = Metrics.get_current()
    system_health = determine_system_health(metrics)

    socket
    |> assign(:metrics, metrics)
    |> assign(:system_health, system_health)
  end

  defp assign_chart_data(socket) do
    chart_data = Metrics.get_chart_data()

    socket
    |> assign(:chart_data, chart_data)
  end

  defp assign_table_data(socket) do
    users = Users.list_users()

    socket
    |> assign(:users, users)
    |> assign(:users_page, 1)
    |> assign(:users_per_page, 10)
    |> assign(:users_total_count, length(users))
    |> assign(:users_sort_by, nil)
    |> assign(:users_sort_order, "asc")
    |> assign(:users_loading, false)
    |> assign(:show_user_modal, false)
    |> assign(:selected_user, nil)
  end

  defp assign_investigation_data(socket) do
    investigations = Investigations.list_active()

    socket
    |> assign(:investigations, investigations)
  end

  defp determine_system_health(metrics) do
    cond do
      metrics.system_load > 90 -> :critical
      metrics.system_load > 75 -> :unhealthy
      metrics.system_load > 50 -> :degraded
      true -> :healthy
    end
  end

  defp success_status(rate) when rate >= 95, do: :healthy
  defp success_status(rate) when rate >= 80, do: :degraded
  defp success_status(rate) when rate >= 60, do: :unhealthy
  defp success_status(_rate), do: :critical

  defp determine_sort(assigns, field) do
    if assigns.users_sort_by == field && assigns.users_sort_order == "asc" do
      {field, "desc"}
    else
      {field, "asc"}
    end
  end

  defp relative_time(datetime) do
    # Simple relative time implementation
    diff = DateTime.utc_now() |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "just now"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end
end