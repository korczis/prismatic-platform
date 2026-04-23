defmodule PrismaticWeb.Blog.CategoryLive do
  @moduledoc """
  Blog category page — lists all articles in `:category`, with featured first.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.BlogComponents

  @known ~w(evolution engineering architecture intelligence security tutorial product deep_dive announcement)a

  @impl true
  def mount(%{"category" => category_str}, _session, socket) do
    case safe_category(category_str) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Unknown category")
         |> push_navigate(to: ~p"/blog")}

      category ->
        articles =
          category
          |> Articles.list_by_category()
          |> Enum.sort_by(& &1.published_at, {:desc, Date})

        featured = Enum.find(articles, & &1.featured)

        {:ok,
         assign(socket,
           page_title: "#{BlogComponents.format_category(category)} - Blog - Prismatic Platform",
           category: category,
           articles: articles,
           featured: featured
         )}
    end
  end

  defp safe_category(str) do
    normalized = String.replace(str, "-", "_")
    Enum.find(@known, fn a -> Atom.to_string(a) == normalized end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <nav class="mb-6 text-sm text-gray-500 flex items-center gap-2">
          <.link navigate={~p"/blog"} class="hover:text-white transition-colors">Blog</.link>
          <span class="opacity-50">/</span>
          <span class="text-gray-400">Category</span>
        </nav>

        <div class={[
          "relative rounded-2xl overflow-hidden mb-10 p-8 md:p-12 bg-gradient-to-br border border-gray-800",
          Articles.category_gradient(@category)
        ]}>
          <div class="absolute inset-0 bg-black/40"></div>
          <div class="relative">
            <p class="text-sm font-semibold text-white/80 uppercase tracking-widest mb-2">Category</p>
            <h1 class="text-4xl md:text-5xl font-bold text-white">
              {BlogComponents.format_category(@category)}
            </h1>
            <p class="text-white/80 mt-3">
              {length(@articles)} article<span :if={length(@articles) != 1}>s</span>
            </p>
          </div>
        </div>

        <BlogComponents.featured_banner :if={@featured} article={@featured} />

        <div :if={@articles != []} class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <BlogComponents.article_card :for={a <- @articles} article={a} />
        </div>

        <div :if={@articles == []} class="text-center py-16">
          <p class="text-gray-400">No articles yet in this category.</p>
        </div>
      </div>
    </div>
    """
  end
end
