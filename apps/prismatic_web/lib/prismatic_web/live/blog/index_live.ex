defmodule PrismaticWeb.Blog.IndexLive do
  @moduledoc """
  Blog index page listing all platform articles.

  Displays articles in a responsive grid with category filtering,
  tag display, and reading time estimates. Articles are loaded from
  the ETS-backed article registry.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles

  @impl true
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    articles = Articles.list_articles()
    categories = Articles.categories()

    {:ok,
     assign(socket,
       page_title: "Blog - Prismatic Platform",
       articles: articles,
       filtered_articles: articles,
       categories: categories,
       active_category: nil
     )}
  end

  @impl true
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    category = params["category"]

    filtered =
      if category do
        case safe_to_category_atom(category) do
          nil -> socket.assigns.articles
          cat_atom -> Articles.list_by_category(cat_atom)
        end
      else
        socket.assigns.articles
      end

    {:noreply,
     assign(socket,
       active_category: category,
       filtered_articles: filtered
     )}
  end

  # Memory Safety: Known blog category atoms - exhaustive whitelist
  @known_categories ~w(evolution engineering architecture intelligence security)a

  defp safe_to_category_atom(category) when is_binary(category) do
    category_map = Map.new(@known_categories, fn a -> {Atom.to_string(a), a} end)
    Map.get(category_map, category)
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    path =
      if category == "" do
        ~p"/blog"
      else
        ~p"/blog?category=#{category}"
      end

    {:noreply, push_patch(socket, to: path)}
  end

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <%!-- Header --%>
        <div class="text-center mb-12">
          <h1 class="text-4xl font-bold text-white mb-4">
            Platform Blog
          </h1>
          <p class="text-lg text-gray-400 max-w-2xl mx-auto">
            Deep dives into platform evolution, engineering standards, architectural decisions,
            and the intelligence systems that power Prismatic.
          </p>
        </div>

        <%!-- Category Filter --%>
        <div class="flex flex-wrap justify-center gap-3 mb-10">
          <button
            phx-click="filter_category"
            phx-value-category=""
            class={"px-4 py-2 rounded-lg text-sm font-medium transition-all #{if @active_category == nil, do: "bg-indigo-600 text-white", else: "bg-gray-800 text-gray-400 hover:bg-gray-700 hover:text-white"}"}
          >
            All ({Enum.count(@articles)})
          </button>
          <%= for {cat, count} <- @categories do %>
            <button
              phx-click="filter_category"
              phx-value-category={cat}
              class={"px-4 py-2 rounded-lg text-sm font-medium transition-all #{if @active_category == to_string(cat), do: "bg-indigo-600 text-white", else: "bg-gray-800 text-gray-400 hover:bg-gray-700 hover:text-white"}"}
            >
              {format_category(cat)} ({count})
            </button>
          <% end %>
        </div>

        <%!-- Articles Grid --%>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8">
          <%= for article <- @filtered_articles do %>
            <.link
              navigate={~p"/blog/#{article.slug}"}
              class="group block bg-gray-900 rounded-xl border border-gray-800 hover:border-indigo-500/50 transition-all duration-200 overflow-hidden"
            >
              <%!-- Category Badge --%>
              <div class="px-6 pt-6">
                <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{category_color(article.category)}"}>
                  {format_category(article.category)}
                </span>
              </div>

              <%!-- Content --%>
              <div class="px-6 py-4">
                <h2 class="text-xl font-semibold text-white group-hover:text-indigo-400 transition-colors mb-2">
                  {article.title}
                </h2>
                <p class="text-gray-400 text-sm line-clamp-3 mb-4">
                  {article.summary}
                </p>
              </div>

              <%!-- Footer --%>
              <div class="px-6 pb-6 flex items-center justify-between text-xs text-gray-500">
                <span>{Calendar.strftime(article.published_at, "%B %d, %Y")}</span>
                <span>{article.reading_time_min} min read</span>
              </div>

              <%!-- Tags --%>
              <div class="px-6 pb-6 flex flex-wrap gap-1.5">
                <%= for tag <- Enum.take(article.tags, 3) do %>
                  <span class="px-2 py-0.5 bg-gray-800 text-gray-400 rounded text-xs">
                    {tag}
                  </span>
                <% end %>
                <%= if Enum.count(article.tags) > 3 do %>
                  <span class="px-2 py-0.5 bg-gray-800 text-gray-500 rounded text-xs">
                    +{Enum.count(article.tags) - 3}
                  </span>
                <% end %>
              </div>
            </.link>
          <% end %>
        </div>

        <%!-- Empty State --%>
        <%= if @filtered_articles == [] do %>
          <div class="text-center py-16">
            <svg class="mx-auto h-12 w-12 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M19 20H5a2 2 0 01-2-2V6a2 2 0 012-2h10a2 2 0 012 2v1m2 13a2 2 0 01-2-2V7m2 13a2 2 0 002-2V9a2 2 0 00-2-2h-2m-4-3H9M7 16h6M7 8h6v4H7V8z"
              />
            </svg>
            <p class="mt-4 text-gray-400">No articles found in this category.</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp format_category(:evolution), do: "Evolution"
  defp format_category(:engineering), do: "Engineering"
  defp format_category(:architecture), do: "Architecture"
  defp format_category(:intelligence), do: "Intelligence"
  defp format_category(:security), do: "Security"
  defp format_category(cat), do: cat |> to_string() |> String.capitalize()

  defp category_color(:evolution), do: "bg-purple-500/20 text-purple-300"
  defp category_color(:engineering), do: "bg-blue-500/20 text-blue-300"
  defp category_color(:architecture), do: "bg-emerald-500/20 text-emerald-300"
  defp category_color(:intelligence), do: "bg-amber-500/20 text-amber-300"
  defp category_color(:security), do: "bg-red-500/20 text-red-300"
  defp category_color(_), do: "bg-gray-500/20 text-gray-300"
end
