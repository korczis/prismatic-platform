defmodule PrismaticWeb.OsintCasesLive do
  @moduledoc """
  Investigation Cases Dashboard - List and manage all OSINT investigation cases.

  Provides:
  - List view of all investigation cases with filtering
  - Real-time updates via PubSub
  - Create new case via modal
  - Navigate to case detail pages
  - Pagination and sorting
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Investigations
  alias PrismaticWeb.Components.OsintInvestigationForm

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to case updates for real-time synchronization
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "cases")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_runs")
    end

    socket =
      socket
      |> assign(:page_title, "Investigation Cases")
      |> assign(:filter, %{status: nil, priority: nil, identifier_type: nil})
      |> assign(:sort_by, :inserted_at)
      |> assign(:sort_order, :desc)
      |> assign(:page, 1)
      |> assign(:page_size, 25)
      |> assign(:show_modal, false)
      |> load_cases()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    assign(socket, :page_title, "Investigation Cases")
  end

  @impl true
  def handle_event("filter", %{"filter" => filter_params}, socket) do
    filter = %{
      status: parse_filter_value(filter_params["status"]),
      priority: parse_filter_value(filter_params["priority"]),
      identifier_type: parse_filter_value(filter_params["identifier_type"])
    }

    socket =
      socket
      |> assign(:filter, filter)
      |> assign(:page, 1)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("sort", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)

    # Toggle sort order if same field, otherwise default to desc
    sort_order =
      if socket.assigns.sort_by == field_atom do
        if socket.assigns.sort_order == :desc, do: :asc, else: :desc
      else
        :desc
      end

    socket =
      socket
      |> assign(:sort_by, field_atom)
      |> assign(:sort_order, sort_order)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("paginate", %{"page" => page}, socket) do
    page_num = String.to_integer(page)

    socket =
      socket
      |> assign(:page, page_num)
      |> load_cases()

    {:noreply, socket}
  end

  def handle_event("open_modal", _params, socket) do
    {:noreply, assign(socket, :show_modal, true)}
  end

  def handle_event("close_modal", _params, socket) do
    {:noreply, assign(socket, :show_modal, false)}
  end

  def handle_event("delete_case", %{"id" => id}, socket) do
    case Investigations.get_case!(id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Case not found")}

      case_record ->
        # Check if case has running investigations
        runs = Investigations.list_runs_for_case(id)
        running_runs = Enum.filter(runs, &(&1.status in [:pending, :running, :initializing]))

        if Enum.empty?(running_runs) do
          case Prismatic.Repo.delete(case_record) do
            {:ok, _} ->
              socket =
                socket
                |> load_cases()
                |> put_flash(:info, "Case deleted successfully")

              {:noreply, socket}

            {:error, _changeset} ->
              {:noreply, put_flash(socket, :error, "Failed to delete case")}
          end
        else
          {:noreply,
           put_flash(
             socket,
             :error,
             "Cannot delete case with running investigations. Cancel or wait for completion first."
           )}
        end
    end
  end

  @impl true
  def handle_info({:create_case, case_params}, socket) do
    # Parse tags if provided
    parsed_params =
      if case_params["tags"] && is_binary(case_params["tags"]) do
        tags =
          case_params["tags"]
          |> String.split(",")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))

        Map.put(case_params, "tags", tags)
      else
        case_params
      end

    case Investigations.create_case(parsed_params) do
      {:ok, _case} ->
        socket =
          socket
          |> assign(:show_modal, false)
          |> load_cases()
          |> put_flash(:info, "Investigation case created successfully")

        {:noreply, socket}

      {:error, changeset} ->
        errors = Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
        error_message = "Failed to create case: #{inspect(errors)}"

        {:noreply, put_flash(socket, :error, error_message)}
    end
  end

  def handle_info({:case_created, _case}, socket) do
    {:noreply, load_cases(socket)}
  end

  def handle_info({:case_updated, _case}, socket) do
    {:noreply, load_cases(socket)}
  end

  def handle_info({:run_completed, _run_id}, socket) do
    # Reload cases to update run counts
    {:noreply, load_cases(socket)}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Private Functions

  defp load_cases(socket) do
    opts = build_query_opts(socket)

    case Investigations.list_cases(opts) do
      cases when is_list(cases) ->
        assign(socket, :cases, cases)

      {:ok, cases} ->
        assign(socket, :cases, cases)

      {:error, _reason} ->
        socket
        |> assign(:cases, [])
        |> put_flash(:error, "Failed to load cases")
    end
  end

  defp build_query_opts(socket) do
    %{
      filter: socket.assigns.filter,
      sort_by: socket.assigns.sort_by,
      sort_order: socket.assigns.sort_order,
      limit: socket.assigns.page_size,
      offset: (socket.assigns.page - 1) * socket.assigns.page_size
    }
  end

  defp parse_filter_value(""), do: nil
  defp parse_filter_value(nil), do: nil
  defp parse_filter_value(value), do: String.to_existing_atom(value)

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Investigation Cases</h1>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Manage and monitor all OSINT investigation cases
          </p>
        </div>
        <button
          phx-click="open_modal"
          class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
        >
          <span class="flex items-center">
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 4v16m8-8H4"
              />
            </svg>
            New Investigation
          </span>
        </button>
      </div>
      
    <!-- Filters -->
      <div class="mb-6 grid grid-cols-1 md:grid-cols-3 gap-4">
        <div>
          <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Status
          </label>
          <select
            phx-change="filter"
            name="filter[status]"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
          >
            <option value="">All Statuses</option>
            <option value="initialized">Initialized</option>
            <option value="running">Running</option>
            <option value="completed">Completed</option>
            <option value="failed">Failed</option>
          </select>
        </div>
        <div>
          <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Priority
          </label>
          <select
            phx-change="filter"
            name="filter[priority]"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
          >
            <option value="">All Priorities</option>
            <option value="low">Low</option>
            <option value="normal">Normal</option>
            <option value="high">High</option>
            <option value="critical">Critical</option>
          </select>
        </div>
        <div>
          <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Type
          </label>
          <select
            phx-change="filter"
            name="filter[identifier_type]"
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
          >
            <option value="">All Types</option>
            <option value="email">Email</option>
            <option value="url">URL</option>
            <option value="ico">IČO</option>
            <option value="person">Person</option>
            <option value="organization">Organization</option>
          </select>
        </div>
      </div>
      
    <!-- Cases Table -->
      <div class="relative overflow-x-auto shadow-md sm:rounded-lg">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th
                scope="col"
                class="px-6 py-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                phx-click="sort"
                phx-value-field="identifier"
              >
                Identifier
              </th>
              <th scope="col" class="px-6 py-3">Type</th>
              <th scope="col" class="px-6 py-3">Status</th>
              <th scope="col" class="px-6 py-3">Priority</th>
              <th
                scope="col"
                class="px-6 py-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                phx-click="sort"
                phx-value-field="inserted_at"
              >
                Created
              </th>
              <th scope="col" class="px-6 py-3 text-right">Actions</th>
            </tr>
          </thead>
          <tbody>
            <%= if Enum.empty?(@cases) do %>
              <tr>
                <td colspan="6" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                  No cases found. Create your first investigation case!
                </td>
              </tr>
            <% else %>
              <%= for case <- @cases do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                    <.link navigate={~p"/osint/cases/#{case.id}"} class="hover:underline">
                      {case.identifier}
                    </.link>
                  </td>
                  <td class="px-6 py-4">
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                      {case.identifier_type}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    {render_status_badge(case.status)}
                  </td>
                  <td class="px-6 py-4">
                    {render_priority_badge(case.priority)}
                  </td>
                  <td class="px-6 py-4 text-gray-900 dark:text-white">
                    {Calendar.strftime(case.inserted_at, "%Y-%m-%d %H:%M")}
                  </td>
                  <td class="px-6 py-4 text-right">
                    <.link
                      navigate={~p"/osint/cases/#{case.id}"}
                      class="font-medium text-blue-600 dark:text-blue-500 hover:underline mr-3"
                    >
                      View
                    </.link>
                    <button
                      phx-click="delete_case"
                      phx-value-id={case.id}
                      data-confirm="Are you sure you want to delete this case?"
                      class="font-medium text-red-600 dark:text-red-500 hover:underline"
                    >
                      Delete
                    </button>
                  </td>
                </tr>
              <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
      
    <!-- Modal for Creating New Case -->
      <%= if @show_modal do %>
        <div class="fixed inset-0 z-50 overflow-y-auto" aria-labelledby="modal-title" role="dialog" aria-modal="true">
          <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 transition-opacity bg-gray-500 bg-opacity-75" phx-click="close_modal"></div>
            <div class="inline-block overflow-hidden text-left align-bottom transition-all transform bg-white rounded-lg shadow-xl sm:my-8 sm:align-middle sm:max-w-lg sm:w-full dark:bg-gray-800">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                  Create New Investigation Case
                </h3>
              </div>
              <div class="px-6 py-4">
                <.live_component
                  module={OsintInvestigationForm}
                  id="investigation-form"
                />
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_status_badge(:initialized) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
      Initialized
    </span>
    """
  end

  defp render_status_badge(:running) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300">
      Running
    </span>
    """
  end

  defp render_status_badge(:completed) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300">
      Completed
    </span>
    """
  end

  defp render_status_badge(:failed) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300">
      Failed
    </span>
    """
  end

  defp render_priority_badge(:low) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
      Low
    </span>
    """
  end

  defp render_priority_badge(:normal) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
      Normal
    </span>
    """
  end

  defp render_priority_badge(:high) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300">
      High
    </span>
    """
  end

  defp render_priority_badge(:critical) do
    assigns = %{}

    ~H"""
    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300">
      Critical
    </span>
    """
  end
end
