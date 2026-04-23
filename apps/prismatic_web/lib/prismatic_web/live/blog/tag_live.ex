defmodule PrismaticWeb.Blog.TagLive do
  @moduledoc """
  Blog tag page — lists all articles tagged with `:tag`.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.BlogComponents

  @impl true
  def mount(%{"tag" => tag}, _session, socket) do
    articles = Articles.list_by_tag(tag)

    {:ok,
     assign(socket,
       page_title: "##{tag} - Blog - Prismatic Platform",
       tag: tag,
       articles: articles,
       tag_cloud: Articles.tag_cloud(24)
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <nav class="mb-6 text-sm text-gray-500 flex items-center gap-2">
          <.link navigate={~p"/blog"} class="hover:text-white transition-colors">Blog</.link>
          <span class="opacity-50">/</span>
          <span class="text-gray-400">Tag</span>
        </nav>

        <div class="mb-10 flex items-baseline justify-between flex-wrap gap-4">
          <div>
            <p class="text-sm font-semibold text-indigo-400 uppercase tracking-widest mb-2">Tag</p>
            <h1 class="text-4xl font-bold text-white">#{@tag}</h1>
            <p class="text-gray-400 mt-2">
              {length(@articles)} article<span :if={length(@articles) != 1}>s</span>
            </p>
          </div>
          <.link
            navigate={~p"/blog"}
            class="text-sm text-indigo-400 hover:text-indigo-300"
          >
            ← All articles
          </.link>
        </div>

        <div :if={@articles != []} class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mb-16">
          <BlogComponents.article_card :for={a <- @articles} article={a} />
        </div>

        <div :if={@articles == []} class="text-center py-16">
          <p class="text-gray-400 mb-4">No articles tagged <span class="text-white">#{@tag}</span>.</p>
          <.link navigate={~p"/blog"} class="text-indigo-400 hover:text-indigo-300">Browse all articles →</.link>
        </div>

        <div class="mt-16 pt-10 border-t border-gray-800">
          <h2 class="text-sm font-semibold text-gray-500 uppercase tracking-wider mb-4 text-center">
            Related tags
          </h2>
          <div class="flex justify-center">
            <BlogComponents.tag_cloud tags={@tag_cloud} active={@tag} />
          </div>
        </div>
      </div>
    </div>
    """
  end
end
