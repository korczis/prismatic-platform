defmodule PrismaticWeb.Blog.ShowLive do
  @moduledoc """
  Blog article detail page with full content rendering.

  Displays a single blog article with markdown-rendered content,
  metadata, tags, and links to related glossary terms, academy
  courses, and lab exercises.
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Blog.Articles

  @impl true
  def mount(%{"slug" => slug}, _session, socket) do
    case Articles.get_article(slug) do
      {:ok, article} ->
        {:ok,
         assign(socket,
           page_title: "#{article.title} - Blog - Prismatic Platform",
           article: article
         )}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, "Article not found")
         |> push_navigate(to: ~p"/blog")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
        <%!-- Back Navigation --%>
        <.link navigate={~p"/blog"} class="inline-flex items-center gap-2 text-gray-400 hover:text-white transition-colors mb-8">
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7" />
          </svg>
          Back to Blog
        </.link>

        <%!-- Article Header --%>
        <header class="mb-10">
          <div class="flex items-center gap-3 mb-4">
            <span class={"inline-flex items-center px-3 py-1 rounded-full text-xs font-medium #{category_color(@article.category)}"}>
              <%= format_category(@article.category) %>
            </span>
            <span class="text-gray-500 text-sm">
              <%= Calendar.strftime(@article.published_at, "%B %d, %Y") %>
            </span>
            <span class="text-gray-600">|</span>
            <span class="text-gray-500 text-sm">
              <%= @article.reading_time_min %> min read
            </span>
          </div>

          <h1 class="text-4xl font-bold text-white mb-3">
            <%= @article.title %>
          </h1>

          <p class="text-xl text-gray-400 mb-6">
            <%= @article.subtitle %>
          </p>

          <div class="flex items-center gap-3">
            <div class="w-10 h-10 rounded-full bg-indigo-600/30 flex items-center justify-center">
              <svg class="w-5 h-5 text-indigo-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z" />
              </svg>
            </div>
            <div>
              <p class="text-sm font-medium text-white"><%= @article.author %></p>
              <p class="text-xs text-gray-500">Prismatic Platform</p>
            </div>
          </div>
        </header>

        <div class="border-t border-gray-800 mb-10"></div>

        <%!-- Article Content --%>
        <article class="prose prose-invert prose-lg max-w-none
          prose-headings:text-white prose-headings:font-semibold
          prose-h2:text-2xl prose-h2:mt-10 prose-h2:mb-4
          prose-h3:text-xl prose-h3:mt-8 prose-h3:mb-3
          prose-p:text-gray-300 prose-p:leading-relaxed
          prose-a:text-indigo-400 prose-a:no-underline hover:prose-a:underline
          prose-strong:text-white
          prose-code:text-indigo-300 prose-code:bg-gray-800/50 prose-code:px-1.5 prose-code:py-0.5 prose-code:rounded
          prose-pre:bg-gray-900 prose-pre:border prose-pre:border-gray-800
          prose-table:border-collapse
          prose-th:bg-gray-800/50 prose-th:px-4 prose-th:py-2 prose-th:text-left prose-th:text-gray-300 prose-th:border prose-th:border-gray-700
          prose-td:px-4 prose-td:py-2 prose-td:text-gray-400 prose-td:border prose-td:border-gray-800
          prose-li:text-gray-300
          prose-hr:border-gray-800
          prose-blockquote:border-indigo-500 prose-blockquote:text-gray-400
        ">
          <%= raw(render_markdown(@article.content)) %>
        </article>

        <div class="border-t border-gray-800 mt-10 mb-8"></div>

        <%!-- Tags --%>
        <div class="mb-8">
          <h3 class="text-sm font-medium text-gray-500 uppercase tracking-wider mb-3">Tags</h3>
          <div class="flex flex-wrap gap-2">
            <%= for tag <- @article.tags do %>
              <span class="px-3 py-1 bg-gray-800 text-gray-300 rounded-lg text-sm border border-gray-700">
                <%= tag %>
              </span>
            <% end %>
          </div>
        </div>

        <%!-- Related Links --%>
        <%= if @article.related_glossary != [] or @article.related_academy != [] do %>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-6 mb-8">
            <%= if @article.related_glossary != [] do %>
              <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
                <h3 class="text-sm font-medium text-teal-400 uppercase tracking-wider mb-3">Related Glossary Terms</h3>
                <ul class="space-y-2">
                  <%= for term <- @article.related_glossary do %>
                    <li>
                      <.link navigate={~p"/glossary/#{term}"} class="text-gray-300 hover:text-teal-400 transition-colors text-sm">
                        <%= term |> String.replace("-", " ") |> String.capitalize() %>
                      </.link>
                    </li>
                  <% end %>
                </ul>
              </div>
            <% end %>

            <%= if @article.related_academy != [] do %>
              <div class="bg-gray-900 rounded-xl border border-gray-800 p-6">
                <h3 class="text-sm font-medium text-emerald-400 uppercase tracking-wider mb-3">Related Academy Courses</h3>
                <ul class="space-y-2">
                  <%= for course <- @article.related_academy do %>
                    <li>
                      <.link navigate={~p"/academy"} class="text-gray-300 hover:text-emerald-400 transition-colors text-sm">
                        <%= course |> String.replace("-", " ") |> String.capitalize() %>
                      </.link>
                    </li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        <% end %>

        <%!-- Navigation --%>
        <div class="flex justify-center">
          <.link navigate={~p"/blog"} class="px-6 py-3 bg-gray-800 text-gray-300 rounded-lg hover:bg-gray-700 hover:text-white transition-all text-sm font-medium">
            View All Articles
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp render_markdown(content) do
    content
    |> String.split("\n")
    |> Enum.map(&process_line/1)
    |> Enum.join("\n")
  end

  defp process_line("## " <> rest), do: "<h2>#{escape_html(rest)}</h2>"
  defp process_line("### " <> rest), do: "<h3>#{escape_html(rest)}</h3>"
  defp process_line("---"), do: "<hr />"
  defp process_line(""), do: "<br />"

  defp process_line("```" <> lang) when byte_size(lang) > 0 do
    "<pre><code class=\"language-#{escape_html(String.trim(lang))}\">"
  end

  defp process_line("```"), do: "</code></pre>"

  defp process_line("| " <> _ = line) do
    cells =
      line
      |> String.split("|")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    if Enum.all?(cells, &String.starts_with?(&1, "-")) do
      ""
    else
      is_header = String.contains?(line, "---")

      tag = if is_header, do: "th", else: "td"

      cells_html =
        cells
        |> Enum.map(fn cell -> "<#{tag}>#{process_inline(cell)}</#{tag}>" end)
        |> Enum.join()

      "<tr>#{cells_html}</tr>"
    end
  end

  defp process_line("- " <> rest), do: "<li>#{process_inline(rest)}</li>"

  defp process_line("1. " <> rest), do: "<li>#{process_inline(rest)}</li>"

  defp process_line("*" <> _ = line) do
    if String.starts_with?(line, "*") and String.ends_with?(String.trim(line), "*") do
      "<p><em>#{escape_html(String.trim(line, "*"))}</em></p>"
    else
      "<p>#{process_inline(line)}</p>"
    end
  end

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
    |> String.replace(~r/\*\*(.+?)\*\*/, "<strong>\\1</strong>")
    |> String.replace(~r/`(.+?)`/, "<code>\\1</code>")
    |> String.replace(~r/\*(.+?)\*/, "<em>\\1</em>")
  end

  defp escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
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
