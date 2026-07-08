defmodule PrismaticWeb.Blog.ShowLive do
  @moduledoc """
  Blog article detail page.

  Composition:

    * `BlogComponents.reading_progress_rail/1` — scroll-driven progress bar
    * `BlogComponents.article_hero/1` — cover + title + meta
    * `BlogComponents.article_toc/1` — sticky TOC on lg+ screens
    * `BlogComponents.article_body/1` — markdown content with heading anchors
    * `BlogComponents.article_share/1` — social share buttons
    * `BlogComponents.article_related_grid/1` — related articles
    * `BlogComponents.article_siblings_nav/1` — prev/next within category
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.BlogComponents

  @doc false
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  @impl true
  def mount(%{"slug" => slug}, _session, socket) do
    case Articles.get_article(slug) do
      {:ok, article} ->
        siblings = Articles.siblings(slug)
        related = Articles.related_articles(slug, 3)
        canonical_url = build_canonical_url("/blog/#{article.slug}")

        {:ok,
         assign(socket,
           page_title: "#{article.title} - Blog - Prismatic Platform",
           article: article,
           rendered_html: render_markdown_safe(article.content),
           related: related,
           prev: siblings.prev,
           next: siblings.next,
           current_url: canonical_url,
           social_meta: %{
             title: "#{article.title} | Prismatic Blog",
             description: article.subtitle || article.summary || "Read #{article.title} on Prismatic Platform Blog",
             image: article.cover_image || "/images/og-blog.png",
             type: "article",
             twitter_card: "summary_large_image"
           }
         )}

      {:error, :not_found} ->
        {:ok,
         assign(socket,
           page_title: "Article Not Found - Blog - Prismatic Platform",
           not_found: true,
           slug: slug,
           social_meta: %{
             title: "Article Not Found | Prismatic Blog",
             description: "The requested blog article could not be found.",
             type: "website"
           }
         )}
    end
  end

  defp build_canonical_url(path) do
    base_url = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:url][:host] || "prismatic-prod.fly.dev"
    scheme = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:url][:scheme] || "https"
    "#{scheme}://#{base_url}#{path}"
  end

  @doc false
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  @impl true
  def render(%{not_found: true} = assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 flex items-center justify-center">
      <div class="text-center px-4">
        <div class="text-6xl font-bold text-gray-700 mb-4">404</div>
        <h1 class="text-2xl font-semibold text-white mb-4">Article Not Found</h1>
        <p class="text-gray-400 mb-8 max-w-md mx-auto">
          The article "<span class="text-indigo-400">{@slug}</span>" could not be found.
          It may have been moved, renamed, or removed.
        </p>
        <.link
          navigate={~p"/blog"}
          class="inline-flex items-center gap-2 px-6 py-3 bg-indigo-600 text-white rounded-lg hover:bg-indigo-500 transition-colors"
        >
          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 19l-7-7m0 0l7-7m-7 7h18" />
          </svg>
          Browse all articles
        </.link>
      </div>
    </div>
    """
  end

  def render(assigns) do
    ~H"""
    {Phoenix.HTML.raw(
      PrismaticWeb.SEO.StructuredData.json_ld(
        PrismaticWeb.SEO.StructuredData.article(%{
          title: @article.title,
          description: @article.subtitle,
          slug: @article.slug,
          date_published: Calendar.strftime(@article.published_at, "%Y-%m-%d"),
          category: @article.category
        })
      )
    )}
    {Phoenix.HTML.raw(
      PrismaticWeb.SEO.StructuredData.json_ld(
        PrismaticWeb.SEO.StructuredData.breadcrumbs([
          {"Home", "/"},
          {"Blog", "/blog"},
          {@article.title, "/blog/#{@article.slug}"}
        ])
      )
    )}

    <BlogComponents.reading_progress_rail />

    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <%!-- Breadcrumb / back link --%>
        <nav class="mb-6 text-sm text-gray-500 flex items-center gap-2">
          <.link navigate={~p"/blog"} class="hover:text-white transition-colors">Blog</.link>
          <span class="opacity-50">/</span>
          <.link
            patch={~p"/blog?category=#{@article.category}"}
            class="hover:text-white transition-colors"
          >
            {BlogComponents.format_category(@article.category)}
          </.link>
          <span class="opacity-50">/</span>
          <span class="text-gray-400 truncate max-w-[40ch]">{@article.title}</span>
        </nav>

        <BlogComponents.article_hero article={@article} />

        <div class="grid grid-cols-1 lg:grid-cols-[1fr_240px] gap-12">
          <%!-- Main column --%>
          <article>
            <BlogComponents.article_body html={@rendered_html} />

            <%!-- Divider --%>
            <div class="border-t border-gray-800 my-10"></div>

            <%!-- Share + tags row --%>
            <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-6 mb-10">
              <BlogComponents.article_share article={@article} />

              <div class="flex flex-wrap gap-2">
                <.link
                  :for={tag <- @article.tags}
                  patch={~p"/blog/tag/#{tag}"}
                  class="px-3 py-1 bg-gray-800 text-gray-300 rounded-lg text-sm border border-gray-700 hover:border-indigo-500/50 hover:text-white transition-colors"
                >
                  #{tag}
                </.link>
              </div>
            </div>

            <%!-- Siblings --%>
            <BlogComponents.article_siblings_nav prev={@prev} next={@next} />

            <%!-- Glossary + academy sidebar (below content) --%>
            <div
              :if={@article.related_glossary != [] or @article.related_academy != []}
              class="grid grid-cols-1 md:grid-cols-2 gap-6 mt-12"
            >
              <div
                :if={@article.related_glossary != []}
                class="bg-gray-900 rounded-xl border border-gray-800 p-6"
              >
                <h3 class="text-sm font-medium text-teal-400 uppercase tracking-wider mb-3">
                  Glossary
                </h3>
                <ul class="space-y-2">
                  <li :for={term <- @article.related_glossary}>
                    <.link
                      navigate={~p"/glossary/#{term}"}
                      class="text-gray-300 hover:text-teal-400 transition-colors text-sm"
                    >
                      {term |> String.replace("-", " ") |> String.capitalize()}
                    </.link>
                  </li>
                </ul>
              </div>

              <div
                :if={@article.related_academy != []}
                class="bg-gray-900 rounded-xl border border-gray-800 p-6"
              >
                <h3 class="text-sm font-medium text-emerald-400 uppercase tracking-wider mb-3">
                  Academy Courses
                </h3>
                <ul class="space-y-2">
                  <li :for={course <- @article.related_academy}>
                    <.link
                      navigate={~p"/academy"}
                      class="text-gray-300 hover:text-emerald-400 transition-colors text-sm"
                    >
                      {course |> String.replace("-", " ") |> String.capitalize()}
                    </.link>
                  </li>
                </ul>
              </div>
            </div>

            <%!-- Related articles --%>
            <BlogComponents.article_related_grid articles={@related} />
          </article>

          <%!-- TOC sidebar --%>
          <BlogComponents.article_toc content={@article.content} />
        </div>
      </div>
    </div>
    """
  end

  # Markdown → HTML. Uses Earmark if available, falls back to the line-based
  # renderer that has historically shipped with this LiveView. Earmark is a
  # platform dep (see content_processor.ex) so the happy path is always taken.
  defp render_markdown_safe(content) do
    if Code.ensure_loaded?(Earmark) do
      case Earmark.as_html(content, compact_output: true) do
        {:ok, html, _} -> html
        {:error, html, _} -> html
        _ -> fallback_render(content)
      end
    else
      fallback_render(content)
    end
  end

  defp fallback_render(content) do
    content
    |> String.split("\n")
    |> Enum.map_join("\n", &process_line/1)
  end

  defp process_line("## " <> rest), do: "<h2>#{escape_html(rest)}</h2>"
  defp process_line("### " <> rest), do: "<h3>#{escape_html(rest)}</h3>"
  defp process_line("---"), do: "<hr />"
  defp process_line(""), do: ""

  defp process_line("```" <> lang) when byte_size(lang) > 0 do
    "<pre><code class=\"language-#{escape_html(String.trim(lang))}\">"
  end

  defp process_line("```"), do: "</code></pre>"

  defp process_line("- " <> rest), do: "<li>#{process_inline(rest)}</li>"

  defp process_line("1. " <> rest), do: "<li>#{process_inline(rest)}</li>"

  defp process_line(line) do
    trimmed = String.trim(line)

    if trimmed == "" do
      ""
    else
      "<p>#{process_inline(trimmed)}</p>"
    end
  end

  defp process_inline(text) do
    text
    |> escape_html()
    |> then(&Regex.replace(~r/\*\*(.+?)\*\*/, &1, "<strong>\\1</strong>"))
    |> then(&Regex.replace(~r/`(.+?)`/, &1, "<code>\\1</code>"))
    |> then(&Regex.replace(~r/\*(.+?)\*/, &1, "<em>\\1</em>"))
  end

  defp escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
