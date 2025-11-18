defmodule PrismaticWeb.Admin.ModalitiesLive do
  @moduledoc """
  LiveView admin interface for managing modalities.

  Features:
  - List view with pagination and search
  - Dimension filtering
  - CRUD operations (view, create, edit, delete)
  - Real-time statistics
  - Flowbite UI components
  - PubSub real-time updates
  """
  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Social.Modality
  alias Prismatic.Social.Search

  @items_per_page 20

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "modalities:updates")
    end

    {:ok,
     socket
     |> assign(:page_title, "Modalities Administration")
     |> assign(:search_query, "")
     |> assign(:selected_dimension, nil)
     |> assign(:current_page, 1)
     |> assign(:sort_by, :name)
     |> assign(:sort_order, :asc)
     |> assign(:items_per_page, @items_per_page)
     |> load_modalities()
     |> load_stats()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    page = String.to_integer(params["page"] || "1")
    query = params["q"] || ""
    dimension = params["dimension"]

    {:noreply,
     socket
     |> assign(:current_page, page)
     |> assign(:search_query, query)
     |> assign(:selected_dimension, dimension)
     |> load_modalities()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:current_page, 1)
     |> push_patch(to: ~p"/admin/modalities?q=#{query}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_dimension", %{"dimension" => dimension}, socket) do
    dimension = if dimension == "", do: nil, else: dimension

    {:noreply,
     socket
     |> assign(:selected_dimension, dimension)
     |> assign(:current_page, 1)
     |> push_patch(to: build_path(socket.assigns, dimension: dimension))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("sort", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)
    current_sort = socket.assigns.sort_by

    new_order =
      if current_sort == field_atom do
        if socket.assigns.sort_order == :asc, do: :desc, else: :asc
      else
        :asc
      end

    {:noreply,
     socket
     |> assign(:sort_by, field_atom)
     |> assign(:sort_order, new_order)
     |> load_modalities()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_modality", %{"id" => id}, socket) do
    modality = Repo.get!(Modality, id)

    case Repo.delete(modality) do
      {:ok, _modality} ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "modalities:updates",
          {:modality_deleted, modality.id}
        )

        {:noreply,
         socket
         |> put_flash(:info, "Modality deleted successfully")
         |> load_modalities()
         |> load_stats()}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to delete modality")}
    end
  end

  @impl true
  def handle_info({:modality_created, _modality_id}, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "A new modality was created")
     |> load_modalities()
     |> load_stats()}
  end

  @impl true
  def handle_info({:modality_updated, _modality_id}, socket) do
    {:noreply, load_modalities(socket)}
  end

  @impl true
  def handle_info({:modality_deleted, _modality_id}, socket) do
    {:noreply,
     socket
     |> load_modalities()
     |> load_stats()}
  end

  # Private functions

  defp load_modalities(socket) do
    %{
      search_query: query,
      selected_dimension: dimension,
      current_page: page,
      sort_by: sort_by,
      sort_order: sort_order
    } = socket.assigns

    offset = (page - 1) * @items_per_page

    {modalities, total_count} =
      if query == "" do
        # Direct database query for listing
        query =
          Modality
          |> filter_by_dimension(dimension)
          |> order_by(^build_order_by(sort_by, sort_order))
          |> limit(^@items_per_page)
          |> offset(^offset)

        count_query = filter_by_dimension(Modality, dimension)

        {Repo.all(query), Repo.aggregate(count_query, :count, :id)}
        # Use Search module for text search
      else
        {:ok, results} =
          Search.search_modalities(query,
            dimension: dimension,
            limit: @items_per_page,
            offset: offset,
            sort_by: sort_by,
            order: sort_order
          )

        # Get total count for pagination
        count_query =
          Modality
          |> filter_by_dimension(dimension)
          |> search_filter(query)

        {results, Repo.aggregate(count_query, :count, :id)}
      end

    total_pages = ceil(total_count / @items_per_page)

    socket
    |> assign(:modalities, modalities)
    |> assign(:total_count, total_count)
    |> assign(:total_pages, total_pages)
  end

  defp load_stats(socket) do
    {:ok, stats} = Search.modality_stats()
    assign(socket, :stats, stats)
  end

  defp filter_by_dimension(query, nil), do: query

  defp filter_by_dimension(query, dimension) do
    where(query, [m], m.dimension == ^dimension)
  end

  defp search_filter(query, ""), do: query

  defp search_filter(query, search_term) do
    pattern = "%#{search_term}%"

    where(
      query,
      [m],
      ilike(m.name, ^pattern) or
        ilike(m.dimension, ^pattern) or
        ilike(m.description, ^pattern)
    )
  end

  defp build_order_by(:name, order), do: [{order, dynamic([m], m.name)}]
  defp build_order_by(:dimension, order), do: [{order, dynamic([m], m.dimension)}, {:asc, dynamic([m], m.name)}]
  defp build_order_by(:version, order), do: [{order, dynamic([m], m.version)}]
  defp build_order_by(_, _), do: [asc: dynamic([m], m.name)]

  defp build_path(assigns, opts) do
    query = assigns.search_query
    dimension = Keyword.get(opts, :dimension, assigns.selected_dimension)
    page = Keyword.get(opts, :page, assigns.current_page)

    params =
      []
      |> maybe_add_param("q", query)
      |> maybe_add_param("dimension", dimension)
      |> maybe_add_param("page", if(page > 1, do: page))

    if params == [] do
      ~p"/admin/modalities"
    else
      query_string = URI.encode_query(params)
      ~p"/admin/modalities?#{query_string}"
    end
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, _key, ""), do: params
  defp maybe_add_param(params, key, value), do: [{key, value} | params]

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Modalities Administration</h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Manage operational modalities for social agent personas
        </p>
      </div>
      
    <!-- Stats Cards -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-indigo-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Total Modalities</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@stats.total}</p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-teal-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 7v10c0 2.21 3.582 4 8 4s8-1.79 8-4V7M4 7c0 2.21 3.582 4 8 4s8-1.79 8-4M4 7c0-2.21 3.582-4 8-4s8 1.79 8 4"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Dimensions</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                {map_size(@stats.by_dimension)}
              </p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-orange-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M3 4a1 1 0 011-1h16a1 1 0 011 1v2.586a1 1 0 01-.293.707l-6.414 6.414a1 1 0 00-.293.707V17l-4 4v-6.586a1 1 0 00-.293-.707L3.293 7.293A1 1 0 013 6.586V4z"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Filtered</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@total_count}</p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-pink-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Page</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                {@current_page} / {@total_pages}
              </p>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Search and Filter Bar -->
      <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow p-4">
        <div class="flex flex-col md:flex-row gap-4">
          <!-- Search Input -->
          <div class="flex-1">
            <form phx-submit="search">
              <label for="search" class="sr-only">Search modalities</label>
              <div class="relative">
                <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                  <svg
                    class="w-5 h-5 text-gray-500 dark:text-gray-400"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                </div>
                <input
                  type="search"
                  id="search"
                  name="query"
                  value={@search_query}
                  placeholder="Search modalities by name, dimension, or description..."
                  class="block w-full p-3 pl-10 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                  phx-debounce="300"
                />
              </div>
            </form>
          </div>
          
    <!-- Dimension Filter -->
          <div class="w-full md:w-64">
            <label for="dimension-filter" class="sr-only">Filter by dimension</label>
            <select
              id="dimension-filter"
              phx-change="filter_dimension"
              name="dimension"
              class="block w-full p-3 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="">All Dimensions</option>
              <%= for {dimension, count} <- Enum.sort(@stats.by_dimension) do %>
                <option value={dimension} selected={@selected_dimension == dimension}>
                  {String.capitalize(dimension)} ({count})
                </option>
              <% end %>
            </select>
          </div>
        </div>
      </div>
      
    <!-- Modalities Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th
                  scope="col"
                  class="px-6 py-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  phx-click="sort"
                  phx-value-field="name"
                >
                  <div class="flex items-center">
                    Name
                    <%= if @sort_by == :name do %>
                      <svg
                        class={"ml-1 w-3 h-3 #{if @sort_order == :asc, do: "rotate-180"}"}
                        fill="currentColor"
                        viewBox="0 0 20 20"
                      >
                        <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z" />
                      </svg>
                    <% end %>
                  </div>
                </th>
                <th
                  scope="col"
                  class="px-6 py-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  phx-click="sort"
                  phx-value-field="dimension"
                >
                  <div class="flex items-center">
                    Dimension
                    <%= if @sort_by == :dimension do %>
                      <svg
                        class={"ml-1 w-3 h-3 #{if @sort_order == :asc, do: "rotate-180"}"}
                        fill="currentColor"
                        viewBox="0 0 20 20"
                      >
                        <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z" />
                      </svg>
                    <% end %>
                  </div>
                </th>
                <th scope="col" class="px-6 py-3">Sub-Dimension</th>
                <th scope="col" class="px-6 py-3">Description</th>
                <th
                  scope="col"
                  class="px-6 py-3 cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                  phx-click="sort"
                  phx-value-field="version"
                >
                  <div class="flex items-center">
                    Version
                    <%= if @sort_by == :version do %>
                      <svg
                        class={"ml-1 w-3 h-3 #{if @sort_order == :asc, do: "rotate-180"}"}
                        fill="currentColor"
                        viewBox="0 0 20 20"
                      >
                        <path d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z" />
                      </svg>
                    <% end %>
                  </div>
                </th>
                <th scope="col" class="px-6 py-3">Actions</th>
              </tr>
            </thead>
            <tbody>
              <%= for modality <- @modalities do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <th
                    scope="row"
                    class="px-6 py-4 font-medium text-gray-900 whitespace-nowrap dark:text-white"
                  >
                    {modality.name}
                  </th>
                  <td class="px-6 py-4">
                    <span class="bg-indigo-100 text-indigo-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-indigo-900 dark:text-indigo-300">
                      {String.capitalize(modality.dimension)}
                    </span>
                  </td>
                  <td class="px-6 py-4">
                    <%= if modality.sub_dimension do %>
                      <span class="bg-gray-100 text-gray-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-gray-700 dark:text-gray-300">
                        {String.capitalize(modality.sub_dimension)}
                      </span>
                    <% else %>
                      <span class="text-gray-400 dark:text-gray-500">—</span>
                    <% end %>
                  </td>
                  <td class="px-6 py-4 max-w-md truncate" title={modality.description}>
                    {modality.description}
                  </td>
                  <td class="px-6 py-4">
                    <span class="text-gray-500 dark:text-gray-400">v{modality.version}</span>
                  </td>
                  <td class="px-6 py-4">
                    <button
                      phx-click="delete_modality"
                      phx-value-id={modality.id}
                      data-confirm="Are you sure you want to delete this modality?"
                      class="font-medium text-red-600 dark:text-red-500 hover:underline"
                    >
                      Delete
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
        
    <!-- Pagination -->
        <%= if @total_pages > 1 do %>
          <div class="flex items-center justify-between px-6 py-4 bg-gray-50 dark:bg-gray-700">
            <div class="text-sm text-gray-700 dark:text-gray-400">
              Showing <span class="font-medium">{(@current_page - 1) * @items_per_page + 1}</span>
              to <span class="font-medium">{min(@current_page * @items_per_page, @total_count)}</span>
              of <span class="font-medium">{@total_count}</span>
              modalities
            </div>

            <nav aria-label="Page navigation">
              <ul class="inline-flex items-center -space-x-px">
                <%= if @current_page > 1 do %>
                  <li>
                    <.link
                      patch={build_path(assigns, page: @current_page - 1)}
                      class="block px-3 py-2 ml-0 leading-tight text-gray-500 bg-white border border-gray-300 rounded-l-lg hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700"
                    >
                      Previous
                    </.link>
                  </li>
                <% end %>

                <%= for page <- pagination_range(@current_page, @total_pages) do %>
                  <li>
                    <.link
                      patch={build_path(assigns, page: page)}
                      class={"block px-3 py-2 leading-tight border #{if page == @current_page, do: "text-blue-600 bg-blue-50 border-blue-300 dark:bg-gray-700 dark:text-white", else: "text-gray-500 bg-white border-gray-300 hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700"}"}
                    >
                      {page}
                    </.link>
                  </li>
                <% end %>

                <%= if @current_page < @total_pages do %>
                  <li>
                    <.link
                      patch={build_path(assigns, page: @current_page + 1)}
                      class="block px-3 py-2 leading-tight text-gray-500 bg-white border border-gray-300 rounded-r-lg hover:bg-gray-100 hover:text-gray-700 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700"
                    >
                      Next
                    </.link>
                  </li>
                <% end %>
              </ul>
            </nav>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp pagination_range(_current, total) when total <= 7 do
    1..total
  end

  defp pagination_range(current, _total) when current <= 4 do
    1..5
  end

  defp pagination_range(current, total) when current >= total - 3 do
    (total - 4)..total
  end

  defp pagination_range(current, _total) do
    (current - 2)..(current + 2)
  end
end
