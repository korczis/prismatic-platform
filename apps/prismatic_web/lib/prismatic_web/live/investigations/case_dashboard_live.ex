defmodule PrismaticWeb.InvestigationCaseDashboardLive do
  @moduledoc """
  Investigation Case Dashboard - Multi-tenant case management overview

  Status: PRODUCTION READY - Wave 2 CHARLIE Squad Implementation
  Router: /investigations/cases
  Priority: high
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to case events for real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cases")
    end

    socket =
      socket
      |> assign(:page_title, "Investigation Cases")
      |> assign(:loading, true)
      |> assign(:cases, [])
      |> assign(:total_cases, 0)
      |> assign(:active_cases, 0)
      |> assign(:completed_cases, 0)
      |> assign(:filter_status, :all)
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    filter_status = params |> Map.get("status", "all") |> String.to_existing_atom()

    socket =
      socket
      |> assign(:filter_status, filter_status)
      |> load_cases()

    {:noreply, socket}
  rescue
    ArgumentError ->
      {:noreply, socket |> assign(:filter_status, :all) |> load_cases()}
  end

  @impl true
  def handle_info({:case_updated, case_data}, socket) do
    Logger.info("Case updated: #{case_data.id}")
    {:noreply, load_cases(socket)}
  end

  def handle_info({:phase_started, data}, socket) do
    Logger.info("Phase started for run #{data.run_id}: #{data.phase}")
    {:noreply, load_cases(socket)}
  end

  def handle_info({:phase_completed, data}, socket) do
    Logger.info("Phase completed for run #{data.run_id}: #{data.phase}")
    {:noreply, load_cases(socket)}
  end

  def handle_info({:phase_failed, data}, socket) do
    Logger.error("Phase failed for run #{data.run_id}: #{data.phase}")
    {:noreply, load_cases(socket)}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_by_status", %{"status" => status}, socket) do
    {:noreply, push_patch(socket, to: ~p"/investigations/cases?status=#{status}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_case", _params, socket) do
    # Redirect to case creation page (future implementation)
    {:noreply, put_flash(socket, :info, "Case creation coming soon")}
  end

  # Private Functions

  defp load_cases(socket) do
    filter_status = socket.assigns.filter_status

    # Build filter options
    filter_opts =
      case filter_status do
        :all -> []
        :active -> [status: :active]
        :completed -> [status: :completed]
        :pending -> [status: :pending]
        :failed -> [status: :failed]
        _ -> []
      end

    # Load cases with runs preloaded
    cases =
      case Investigations.list_cases(filter_opts) do
        cases when is_list(cases) ->
          Enum.map(cases, fn case_record ->
            runs = Investigations.list_runs_for_case(case_record.id)
            Map.put(case_record, :runs, runs)
          end)

        _ ->
          []
      end

    # Calculate statistics
    total_cases = length(cases)
    active_cases = Enum.count(cases, &(&1.status == :active))
    completed_cases = Enum.count(cases, &(&1.status == :completed))

    socket
    |> assign(:loading, false)
    |> assign(:cases, cases)
    |> assign(:total_cases, total_cases)
    |> assign(:active_cases, active_cases)
    |> assign(:completed_cases, completed_cases)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950">
      <!-- Header -->
      <div class="mb-6 flex justify-between items-center">
        <div>
          <h1 class="text-3xl font-bold text-white">
            {@page_title}
          </h1>
          <p class="mt-2 text-sm text-gray-400">
            Multi-tenant investigation case management with real-time orchestration
          </p>
        </div>
        <button
          phx-click="create_case"
          class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <svg
            class="-ml-1 mr-2 h-5 w-5"
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 4v16m8-8H4"
            />
          </svg>
          New Case
        </button>
      </div>
      <!-- Statistics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-6">
        <div class="bg-blue-50 bg-blue-500/10/20 rounded-lg p-6">
          <div class="text-sm font-medium text-blue-400">
            Total Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-blue-900 text-blue-300">
            {@total_cases}
          </div>
        </div>

        <div class="bg-green-50 bg-green-500/10/20 rounded-lg p-6">
          <div class="text-sm font-medium text-green-400">
            Active Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-green-900 text-green-300">
            {@active_cases}
          </div>
        </div>

        <div class="bg-white/[0.03] rounded-lg p-6">
          <div class="text-sm font-medium text-gray-400">
            Completed Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-white">
            {@completed_cases}
          </div>
        </div>
      </div>
      <!-- Filter Tabs -->
      <div class="mb-6">
        <div class="border-b border-white/5">
          <nav class="-mb-px flex space-x-8">
            <button
              phx-click="filter_by_status"
              phx-value-status="all"
              class={[
                "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                if(@filter_status == :all,
                  do: "border-blue-500 text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300"
                )
              ]}
            >
              All Cases
            </button>
            <button
              phx-click="filter_by_status"
              phx-value-status="active"
              class={[
                "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                if(@filter_status == :active,
                  do: "border-blue-500 text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300"
                )
              ]}
            >
              Active
            </button>
            <button
              phx-click="filter_by_status"
              phx-value-status="completed"
              class={[
                "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                if(@filter_status == :completed,
                  do: "border-blue-500 text-blue-400",
                  else:
                    "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300"
                )
              ]}
            >
              Completed
            </button>
          </nav>
        </div>
      </div>
      <!-- Loading State -->
      <%= if @loading do %>
        <div class="flex items-center justify-center p-12">
          <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <span class="ml-3 text-gray-400">Loading cases...</span>
        </div>
      <% else %>
        <!-- Cases Table -->
        <%= if Enum.empty?(@cases) do %>
          <div class="rounded-lg border-2 border-dashed border-white/10 p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-white">
              No cases found
            </h3>
            <p class="mt-1 text-sm text-gray-400">
              Get started by creating a new investigation case.
            </p>
            <div class="mt-6">
              <button
                phx-click="create_case"
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 4v16m8-8H4"
                  />
                </svg>
                New Case
              </button>
            </div>
          </div>
        <% else %>
          <div class="bg-white/[0.03] shadow overflow-hidden rounded-lg">
            <table class="min-w-full divide-y divide-white/5">
              <thead class="bg-gray-950">
                <tr>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Identifier
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Type
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Status
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Priority
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Runs
                  </th>
                  <th
                    scope="col"
                    class="px-6 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider"
                  >
                    Created
                  </th>
                  <th scope="col" class="relative px-6 py-3">
                    <span class="sr-only">Actions</span>
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white/[0.03] divide-y divide-white/5">
                <%= for case_record <- @cases do %>
                  <tr class="hover:bg-white/5">
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm font-medium text-white">
                        {case_record.identifier}
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 bg-blue-500/10 text-blue-300">
                        {case_record.identifier_type}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={[
                        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case case_record.status do
                          :active ->
                            "bg-green-100 text-green-800 bg-green-500/10 text-green-300"

                          :completed ->
                            "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"

                          :pending ->
                            "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

                          :failed ->
                            "bg-red-100 text-red-800 bg-red-500/10 text-red-300"

                          _ ->
                            "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"
                        end
                      ]}>
                        {case_record.status}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={[
                        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case case_record.priority do
                          :urgent ->
                            "bg-red-100 text-red-800 bg-red-500/10 text-red-300"

                          :high ->
                            "bg-orange-100 text-orange-800 bg-orange-500/10 text-orange-300"

                          :normal ->
                            "bg-blue-100 text-blue-800 bg-blue-500/10 text-blue-300"

                          :low ->
                            "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"

                          _ ->
                            "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"
                        end
                      ]}>
                        {case_record.priority}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-400">
                      {length(case_record.runs || [])} runs
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-400">
                      {Calendar.strftime(case_record.inserted_at, "%Y-%m-%d %H:%M")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                      <.link
                        navigate={~p"/investigations/cases/#{case_record.id}"}
                        class="text-blue-600 hover:text-blue-900 text-blue-400 hover:text-blue-300"
                      >
                        View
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
end
