defmodule PrismaticWeb.Blog.IndexLive do
  @moduledoc """
  Blog index with featured banner, search, category filters, tag cloud, and
  paginated article grid. Composed from `PrismaticWeb.BlogComponents`.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.BlogComponents

  @per_page 12

  # Memory safety: exhaustive whitelist for ?category=... URL params.
  @known_categories ~w(evolution engineering architecture intelligence security tutorial product deep-dive announcement)a

  @impl true
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    articles = Articles.list_articles()

    featured =
      case Articles.list_featured() do
        [first | _] -> first
        [] -> List.first(articles)
      end

    {:ok,
     assign(socket,
       page_title: "Blog - Prismatic Platform",
       articles: articles,
       featured: featured,
       categories: Articles.categories(),
       tag_cloud: Articles.tag_cloud(24),
       total: length(articles),
       active_category: nil,
       query: "",
       page: 0,
       per_page: @per_page,
       visible: paginate(articles, 0, @per_page),
       current_url: build_canonical_url("/blog"),
       social_meta: %{
         title: "Blog - Prismatic Platform | Intelligence & Security Insights",
         description:
           "Read latest articles on OSINT, security, AI orchestration, and threat intelligence. Expert analysis from the Prismatic team.",
         image: "/images/og-blog.png",
         type: "website"
       }
     )}
  end

  defp build_canonical_url(path) do
    base_url = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:url][:host] || "prismatic-prod.fly.dev"
    scheme = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:url][:scheme] || "https"
    "#{scheme}://#{base_url}#{path}"
  end

  @impl true
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    category = params["category"]
    query = params["q"] || ""
    page = parse_page(params["page"])

    filtered =
      socket.assigns.articles
      |> filter_by_category(category)
      |> filter_by_query(query)

    {:noreply,
     assign(socket,
       active_category: category,
       query: query,
       page: page,
       visible: paginate(filtered, page, socket.assigns.per_page),
       total: length(filtered)
     )}
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    params =
      %{}
      |> maybe_put("q", String.trim(q))
      |> maybe_put("category", socket.assigns.active_category)

    {:noreply, push_patch(socket, to: ~p"/blog?#{params}")}
  end

  def handle_event("filter_category", %{"category" => category}, socket) do
    params =
      %{}
      |> maybe_put("category", category)
      |> maybe_put("q", socket.assigns.query)

    {:noreply, push_patch(socket, to: ~p"/blog?#{params}")}
  end

  def handle_event("paginate", %{"page" => page_str}, socket) do
    params =
      %{}
      |> maybe_put("page", page_str)
      |> maybe_put("category", socket.assigns.active_category)
      |> maybe_put("q", socket.assigns.query)

    {:noreply, push_patch(socket, to: ~p"/blog?#{params}")}
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp filter_by_category(articles, nil), do: articles
  defp filter_by_category(articles, ""), do: articles

  defp filter_by_category(articles, cat_str) do
    case safe_category_atom(cat_str) do
      nil -> articles
      cat -> Enum.filter(articles, &(&1.category == cat))
    end
  end

  defp filter_by_query(articles, ""), do: articles
  defp filter_by_query(articles, nil), do: articles

  defp filter_by_query(articles, query) do
    q = String.downcase(query)

    Enum.filter(articles, fn a ->
      String.contains?(String.downcase(a.title), q) or
        String.contains?(String.downcase(a.summary), q) or
        Enum.any?(a.tags, &String.contains?(String.downcase(&1), q))
    end)
  end

  defp safe_category_atom(str) do
    normalized = String.replace(str, "-", "_")

    Enum.find(@known_categories, fn atom ->
      Atom.to_string(atom) == normalized or Atom.to_string(atom) == str
    end)
  end

  defp parse_page(nil), do: 0

  defp parse_page(str) when is_binary(str) do
    case Integer.parse(str) do
      {n, _} when n >= 0 -> n
      _ -> 0
    end
  end

  defp paginate(articles, page, per_page) do
    articles |> Enum.drop(page * per_page) |> Enum.take(per_page)
  end

  defp total_pages(total, per_page) when per_page > 0 do
    div(total + per_page - 1, per_page)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <%!-- Hero header --%>
        <div class="text-center mb-12">
          <p class="text-sm font-semibold text-indigo-400 uppercase tracking-widest mb-3">
            Prismatic Platform
          </p>
          <h1 class="text-4xl md:text-5xl font-bold text-white mb-4">
            Dispatches from the stack
          </h1>
          <p class="text-lg text-gray-400 max-w-2xl mx-auto">
            Deep dives into platform evolution, engineering standards, architectural decisions,
            and the intelligence systems that power Prismatic.
          </p>
        </div>

        <%!-- Search --%>
        <form
          phx-change="search"
          phx-submit="search"
          class="max-w-2xl mx-auto mb-10"
        >
          <div class="relative">
            <div class="absolute inset-y-0 left-0 flex items-center pl-4 pointer-events-none">
              <svg class="w-5 h-5 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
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
              name="q"
              value={@query}
              phx-debounce="250"
              placeholder="Search articles, tags, topics..."
              class="block w-full pl-11 pr-4 py-3 bg-gray-900 border border-gray-800 rounded-xl text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent"
            />
          </div>
        </form>

        <%!-- Featured banner (only when no filter active) --%>
        <BlogComponents.featured_banner
          :if={@featured && @query == "" && @active_category == nil && @page == 0}
          article={@featured}
        />

        <%!-- Category filters --%>
        <div class="flex flex-wrap justify-center gap-2 mb-10">
          <button
            phx-click="filter_category"
            phx-value-category=""
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium transition-all",
              if(@active_category == nil,
                do: "bg-indigo-600 text-white",
                else: "bg-gray-800 text-gray-400 hover:bg-gray-700 hover:text-white"
              )
            ]}
          >
            All ({length(@articles)})
          </button>
          <button
            :for={{cat, count} <- @categories}
            phx-click="filter_category"
            phx-value-category={cat}
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium transition-all",
              if(@active_category == to_string(cat),
                do: "bg-indigo-600 text-white",
                else: "bg-gray-800 text-gray-400 hover:bg-gray-700 hover:text-white"
              )
            ]}
          >
            {BlogComponents.format_category(cat)} ({count})
          </button>
        </div>

        <%!-- Active filter indicator --%>
        <div
          :if={@query != "" || @active_category != nil}
          class="flex items-center justify-center gap-2 mb-6 text-sm text-gray-400"
        >
          <span>
            Showing <span class="text-white font-semibold">{@total}</span> result<span :if={@total != 1}>s</span>
            <span :if={@active_category}> in <span class="text-indigo-400">{@active_category}</span></span>
            <span :if={@query != ""}> matching "<span class="text-indigo-400">{@query}</span>"</span>
          </span>
          <.link patch={~p"/blog"} class="text-gray-500 hover:text-white underline underline-offset-2">
            clear
          </.link>
        </div>

        <%!-- Results grid --%>
        <div :if={@visible != []} class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mb-12">
          <BlogComponents.article_card :for={a <- @visible} article={a} />
        </div>

        <%!-- Pagination --%>
        <.pagination :if={@total > @per_page} page={@page} total={@total} per_page={@per_page} />

        <%!-- Empty state --%>
        <div :if={@visible == []} class="text-center py-16">
          <svg class="mx-auto h-12 w-12 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9.172 16.172a4 4 0 015.656 0M9 10h.01M15 10h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
          <p class="mt-4 text-gray-400">No articles match your search.</p>
          <.link patch={~p"/blog"} class="mt-4 inline-block text-sm text-indigo-400 hover:text-indigo-300">
            Browse all articles →
          </.link>
        </div>

        <%!-- Tag cloud --%>
        <div class="mt-20 pt-10 border-t border-gray-800">
          <h2 class="text-sm font-semibold text-gray-500 uppercase tracking-wider mb-4 text-center">
            Explore by tag
          </h2>
          <div class="flex justify-center">
            <BlogComponents.tag_cloud tags={@tag_cloud} />
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr :page, :integer, required: true
  attr :total, :integer, required: true
  attr :per_page, :integer, required: true

  defp pagination(assigns) do
    assigns = assign(assigns, :total_pages, total_pages(assigns.total, assigns.per_page))

    ~H"""
    <nav
      class="flex items-center justify-center gap-2 mb-12"
      aria-label="Pagination"
    >
      <button
        phx-click="paginate"
        phx-value-page={@page - 1}
        disabled={@page == 0}
        class="px-3 py-2 rounded-lg bg-gray-800 text-gray-300 hover:bg-gray-700 hover:text-white disabled:opacity-40 disabled:cursor-not-allowed text-sm"
      >
        ← Prev
      </button>

      <span class="text-sm text-gray-500 px-3">
        Page <span class="text-white font-semibold">{@page + 1}</span> of {@total_pages}
      </span>

      <button
        phx-click="paginate"
        phx-value-page={@page + 1}
        disabled={@page + 1 >= @total_pages}
        class="px-3 py-2 rounded-lg bg-gray-800 text-gray-300 hover:bg-gray-700 hover:text-white disabled:opacity-40 disabled:cursor-not-allowed text-sm"
      >
        Next →
      </button>
    </nav>
    """
  end
end
