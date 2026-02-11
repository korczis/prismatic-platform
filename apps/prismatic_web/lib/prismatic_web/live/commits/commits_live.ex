defmodule PrismaticWeb.Commits.CommitsLive do
  @moduledoc """
  Git Commits list view with pagination and search.

  Route: /commits
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Live.Commits.GitLog

  @per_page 50

  @impl true
  def mount(_params, _session, socket) do
    {:ok, commits, total} = GitLog.list_commits(page: 1, per_page: @per_page)

    socket =
      socket
      |> assign(:page_title, "Git Commits")
      |> assign(:commits, commits)
      |> assign(:total, total)
      |> assign(:page, 1)
      |> assign(:per_page, @per_page)
      |> assign(:search, "")
      |> assign(:total_pages, ceil_div(total, @per_page))

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    page = parse_page(params["page"])
    search = params["search"] || ""

    {:ok, commits, total} =
      GitLog.list_commits(page: page, per_page: @per_page, search: nillify(search))

    socket =
      socket
      |> assign(:commits, commits)
      |> assign(:total, total)
      |> assign(:page, page)
      |> assign(:search, search)
      |> assign(:total_pages, ceil_div(total, @per_page))

    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"search" => term}, socket) do
    {:noreply,
     push_patch(socket,
       to: build_path(1, term)
     )}
  end

  @impl true
  def handle_event("clear_search", _params, socket) do
    {:noreply, push_patch(socket, to: build_path(1, ""))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <span class="inline-flex items-center text-sm font-medium text-gray-700 dark:text-gray-300">
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.5"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M17.25 6.75 22.5 12l-5.25 5.25m-10.5 0L1.5 12l5.25-5.25m7.5-3-4.5 16.5"
                />
              </svg>
              Commits
            </span>
          </li>
        </ol>
      </nav>
      
    <!-- Header -->
      <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between mb-6 gap-4">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Git Commits
          </h1>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            {@total} commits in repository history
          </p>
        </div>
        
    <!-- Search -->
        <form phx-submit="search" class="flex items-center gap-2">
          <div class="relative">
            <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
              <svg
                class="w-4 h-4 text-gray-500 dark:text-gray-400"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.5"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="m21 21-5.197-5.197m0 0A7.5 7.5 0 1 0 5.196 5.196a7.5 7.5 0 0 0 10.607 10.607Z"
                />
              </svg>
            </div>
            <input
              type="text"
              name="search"
              value={@search}
              placeholder="Search commit messages..."
              class="block w-64 pl-10 pr-3 py-2 text-sm text-gray-900 border border-gray-300 rounded-lg bg-white focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
            />
          </div>
          <button
            type="submit"
            class="px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            Search
          </button>
          <button
            :if={@search != ""}
            type="button"
            phx-click="clear_search"
            class="px-3 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
          >
            Clear
          </button>
        </form>
      </div>
      
    <!-- Search active indicator -->
      <div :if={@search != ""} class="mb-4 flex items-center gap-2 text-sm text-gray-600 dark:text-gray-400">
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="1.5">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            d="M12 3c2.755 0 5.455.232 8.083.678.533.09.917.556.917 1.096v1.044a2.25 2.25 0 0 1-.659 1.591l-5.432 5.432a2.25 2.25 0 0 0-.659 1.591v2.927a2.25 2.25 0 0 1-1.244 2.013L9.75 21v-6.568a2.25 2.25 0 0 0-.659-1.591L3.659 7.409A2.25 2.25 0 0 1 3 5.818V4.774c0-.54.384-1.006.917-1.096A48.32 48.32 0 0 1 12 3Z"
          />
        </svg>
        Filtering by: "<span class="font-medium text-gray-900 dark:text-white">{@search}</span>"
        ({@total} results)
      </div>
      
    <!-- Commits Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="overflow-x-auto">
          <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
            <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
              <tr>
                <th scope="col" class="px-4 py-3 w-28">SHA</th>
                <th scope="col" class="px-4 py-3">Message</th>
                <th scope="col" class="px-4 py-3 w-40">Author</th>
                <th scope="col" class="px-4 py-3 w-36 text-right">Date</th>
              </tr>
            </thead>
            <tbody>
              <tr
                :for={commit <- @commits}
                class="border-b dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors"
              >
                <td class="px-4 py-3">
                  <.link
                    navigate={~p"/commits/#{commit.sha}"}
                    class="font-mono text-xs text-blue-600 dark:text-blue-400 hover:underline"
                  >
                    {commit.short_sha}
                  </.link>
                </td>
                <td class="px-4 py-3 text-gray-900 dark:text-white truncate max-w-md">
                  {commit.subject}
                </td>
                <td class="px-4 py-3 text-gray-600 dark:text-gray-400 truncate">
                  {commit.author}
                </td>
                <td class="px-4 py-3 text-right text-gray-500 dark:text-gray-400 whitespace-nowrap text-xs">
                  {commit.date_relative}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
        
    <!-- Empty state -->
        <div :if={@commits == []} class="p-12 text-center">
          <svg
            class="mx-auto h-12 w-12 text-gray-400"
            fill="none"
            viewBox="0 0 24 24"
            stroke-width="1.5"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              d="M17.25 6.75 22.5 12l-5.25 5.25m-10.5 0L1.5 12l5.25-5.25m7.5-3-4.5 16.5"
            />
          </svg>
          <h3 class="mt-2 text-sm font-semibold text-gray-900 dark:text-white">No commits found</h3>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            No commits match the current search criteria.
          </p>
        </div>
        
    <!-- Pagination -->
        <div
          :if={@total_pages > 1}
          class="flex items-center justify-between px-4 py-3 bg-gray-50 dark:bg-gray-700/50 border-t dark:border-gray-700"
        >
          <div class="text-sm text-gray-700 dark:text-gray-300">
            Page <span class="font-medium">{@page}</span> of <span class="font-medium">{@total_pages}</span>
          </div>
          <div class="flex items-center gap-2">
            <.link
              :if={@page > 1}
              patch={build_path(@page - 1, @search)}
              class="px-3 py-1.5 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
            >
              Previous
            </.link>
            <span
              :if={@page <= 1}
              class="px-3 py-1.5 text-sm font-medium text-gray-400 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-800 dark:text-gray-600 dark:border-gray-700 cursor-not-allowed"
            >
              Previous
            </span>

            <.link
              :if={@page < @total_pages}
              patch={build_path(@page + 1, @search)}
              class="px-3 py-1.5 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
            >
              Next
            </.link>
            <span
              :if={@page >= @total_pages}
              class="px-3 py-1.5 text-sm font-medium text-gray-400 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-800 dark:text-gray-600 dark:border-gray-700 cursor-not-allowed"
            >
              Next
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp build_path(page, search) when search in [nil, ""] do
    if page == 1, do: ~p"/commits", else: ~p"/commits?page=#{page}"
  end

  defp build_path(page, search) do
    if page == 1 do
      ~p"/commits?search=#{search}"
    else
      ~p"/commits?page=#{page}&search=#{search}"
    end
  end

  defp parse_page(nil), do: 1

  defp parse_page(str) when is_binary(str) do
    case Integer.parse(str) do
      {n, _} when n > 0 -> n
      _ -> 1
    end
  end

  defp nillify(""), do: nil
  defp nillify(str), do: str

  defp ceil_div(_n, 0), do: 1
  defp ceil_div(n, _d) when n <= 0, do: 1
  defp ceil_div(n, d), do: div(n + d - 1, d)
end
