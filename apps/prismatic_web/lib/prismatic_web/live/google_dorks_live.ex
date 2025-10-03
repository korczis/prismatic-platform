defmodule PrismaticWeb.GoogleDorksLive do
  @moduledoc """
  LiveView for browsing and searching Google Dorks.

  Features:
  - Grid/table view of all Google Dorks
  - Real-time search and filtering
  - Category and difficulty filters
  - Tag-based filtering
  - Pagination
  - Click to navigate to individual dork page
  """

  use PrismaticWeb, :live_view
  alias Prismatic.OSINT.{GoogleDorks, GoogleDork}

  @impl true
  def mount(_params, _session, socket) do
    categories = GoogleDorks.list_categories()
    tags = GoogleDorks.list_tags()

    socket =
      socket
      |> assign(:page_title, "Google Dorks")
      |> assign(:categories, categories)
      |> assign(:all_tags, tags)
      |> assign(:search_query, "")
      |> assign(:selected_category, nil)
      |> assign(:selected_difficulty, nil)
      |> assign(:selected_tag, nil)
      |> assign(:current_page, 1)
      |> assign(:per_page, 20)
      |> assign(:view_mode, "grid")
      |> assign(:sort_field, :name)
      |> assign(:sort_direction, :asc)
      |> assign(:selected_ids, MapSet.new())
      |> assign(:all_selected, false)
      |> assign(:selected_count, 0)
      |> load_dorks()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    page = String.to_integer(params["page"] || "1")

    socket =
      socket
      |> assign(:current_page, page)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"search" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_search", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:selected_category, nil)
      |> assign(:selected_difficulty, nil)
      |> assign(:selected_tag, nil)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_category", %{"category" => category}, socket) do
    category = if category == "", do: nil, else: category

    socket =
      socket
      |> assign(:selected_category, category)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_difficulty", %{"difficulty" => difficulty}, socket) do
    difficulty = if difficulty == "", do: nil, else: difficulty

    socket =
      socket
      |> assign(:selected_difficulty, difficulty)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_tag", %{"tag" => tag}, socket) do
    tag = if tag == "", do: nil, else: tag

    socket =
      socket
      |> assign(:selected_tag, tag)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  @impl true
  def handle_event("change_page_size", %{"page_size" => page_size}, socket) do
    per_page = String.to_integer(page_size)

    socket =
      socket
      |> assign(:per_page, per_page)
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("sort", %{"field" => field, "direction" => direction}, socket) do
    socket =
      socket
      |> assign(:sort_field, String.to_existing_atom(field))
      |> assign(:sort_direction, String.to_existing_atom(direction))
      |> assign(:current_page, 1)
      |> load_dorks()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_select_all", _params, socket) do
    visible_ids = Enum.map(socket.assigns.dorks, & &1.id)

    socket =
      if socket.assigns.all_selected do
        assign(socket, selected_ids: MapSet.new(), all_selected: false)
      else
        assign(socket, selected_ids: MapSet.new(visible_ids), all_selected: true)
      end

    {:noreply, update_selection_count(socket)}
  end

  @impl true
  def handle_event("toggle_select", %{"id" => id}, socket) do
    selected_ids =
      if MapSet.member?(socket.assigns.selected_ids, id) do
        MapSet.delete(socket.assigns.selected_ids, id)
      else
        MapSet.put(socket.assigns.selected_ids, id)
      end

    socket =
      socket
      |> assign(:selected_ids, selected_ids)
      |> assign(:all_selected, MapSet.size(selected_ids) == length(socket.assigns.dorks))
      |> update_selection_count()

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_selection", _params, socket) do
    socket =
      socket
      |> assign(:selected_ids, MapSet.new())
      |> assign(:all_selected, false)
      |> update_selection_count()

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_selected", %{"format" => format}, socket) do
    selected_dorks =
      Enum.filter(socket.assigns.dorks, fn d ->
        MapSet.member?(socket.assigns.selected_ids, d.id)
      end)

    content =
      case format do
        "json" -> Jason.encode!(selected_dorks, pretty: true)
        "csv" -> generate_csv(selected_dorks)
        _ -> ""
      end

    filename = "google_dorks_#{DateTime.utc_now() |> DateTime.to_unix()}.#{format}"

    socket =
      socket
      |> push_event("download", %{
        content: content,
        filename: filename,
        mime_type: mime_type_for(format)
      })
      |> put_flash(:info, "Exported #{length(selected_dorks)} dorks")

    {:noreply, socket}
  end

  defp load_dorks(socket) do
    filters =
      [
        page: socket.assigns.current_page,
        per_page: socket.assigns.per_page,
        sort_field: socket.assigns.sort_field,
        sort_direction: socket.assigns.sort_direction
      ]
      |> maybe_add_filter(:search, socket.assigns.search_query)
      |> maybe_add_filter(:category, socket.assigns.selected_category)
      |> maybe_add_filter(:difficulty, socket.assigns.selected_difficulty)
      |> maybe_add_filter(:tag, socket.assigns.selected_tag)

    {dorks, pagination} = GoogleDorks.list_google_dorks(filters)

    socket
    |> assign(:dorks, dorks)
    |> assign(:pagination, pagination)
  end

  defp update_selection_count(socket) do
    assign(socket, :selected_count, MapSet.size(socket.assigns.selected_ids))
  end

  defp generate_csv(dorks) do
    headers = ["Name", "Category", "Difficulty", "Query Template", "Tags", "Popularity"]
    rows = Enum.map(dorks, fn d ->
      [
        d.name,
        d.category || "",
        d.difficulty || "",
        d.query_template,
        Enum.join(d.tags, ";"),
        d.popularity_score || 0
      ]
    end)

    [headers | rows]
    |> CSV.encode()
    |> Enum.to_list()
    |> IO.iodata_to_binary()
  end

  defp mime_type_for("json"), do: "application/json"
  defp mime_type_for("csv"), do: "text/csv"
  defp mime_type_for(_), do: "text/plain"

  defp maybe_add_filter(filters, _key, nil), do: filters
  defp maybe_add_filter(filters, _key, ""), do: filters
  defp maybe_add_filter(filters, key, value), do: Keyword.put(filters, key, value)

  defp difficulty_badge_class("beginner"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp difficulty_badge_class("intermediate"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp difficulty_badge_class("advanced"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp difficulty_badge_class("expert"),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp difficulty_badge_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp popularity_badge_class(score) when score >= 80,
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp popularity_badge_class(score) when score >= 50,
    do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp popularity_badge_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp sort_icon(socket, field) do
    if socket.assigns.sort_field == field do
      case socket.assigns.sort_direction do
        :asc ->
          ~s(<svg class="w-3 h-3 ms-1.5" fill="currentColor" viewBox="0 0 20 20"><path d="M10 3a1 1 0 01.707.293l3 3a1 1 0 01-1.414 1.414L10 5.414 7.707 7.707a1 1 0 01-1.414-1.414l3-3A1 1 0 0110 3z"/></svg>)

        :desc ->
          ~s(<svg class="w-3 h-3 ms-1.5" fill="currentColor" viewBox="0 0 20 20"><path d="M10 17a1 1 0 01-.707-.293l-3-3a1 1 0 011.414-1.414L10 14.586l2.293-2.293a1 1 0 011.414 1.414l-3 3A1 1 0 0110 17z"/></svg>)
      end
    else
      ~s(<svg class="w-3 h-3 ms-1.5 opacity-50" fill="currentColor" viewBox="0 0 20 20"><path d="M5 12a1 1 0 102 0V6.414l1.293 1.293a1 1 0 001.414-1.414l-3-3a1 1 0 00-1.414 0l-3 3a1 1 0 001.414 1.414L5 6.414V12zm10-4a1 1 0 10-2 0v5.586l-1.293-1.293a1 1 0 00-1.414 1.414l3 3a1 1 0 001.414 0l3-3a1 1 0 00-1.414-1.414L15 13.586V8z"/></svg>)
    end
  end

  defp next_sort_direction(socket, field) do
    if socket.assigns.sort_field == field do
      if socket.assigns.sort_direction == :asc, do: :desc, else: :asc
    else
      :asc
    end
  end
end
