defmodule PrismaticWeb.Admin.TraitsLive do
  @moduledoc """
  LiveView admin interface for managing traits.

  Features:
  - List view with pagination and search
  - Category filtering
  - CRUD operations (view, create, edit, delete)
  - Real-time statistics
  - Flowbite UI components
  - PubSub real-time updates
  """
  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Social.Search
  alias Prismatic.Social.Trait

  @items_per_page 20

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "traits:updates")
    end

    {:ok,
     socket
     |> assign(:page_title, "Traits Administration")
     |> assign(:search_query, "")
     |> assign(:selected_category, nil)
     |> assign(:current_page, 1)
     |> assign(:sort_by, :name)
     |> assign(:sort_order, :asc)
     |> assign(:items_per_page, @items_per_page)
     |> load_traits()
     |> load_stats()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    page = String.to_integer(params["page"] || "1")
    query = params["q"] || ""
    category = params["category"]

    {:noreply,
     socket
     |> assign(:current_page, page)
     |> assign(:search_query, query)
     |> assign(:selected_category, category)
     |> load_traits()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:current_page, 1)
     |> push_patch(to: ~p"/admin/traits?q=#{query}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    category = if category == "", do: nil, else: category

    {:noreply,
     socket
     |> assign(:selected_category, category)
     |> assign(:current_page, 1)
     |> push_patch(to: build_path(socket.assigns, category: category))}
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
     |> load_traits()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("delete_trait", %{"id" => id}, socket) do
    trait = Repo.get!(Trait, id)

    case Repo.delete(trait) do
      {:ok, _trait} ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "traits:updates",
          {:trait_deleted, trait.id}
        )

        {:noreply,
         socket
         |> put_flash(:info, "Trait deleted successfully")
         |> load_traits()
         |> load_stats()}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to delete trait")}
    end
  end

  @impl true
  def handle_info({:trait_created, _trait_id}, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "A new trait was created")
     |> load_traits()
     |> load_stats()}
  end

  @impl true
  def handle_info({:trait_updated, _trait_id}, socket) do
    {:noreply, load_traits(socket)}
  end

  @impl true
  def handle_info({:trait_deleted, _trait_id}, socket) do
    {:noreply,
     socket
     |> load_traits()
     |> load_stats()}
  end

  # Private functions

  defp load_traits(socket) do
    %{
      search_query: query,
      selected_category: category,
      current_page: page,
      sort_by: sort_by,
      sort_order: sort_order
    } = socket.assigns

    offset = (page - 1) * @items_per_page

    {traits, total_count} =
      if query == "" do
        # Direct database query for listing
        query =
          Trait
          |> filter_by_category(category)
          |> order_by(^build_order_by(sort_by, sort_order))
          |> limit(^@items_per_page)
          |> offset(^offset)

        count_query = filter_by_category(Trait, category)

        {Repo.all(query), Repo.aggregate(count_query, :count, :id)}
        # Use Search module for text search
      else
        {:ok, results} =
          Search.search_traits(query,
            category: category,
            limit: @items_per_page,
            offset: offset,
            sort_by: sort_by,
            order: sort_order
          )

        # Get total count for pagination
        count_query =
          Trait
          |> filter_by_category(category)
          |> search_filter(query)

        {results, Repo.aggregate(count_query, :count, :id)}
      end

    total_pages = ceil(total_count / @items_per_page)

    socket
    |> assign(:traits, traits)
    |> assign(:total_count, total_count)
    |> assign(:total_pages, total_pages)
  end

  defp load_stats(socket) do
    {:ok, stats} = Search.trait_stats()
    assign(socket, :stats, stats)
  end

  defp filter_by_category(query, nil), do: query

  defp filter_by_category(query, category) do
    where(query, [t], t.category == ^category)
  end

  defp search_filter(query, ""), do: query

  defp search_filter(query, search_term) do
    pattern = "%#{search_term}%"

    where(
      query,
      [t],
      ilike(t.name, ^pattern) or
        ilike(t.category, ^pattern) or
        ilike(t.description, ^pattern)
    )
  end

  defp build_order_by(:name, order), do: [{order, dynamic([t], t.name)}]
  defp build_order_by(:category, order), do: [{order, dynamic([t], t.category)}, {:asc, dynamic([t], t.name)}]
  defp build_order_by(:version, order), do: [{order, dynamic([t], t.version)}]
  defp build_order_by(_, _), do: [asc: dynamic([t], t.name)]

  defp build_path(assigns, opts) do
    query = assigns.search_query
    category = Keyword.get(opts, :category, assigns.selected_category)
    page = Keyword.get(opts, :page, assigns.current_page)

    params =
      []
      |> maybe_add_param("q", query)
      |> maybe_add_param("category", category)
      |> maybe_add_param("page", if(page > 1, do: page))

    if params == [] do
      ~p"/admin/traits"
    else
      query_string = URI.encode_query(params)
      ~p"/admin/traits?#{query_string}"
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
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Traits Administration</h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Manage personality traits for social agent personas
        </p>
      </div>
      
    <!-- Stats Cards -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-blue-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M7 7h.01M7 3h5c.512 0 1.024.195 1.414.586l7 7a2 2 0 010 2.828l-7 7a2 2 0 01-2.828 0l-7-7A1.994 1.994 0 013 12V7a4 4 0 014-4z"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Total Traits</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@stats.total}</p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-green-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
                />
              </svg>
            </div>
            <div class="ml-4">
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Categories</p>
              <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                {map_size(@stats.by_category)}
              </p>
            </div>
          </div>
        </div>

        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 bg-purple-500 rounded-md p-3">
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
            <div class="flex-shrink-0 bg-yellow-500 rounded-md p-3">
              <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M7 21a4 4 0 01-4-4V5a2 2 0 012-2h4a2 2 0 012 2v12a4 4 0 01-4 4zm0 0h12a2 2 0 002-2v-4a2 2 0 00-2-2h-2.343M11 7.343l1.657-1.657a2 2 0 012.828 0l2.829 2.829a2 2 0 010 2.828l-8.486 8.485M7 17h.01"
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
              <label for="search" class="sr-only">Search traits</label>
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
                  placeholder="Search traits by name, category, or description..."
                  class="block w-full p-3 pl-10 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                  phx-debounce="300"
                />
              </div>
            </form>
          </div>
          
    <!-- Category Filter -->
          <div class="w-full md:w-64">
            <label for="category-filter" class="sr-only">Filter by category</label>
            <select
              id="category-filter"
              phx-change="filter_category"
              name="category"
              class="block w-full p-3 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="">All Categories</option>
              <%= for {category, count} <- Enum.sort(@stats.by_category) do %>
                <option value={category} selected={@selected_category == category}>
                  {String.capitalize(category)} ({count})
                </option>
              <% end %>
            </select>
          </div>
        </div>
      </div>
      
    <!-- Traits Table -->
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
                  phx-value-field="category"
                >
                  <div class="flex items-center">
                    Category
                    <%= if @sort_by == :category do %>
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
              <%= for trait <- @traits do %>
                <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                  <th
                    scope="row"
                    class="px-6 py-4 font-medium text-gray-900 whitespace-nowrap dark:text-white"
                  >
                    {trait.name}
                  </th>
                  <td class="px-6 py-4">
                    <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300">
                      {String.capitalize(trait.category)}
                    </span>
                  </td>
                  <td class="px-6 py-4 max-w-md truncate" title={trait.description}>
                    {trait.description}
                  </td>
                  <td class="px-6 py-4">
                    <span class="text-gray-500 dark:text-gray-400">v{trait.version}</span>
                  </td>
                  <td class="px-6 py-4">
                    <button
                      phx-click="delete_trait"
                      phx-value-id={trait.id}
                      data-confirm="Are you sure you want to delete this trait?"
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
              traits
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
