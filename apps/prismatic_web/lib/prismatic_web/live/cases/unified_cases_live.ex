# TACH:INTEGRATION_OK - Unified view aggregating DD + OSINT cases
defmodule PrismaticWeb.Cases.UnifiedCasesLive do
  @moduledoc """
  Unified Cases view merging DD cases, OSINT cases, and Investigations
  into a single searchable list with source filters.

  Route: /hub/cases

  Features:
  - Aggregates cases from DD (file-based) and OSINT/Investigations (Ecto)
  - Source filter: All / DD / OSINT
  - Status filter, search, sorting
  - Links to original detail pages per source
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    # PERF: dead-render ships skeleton instantly; real data loads on WS-connected mount.
    # See docs/performance/LIVEVIEW_MOUNT_PATTERN.md. Issue #1713.
    socket =
      socket
      |> assign(:page_title, "All Cases")
      |> assign(:source_filter, :all)
      |> assign(:status_filter, "")
      |> assign(:search, "")
      |> assign(:sort_field, :updated_at)
      |> assign(:sort_dir, :desc)
      |> assign_skeleton()

    socket =
      if connected?(socket) do
        load_unified_cases(socket)
      else
        socket
      end

    {:ok, socket}
  end

  defp assign_skeleton(socket) do
    socket
    |> assign(:all_cases, [])
    |> assign(:filtered_cases, [])
  end

  @impl true
  def handle_event("filter_source", %{"source" => source}, socket) do
    source_atom =
      case source do
        "dd" -> :dd
        "osint" -> :osint
        _ -> :all
      end

    socket =
      socket
      |> assign(:source_filter, source_atom)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:status_filter, status)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search, query)
      |> apply_filters()

    {:noreply, socket}
  end

  @impl true
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <div class="max-w-7xl mx-auto">
        <%!-- Header --%>
        <div class="flex items-center justify-between mb-6">
          <div>
            <h1 class="text-2xl font-bold text-white">All Cases</h1>
            <p class="text-sm text-gray-400 mt-1">
              {length(@filtered_cases)} cases across DD and OSINT
            </p>
          </div>
          <.link
            navigate={~p"/hub/dd/investigate"}
            class="px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-medium transition-colors"
          >
            New Investigation
          </.link>
        </div>

        <%!-- Filters --%>
        <div class="flex flex-wrap items-center gap-3 mb-6">
          <%!-- Source filter --%>
          <div
            class="flex rounded-lg bg-gray-800 border border-gray-700 p-0.5"
            role="group"
            aria-label="Filter cases by source"
          >
            <%= for {label, value} <- [{"All", "all"}, {"DD", "dd"}, {"OSINT", "osint"}] do %>
              <button
                phx-click="filter_source"
                phx-value-source={value}
                aria-label={"Show #{label} cases"}
                aria-pressed={to_string(@source_filter) == value}
                class={[
                  "px-3 py-1.5 text-sm font-medium rounded-md transition-colors",
                  "focus:outline-none focus:ring-2 focus:ring-indigo-500",
                  if(to_string(@source_filter) == value,
                    do: "bg-indigo-600 text-white",
                    else: "text-gray-400 hover:text-white"
                  )
                ]}
              >
                {label}
              </button>
            <% end %>
          </div>

          <%!-- Status filter --%>
          <label for="cases-status-filter" class="sr-only">Filter cases by status</label>
          <select
            id="cases-status-filter"
            phx-change="filter_status"
            name="status"
            class="bg-gray-800 border border-gray-700 text-gray-300 text-sm rounded-lg px-3 py-2 focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Statuses</option>
            <option value="active" selected={@status_filter == "active"}>Active</option>
            <option value="draft" selected={@status_filter == "draft"}>Draft</option>
            <option value="closed" selected={@status_filter == "closed"}>Closed</option>
          </select>

          <%!-- Search --%>
          <form phx-change="search" class="flex-1 max-w-xs">
            <label for="cases-search" class="sr-only">Search cases</label>
            <input
              id="cases-search"
              type="text"
              name="query"
              value={@search}
              placeholder="Search cases..."
              phx-debounce="300"
              class="w-full bg-gray-800 border border-gray-700 text-gray-300 text-sm rounded-lg px-3 py-2 focus:ring-indigo-500 focus:border-indigo-500"
            />
          </form>
        </div>

        <%!-- Cases table --%>
        <div class="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
          <table class="w-full text-sm text-left">
            <thead class="text-xs text-gray-400 uppercase bg-gray-800/50">
              <tr>
                <th scope="col" class="px-4 py-3">Title</th>
                <th scope="col" class="px-4 py-3">Source</th>
                <th scope="col" class="px-4 py-3">Status</th>
                <th scope="col" class="px-4 py-3">Subject</th>
                <th scope="col" class="px-4 py-3">Updated</th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-800">
              <%= if @filtered_cases == [] do %>
                <tr>
                  <td colspan="5" class="px-4 py-12 text-center">
                    <svg
                      class="mx-auto h-10 w-10 text-gray-600"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                      aria-hidden="true"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="1.5"
                        d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                      />
                    </svg>
                    <p class="mt-3 text-sm font-medium text-gray-300">
                      {empty_state_title(@source_filter, @status_filter, @search)}
                    </p>
                    <%= if empty_workspace?(@source_filter, @status_filter, @search) do %>
                      <p class="mt-1 text-xs text-gray-500">
                        Start a new investigation to create your first case.
                      </p>
                      <.link
                        navigate={~p"/hub/dd/investigate"}
                        class="mt-4 inline-flex items-center gap-1.5 px-3 py-1.5 bg-indigo-600 hover:bg-indigo-700 text-white rounded-lg text-sm font-medium transition-colors focus:outline-none focus:ring-2 focus:ring-indigo-500"
                      >
                        New Investigation
                      </.link>
                    <% else %>
                      <p class="mt-1 text-xs text-gray-500">
                        Try adjusting or clearing your filters.
                      </p>
                    <% end %>
                  </td>
                </tr>
              <% end %>
              <%= for c <- @filtered_cases do %>
                <tr class="hover:bg-gray-800/50 transition-colors">
                  <td class="px-4 py-3">
                    <.link navigate={c.detail_url} class="text-white hover:text-indigo-400 font-medium transition-colors">
                      {c.title}
                    </.link>
                  </td>
                  <td class="px-4 py-3">
                    <span class={[
                      "px-2 py-0.5 text-xs rounded-full font-medium",
                      case c.source do
                        :dd -> "bg-blue-500/10 text-blue-400 border border-blue-500/20"
                        :osint -> "bg-green-500/10 text-green-400 border border-green-500/20"
                        _ -> "bg-gray-500/10 text-gray-400 border border-gray-500/20"
                      end
                    ]}>
                      {source_label(c.source)}
                    </span>
                  </td>
                  <td class="px-4 py-3">
                    <span class={[
                      "px-2 py-0.5 text-xs rounded-full",
                      status_class(c.status)
                    ]}>
                      {c.status}
                    </span>
                  </td>
                  <td class="px-4 py-3 text-gray-400 text-xs max-w-[200px] truncate">
                    {c.subject}
                  </td>
                  <td class="px-4 py-3 text-gray-500 text-xs">
                    {format_date(c.updated_at)}
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Data Loading
  # ---------------------------------------------------------------------------

  defp load_unified_cases(socket) do
    dd_cases = load_dd_cases()
    osint_cases = load_osint_cases()

    all_cases = Enum.sort_by(dd_cases ++ osint_cases, & &1.updated_at, {:desc, DateTime})

    socket
    |> assign(:all_cases, all_cases)
    |> assign(:filtered_cases, all_cases)
  end

  defp load_dd_cases do
    case PrismaticWeb.DD.CaseStore.list_cases() do
      {:ok, cases} ->
        Enum.map(cases, fn c ->
          %{
            id: c.id,
            source: :dd,
            title: Map.get(c, :name, c.id),
            status: normalize_status(Map.get(c, :status, "draft")),
            subject: Map.get(c, :subject, ""),
            subject_type: Map.get(c, :subject_type, ""),
            tags: Map.get(c, :tags, []),
            updated_at: parse_datetime(Map.get(c, :updated_at)),
            detail_url: "/hub/dd/cases/#{c.id}"
          }
        end)

      _error ->
        []
    end
  rescue
    _e -> []
  end

  defp load_osint_cases do
    case PrismaticWeb.Contexts.Investigations.list_investigations() do
      cases when is_list(cases) ->
        Enum.map(cases, fn c ->
          %{
            id: Map.get(c, :id, ""),
            source: :osint,
            title: Map.get(c, :title, Map.get(c, :identifier, "")),
            status: normalize_status(Map.get(c, :status, "initialized")),
            subject: Map.get(c, :identifier, ""),
            subject_type: Map.get(c, :identifier_type, ""),
            tags: Map.get(c, :tags, []),
            updated_at: Map.get(c, :updated_at, DateTime.utc_now()),
            detail_url: "/hub/investigations/cases/#{Map.get(c, :id, "")}"
          }
        end)

      _ ->
        []
    end
  rescue
    _e -> []
  end

  # ---------------------------------------------------------------------------
  # Filtering
  # ---------------------------------------------------------------------------

  defp apply_filters(socket) do
    %{
      all_cases: all_cases,
      source_filter: source_filter,
      status_filter: status_filter,
      search: search
    } = socket.assigns

    filtered =
      all_cases
      |> filter_by_source(source_filter)
      |> filter_by_status(status_filter)
      |> filter_by_search(search)

    assign(socket, :filtered_cases, filtered)
  end

  defp filter_by_source(cases, :all), do: cases
  defp filter_by_source(cases, source), do: Enum.filter(cases, &(&1.source == source))

  defp filter_by_status(cases, ""), do: cases
  defp filter_by_status(cases, status), do: Enum.filter(cases, &(&1.status == status))

  defp filter_by_search(cases, ""), do: cases

  defp filter_by_search(cases, query) do
    q = String.downcase(query)

    Enum.filter(cases, fn c ->
      String.contains?(String.downcase(c.title), q) ||
        String.contains?(String.downcase(c.subject), q)
    end)
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp normalize_status(status) when is_binary(status) do
    case status do
      s when s in ["active", "running"] -> "active"
      s when s in ["draft", "initialized"] -> "draft"
      s when s in ["closed", "completed", "archived", "review"] -> "closed"
      s when s in ["failed"] -> "failed"
      other -> other
    end
  end

  defp normalize_status(status) when is_atom(status), do: normalize_status(to_string(status))
  defp normalize_status(_), do: "unknown"

  defp source_label(:dd), do: "DD"
  defp source_label(:osint), do: "OSINT"
  defp source_label(_), do: "Other"

  # True only when no filters are active, i.e. the workspace itself is empty
  # rather than the current view being over-filtered. Drives both the empty-state
  # title and whether the "first case" CTA is shown.
  defp empty_workspace?(:all, "", ""), do: true
  defp empty_workspace?(_source, _status, _search), do: false

  defp empty_state_title(source, status, search) do
    if empty_workspace?(source, status, search) do
      "No cases yet"
    else
      "No cases match your filters"
    end
  end

  defp status_class("active"), do: "bg-green-500/10 text-green-400"
  defp status_class("draft"), do: "bg-yellow-500/10 text-yellow-400"
  defp status_class("closed"), do: "bg-gray-500/10 text-gray-400"
  defp status_class("failed"), do: "bg-red-500/10 text-red-400"
  defp status_class(_), do: "bg-gray-500/10 text-gray-400"

  defp format_date(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  defp format_date(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  defp format_date(s) when is_binary(s), do: s
  defp format_date(_), do: "--"

  defp parse_datetime(%DateTime{} = dt), do: dt
  defp parse_datetime(%NaiveDateTime{} = dt), do: DateTime.from_naive!(dt, "Etc/UTC")

  defp parse_datetime(s) when is_binary(s) do
    case DateTime.from_iso8601(s) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end

  defp parse_datetime(_), do: DateTime.utc_now()
end
