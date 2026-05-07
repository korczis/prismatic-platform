defmodule PrismaticWeb.DD.Cases.Components.MarkdownTab do
  @moduledoc """
  Phoenix function component rendering README/AGENTS markdown content
  for a DD case. Used for both `:readme` and `:agents` tabs — the
  caller passes the appropriate `content` + `title` + `tab` triple.

  Earmark renders the body with the prose-invert TailwindCSS class
  tree. Word count is computed at render time.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  use PrismaticWeb, :html

  attr :content, :string, default: ""
  attr :title, :string, required: true
  attr :tab, :string, required: true

  def markdown_tab(assigns) do
    earmark_opts = %Earmark.Options{
      code_class_prefix: "language-",
      smartypants: true,
      gfm_tables: true,
      footnotes: true,
      sub_sup: true,
      pure_links: true
    }

    rendered =
      case Earmark.as_html(assigns.content || "", earmark_opts) do
        {:ok, html, _warnings} ->
          html

        {:error, _html, _errors} ->
          escaped_content =
            (assigns.content || "")
            |> Phoenix.HTML.html_escape()
            |> Phoenix.HTML.safe_to_string()

          "<pre>#{escaped_content}</pre>"
      end

    word_count =
      assigns.content |> Kernel.||("") |> String.split(~r/\s+/, trim: true) |> length()

    assigns = assigns |> assign(:rendered_html, rendered) |> assign(:word_count, word_count)

    ~H"""
    <div>
      <div class="flex items-center justify-between mb-3 sm:mb-4">
        <div class="flex items-center gap-2 sm:gap-3">
          <div class="flex-shrink-0 w-7 h-7 sm:w-8 sm:h-8 flex items-center justify-center rounded-lg bg-blue-500/10">
            <svg class="w-3.5 h-3.5 sm:w-4 sm:h-4 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
          </div>
          <div>
            <h2 class="text-base sm:text-lg font-semibold text-white">{@title}</h2>
            <p class="text-[10px] sm:text-xs text-gray-500">{@word_count} words</p>
          </div>
        </div>
      </div>
      <%= if @rendered_html != "" do %>
        <div
          id={"dd-markdown-#{@tab}"}
          phx-hook="DDMarkdownContent"
          phx-update="ignore"
          class="prose prose-invert prose-sm sm:prose-base max-w-none prose-markdown
                    prose-headings:text-white prose-headings:font-semibold prose-headings:tracking-tight
                    prose-h1:text-xl prose-h1:sm:text-2xl prose-h1:border-b prose-h1:border-white/10 prose-h1:pb-2 prose-h1:sm:pb-3 prose-h1:mb-4 prose-h1:sm:mb-6
                    prose-h2:text-lg prose-h2:sm:text-xl prose-h2:mt-6 prose-h2:sm:mt-8 prose-h2:mb-3 prose-h2:sm:mb-4 prose-h2:border-b prose-h2:border-white/5 prose-h2:pb-2
                    prose-h3:text-base prose-h3:sm:text-lg prose-h3:mt-4 prose-h3:sm:mt-6 prose-h3:mb-2 prose-h3:sm:mb-3
                    prose-p:text-gray-300 prose-p:leading-relaxed
                    prose-a:text-blue-400 prose-a:no-underline hover:prose-a:underline hover:prose-a:text-blue-300
                    prose-strong:text-white prose-strong:font-semibold
                    prose-code:text-emerald-400 prose-code:bg-emerald-500/10 prose-code:px-1.5 prose-code:py-0.5 prose-code:rounded prose-code:text-sm prose-code:font-normal prose-code:before:content-none prose-code:after:content-none
                    prose-pre:bg-gray-950 prose-pre:border prose-pre:border-white/10 prose-pre:rounded-lg prose-pre:relative prose-pre:group
                    prose-table:border-collapse prose-table:w-full prose-table:rounded-lg prose-table:overflow-hidden
                    prose-thead:bg-white/5
                    prose-th:border prose-th:border-white/10 prose-th:px-2 prose-th:sm:px-4 prose-th:py-2 prose-th:sm:py-3 prose-th:text-left prose-th:text-white prose-th:font-semibold prose-th:text-xs prose-th:sm:text-sm
                    prose-td:border prose-td:border-white/10 prose-td:px-2 prose-td:sm:px-4 prose-td:py-2 prose-td:sm:py-3 prose-td:text-gray-300 prose-td:text-xs prose-td:sm:text-sm
                    prose-li:text-gray-300 prose-li:marker:text-gray-500
                    prose-ul:space-y-1 prose-ol:space-y-1
                    prose-blockquote:border-l-4 prose-blockquote:border-blue-500/50 prose-blockquote:text-gray-400
                    prose-blockquote:bg-blue-500/5 prose-blockquote:rounded-r-lg prose-blockquote:py-1 prose-blockquote:italic
                    prose-hr:border-white/10 prose-hr:my-8
                    prose-img:rounded-lg prose-img:shadow-lg"
        >
          {raw(@rendered_html)}
        </div>
      <% else %>
        <div class="text-center py-16">
          <svg class="mx-auto h-12 w-12 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="1.5"
              d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
            />
          </svg>
          <h3 class="mt-4 text-sm font-medium text-gray-400">No content yet</h3>
          <p class="mt-1 text-xs text-gray-500">This file is empty or has not been created for this case.</p>
        </div>
      <% end %>
    </div>
    """
  end
end
